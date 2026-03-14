import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import { supabaseAdmin } from '../lib/supabase.js';
import { success, error } from '../lib/response.js';
import { getWalletRow, getDepositAddress, fetchUsdcBalanceFromRpc } from './wallet.js';
import { config } from '../config.js';
import { decrypt } from '../lib/crypto.js';
import { ClobClient, OrderType, Side } from '@polymarket/clob-client';
import { Wallet } from '@ethersproject/wallet';

const router = Router();

function normalizeTickSize(value) {
  const raw = String(value ?? '0.01').trim();
  return /^\d+(\.\d+)?$/.test(raw) ? raw : '0.01';
}

function normalizePrice(rawPrice, fallbackPrice, orderSide, orderType) {
  let price = Number(rawPrice);
  if (!Number.isFinite(price) || price <= 0 || price >= 1) {
    price = Number(fallbackPrice);
  }
  if (!Number.isFinite(price) || price <= 0 || price >= 1) {
    price = orderSide === 'buy' ? 0.99 : 0.01;
  }
  // For market-like orders use aggressive price to improve fill probability.
  if (orderType === 'market') {
    price = orderSide === 'buy' ? Math.min(0.99, price + 0.03) : Math.max(0.01, price - 0.03);
  }
  return Number(price.toFixed(3));
}

function clobOrderType(orderType) {
  return orderType === 'market' ? OrderType.FOK : OrderType.GTC;
}

function resolveTokenId(body) {
  if (typeof body.tokenId === 'string' && body.tokenId.trim()) return body.tokenId.trim();
  if (Array.isArray(body.clobTokenIds) && body.clobTokenIds.length >= 2) {
    return body.isYes ? String(body.clobTokenIds[0]) : String(body.clobTokenIds[1]);
  }
  return null;
}

function resolveOrderSize(body) {
  const amount = Number(body.amount ?? 0);
  const shares = Number(body.shares ?? 0);
  const orderSide = String(body.orderSide || '').toLowerCase();
  if (orderSide === 'buy') {
    if (shares > 0) return shares;
    return amount > 0 ? amount : 0;
  }
  // sell
  if (shares > 0) return shares;
  return amount > 0 ? amount : 0;
}

async function createClobClientForUser(userId) {
  const row = await getWalletRow(userId);
  if (!row?.encrypted_private_key) {
    throw new Error('Wallet not configured');
  }
  const privateKey = decrypt(row.encrypted_private_key);
  const signer = new Wallet(privateKey);
  const host = config.clobHost;
  const chainId = config.clobChainId;
  const creds = await new ClobClient(host, chainId, signer).createOrDeriveApiKey();
  const funder = (await getDepositAddress(row)) || row.wallet_address;
  const client = new ClobClient(
    host,
    chainId,
    signer,
    await creds,
    config.clobSignatureType,
    funder,
  );
  return client;
}

/** POST /trades/orders - place real CLOB order */
router.post('/orders', requireAuth, async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const body = req.body || {};
    const orderSide = String(body.orderSide || '').toLowerCase();
    const orderType = String(body.orderType || '').toLowerCase();
    const tokenID = resolveTokenId(body);
    const size = resolveOrderSize(body);

    if (!tokenID) return error(res, 'tokenId or clobTokenIds required', 400);
    if (orderSide !== 'buy' && orderSide !== 'sell') return error(res, 'orderSide must be buy or sell', 400);
    if (orderType !== 'market' && orderType !== 'limit') return error(res, 'orderType must be market or limit', 400);
    if (!Number.isFinite(size) || size <= 0) return error(res, 'Order size must be > 0', 400);

    const limitPrice = Number(body.limitPrice ?? 0);
    const suppliedPrice = limitPrice > 0 ? limitPrice / 100 : Number(body.price ?? 0);
    const fallbackPrice = orderSide === 'buy' ? Number(body.askPrice ?? body.yesPrice ?? 0.5) : Number(body.bidPrice ?? body.yesPrice ?? 0.5);
    const price = normalizePrice(suppliedPrice, fallbackPrice, orderSide, orderType);
    const tickSize = normalizeTickSize(body.tickSize);
    const negRisk = !!body.negRisk;

    const client = await createClobClientForUser(req.user.id);
    const response = await client.createAndPostOrder(
      {
        tokenID,
        price,
        side: orderSide === 'buy' ? Side.BUY : Side.SELL,
        size,
      },
      { tickSize, negRisk },
      clobOrderType(orderType),
    );

    if (response?.error) {
      return error(res, response.error, Number(response.status) || 400);
    }

    const status = response?.status || 'completed';
    const orderId = response?.orderID || response?.id || '';
    return success(res, {
      order: {
        id: orderId,
        marketId: String(body.marketId ?? ''),
        outcomeId: body.outcomeId ?? null,
        orderType,
        orderSide,
        isYes: !!body.isYes,
        amount: Number(body.amount ?? 0),
        limitPrice: orderType === 'limit' && Number.isFinite(limitPrice) ? Math.round(limitPrice) : null,
        shares: Number(body.shares ?? 0),
        status,
        createdAt: new Date().toISOString(),
        tokenId: tokenID,
        clobResponse: response,
      },
    });
  } catch (e) {
    console.error('[trades] POST /orders error', e);
    return error(res, e.message || 'Order placement failed', 500);
  }
});

/** GET /trades/balance - balance for main page / BalanceNotifier. Pulls from Polygon RPC (USDC.e balanceOf). */
router.get('/balance', requireAuth, async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const row = await getWalletRow(req.user.id);
    let balance = row ? Number(row.balance) : 0;

    if (row && config.polygonRpcUrl) {
      const depositAddress = await getDepositAddress(row);
      const rpcBalance = depositAddress ? await fetchUsdcBalanceFromRpc(depositAddress) : null;
      if (rpcBalance != null) {
        balance = rpcBalance;
        const now = new Date().toISOString();
        await supabaseAdmin.from('wallets').update({ balance, last_balance_sync_at: now }).eq('user_id', req.user.id);
      }
    }

    return success(res, { balance, currency: 'USDC' });
  } catch (e) {
    return error(res, e.message || 'Failed', 500);
  }
});

export default router;
