import { Router } from 'express';
import { ethers } from 'ethers';
import QRCode from 'qrcode';
import { requireAuth } from '../middleware/auth.js';
import { supabaseAdmin } from '../lib/supabase.js';
import { success, error } from '../lib/response.js';
import { encrypt, decrypt } from '../lib/crypto.js';
import { config } from '../config.js';

const router = Router();
const GAMMA_API = 'https://gamma-api.polymarket.com';
/** Polygon USDC.e (collateral). balanceOf returns 6-decimal units. */
const USDC_E_ADDRESS = '0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174';

/** Fetch USDC.e balance for an address via Polygon RPC (balanceOf). Returns numeric balance or null. */
export async function fetchUsdcBalanceFromRpc(address) {
  const rpcUrl = config.polygonRpcUrl;
  if (!rpcUrl || !address || !ethers.isAddress(address)) return null;
  try {
    const provider = new ethers.JsonRpcProvider(rpcUrl);
    const balance = await provider.call({
      to: USDC_E_ADDRESS,
      data: new ethers.Interface(['function balanceOf(address) view returns (uint256)']).encodeFunctionData('balanceOf', [address]),
    });
    const raw = ethers.toBigInt(balance ?? 0);
    return Number(raw) / 1e6;
  } catch (e) {
    console.error('[wallet] RPC balanceOf error', e.message);
    return null;
  }
}

export async function getWalletRow(userId) {
  const { data, error: err } = await supabaseAdmin
    .from('wallets')
    .select('*')
    .eq('user_id', userId)
    .maybeSingle();
  if (err) return null;
  return data;
}

export async function ensureWallet(userId) {
  let row = await getWalletRow(userId);
  if (row) return row;
  const wallet = ethers.Wallet.createRandom();
  const encryptedKey = encrypt(wallet.privateKey);
  const { error: insertErr } = await supabaseAdmin.from('wallets').insert({
    user_id: userId,
    wallet_address: wallet.address,
    encrypted_private_key: encryptedKey,
  });
  if (insertErr) {
    console.error('[wallet] ensureWallet insert error', insertErr.message);
    return null;
  }
  // Best-effort sync into profiles for wallet-first identity.
  try {
    await supabaseAdmin
      .from('profiles')
      .update({ wallet_address: wallet.address.toLowerCase(), updated_at: new Date().toISOString() })
      .eq('user_id', userId);
  } catch (_) {}
  console.log('[wallet] wallet created', 'userId=' + userId);
  return await getWalletRow(userId);
}

/** Resolve deposit address (proxy if exists, else EOA) for a wallet row. */
export async function getDepositAddress(row) {
  if (!row?.wallet_address) return null;
  try {
    const r = await fetch(
      `${GAMMA_API}/public-profile?address=${encodeURIComponent(row.wallet_address)}`,
      { headers: { Accept: 'application/json' } },
    );
    if (r.ok) {
      const data = await r.json();
      if (data?.proxyWallet) return data.proxyWallet;
    }
  } catch (_) {}
  return row.wallet_address;
}

/** GET /wallet/status - creates wallet on first call if missing */
router.get('/status', requireAuth, async (req, res) => {
  console.log('[wallet] GET /status', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const row = await ensureWallet(req.user.id);
    const hasWallet = !!row;
    return success(res, {
      hasWallet,
      walletAddress: row?.wallet_address ?? null,
      walletActivated: !!row?.wallet_activated_at,
      walletActivatedAt: row?.wallet_activated_at ?? null,
      balance: row ? Number(row.balance) : 0,
      lastBalanceSync: row?.last_balance_sync_at ?? null,
      currency: 'USDC',
    });
  } catch (e) {
    console.error('[wallet] status error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** GET /wallet/address - returns Polymarket deposit address (proxy) when available, else EOA */
router.get('/address', requireAuth, async (req, res) => {
  console.log('[wallet] GET /address', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const row = await ensureWallet(req.user.id);
    if (!row) {
      console.error('[wallet] address no wallet');
      return error(res, 'No wallet', 500);
    }
    const depositAddress = await getDepositAddress(row);
    let qrCode = '';
    try {
      qrCode = await QRCode.toDataURL(depositAddress, { type: 'image/png', margin: 2 });
      if (qrCode.startsWith('data:image/png;base64,')) qrCode = qrCode.slice(22);
    } catch (_) {}
    console.log('[wallet] address ok', depositAddress === row.wallet_address ? 'eoa' : 'proxy');
    return success(res, {
      address: depositAddress,
      currency: 'USDC',
      network: 'Polygon',
      minimumDeposit: 5,
      qrCode,
    });
  } catch (e) {
    console.error('[wallet] address error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** GET /wallet/reveal-key - decrypt and return private key. Rate-limit in production. */
router.get('/reveal-key', requireAuth, async (req, res) => {
  console.log('[wallet] GET /reveal-key', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const row = await ensureWallet(req.user.id);
    if (!row) {
      console.error('[wallet] reveal-key no wallet');
      return error(res, 'No wallet', 500);
    }
    const privateKey = decrypt(row.encrypted_private_key);
    console.log('[wallet] reveal-key ok');
    return success(res, {
      privateKey,
      walletAddress: row.wallet_address,
      warning: 'This key gives full access to your wallet. Never share it.',
    });
  } catch (e) {
    console.error('[wallet] reveal-key error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** POST /wallet/generate - create wallet if none exists */
router.post('/generate', requireAuth, async (req, res) => {
  console.log('[wallet] POST /generate', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const row = await ensureWallet(req.user.id);
    console.log('[wallet] generate ok', row ? 'wallet ready' : 'failed');
    return success(res, {
      walletAddress: row?.wallet_address ?? null,
      message: row ? 'Wallet ready' : 'Failed to create wallet',
    });
  } catch (e) {
    console.error('[wallet] generate error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** POST /wallet/check-authorization - Polymarket Gamma API public-profile; if profile exists, wallet is authorized */
router.post('/check-authorization', requireAuth, async (req, res) => {
  console.log('[wallet] POST /check-authorization', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const row = await getWalletRow(req.user.id);
    const walletAddress = row?.wallet_address ?? '';
    let isAuthorized = !!row?.wallet_activated_at;
    if (walletAddress && !isAuthorized) {
      console.log(walletAddress)
      const r = await fetch(
        `${GAMMA_API}/public-profile?address=${encodeURIComponent(walletAddress)}`,
        { headers: { Accept: 'application/json' } },
      );
      if (r.ok) {
        const data = await r.json();
        console.log(data)
        if (data && (data.proxyWallet || data.users?.length)) {
          isAuthorized = true;
          await supabaseAdmin
            .from('wallets')
            .update({ wallet_activated_at: new Date().toISOString() })
            .eq('user_id', req.user.id);
          console.log('[wallet] check-authorization activated', 'userId=' + req.user.id);
        }
      }
    }
    console.log('[wallet] check-authorization', 'isAuthorized=' + isAuthorized);
    return success(res, {
      walletAddress,
      isAuthorized,
      checkedAt: new Date().toISOString(),
    });
  } catch (e) {
    console.error('[wallet] check-authorization error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** POST /wallet/sync-balance - pull USDC from Polygon RPC (balanceOf on USDC.e) */
router.post('/sync-balance', requireAuth, async (req, res) => {
  console.log('[wallet] POST /sync-balance', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const row = await getWalletRow(req.user.id);
    const now = new Date().toISOString();
    let balance = row ? Number(row.balance) : 0;

    if (row && config.polygonRpcUrl) {
      const depositAddress = await getDepositAddress(row);
      const rpcBalance = depositAddress ? await fetchUsdcBalanceFromRpc(depositAddress) : null;
      if (rpcBalance != null) balance = rpcBalance;
    }

    if (row) {
      await supabaseAdmin
        .from('wallets')
        .update({ balance, last_balance_sync_at: now })
        .eq('user_id', req.user.id);
    }
    console.log('[wallet] sync-balance ok', 'balance=' + balance);
    return success(res, { balance, syncedAt: now });
  } catch (e) {
    console.error('[wallet] sync-balance error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

export default router;
