import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import { supabaseAdmin } from '../lib/supabase.js';
import { success, error } from '../lib/response.js';
import { normalizeWalletAddress } from '../lib/identity.js';
import { ensureWallet } from './wallet.js';

const router = Router();
const DATA_API_BASE = 'https://data-api.polymarket.com';

async function getFollowingAddresses(currentWallet) {
  const { data: rows } = await supabaseAdmin
    .from('follows')
    .select('followed_wallet')
    .eq('follower_wallet', currentWallet);
  return [...new Set((rows || []).map((row) => normalizeWalletAddress(row.followed_wallet)).filter(Boolean))];
}

/** Fetch activity for one user from Polymarket Data API */
async function fetchActivityForUser(address, limit = 30, offset = 0) {
  const url = new URL(`${DATA_API_BASE}/activity`);
  url.searchParams.set('user', address);
  url.searchParams.set('limit', String(Math.min(limit, 100)));
  url.searchParams.set('offset', String(Math.max(offset, 0)));
  const res = await fetch(url.toString(), { headers: { Accept: 'application/json' } });
  if (!res.ok) return [];
  const data = await res.json();
  return Array.isArray(data) ? data : [];
}

/** Format USD for display */
function formatDollar(value) {
  const n = Number(value);
  if (Number.isNaN(n) || n < 0) return '$0.00';
  if (n >= 1000) {
    const s = Math.round(n).toString();
    const withCommas = s.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    return `$${withCommas}`;
  }
  return `$${n.toFixed(2)}`;
}

/** Human-readable time ago from Unix timestamp (seconds) */
function timeAgo(timestampSeconds) {
  const ts = Number(timestampSeconds);
  if (!Number.isFinite(ts) || ts <= 0) return '';
  const diff = Math.floor(Date.now() / 1000 - ts);
  if (diff < 60) return `${diff}s ago`;
  if (diff < 3600) return `${Math.floor(diff / 60)}m ago`;
  if (diff < 86400) return `${Math.floor(diff / 3600)}h ago`;
  if (diff < 2592000) return `${Math.floor(diff / 86400)}d ago`;
  if (diff < 31536000) return `${Math.floor(diff / 2592000)}mo ago`;
  return `${Math.floor(diff / 31536000)}y ago`;
}

/** Transform a raw Polymarket Data API activity row into feed item shape */
function activityToFeedItem(t) {
  const side = (t.side || '').toUpperCase();
  const action = side === 'BUY' ? 'bought' : 'sold';
  const size = Number(t.size) || 0;
  const price = Number(t.price) || 0;
  const usdcSize = Number(t.usdcSize);
  const value = Number.isFinite(usdcSize) ? usdcSize : size * price;
  const userName =
    [t.name, t.pseudonym].find(Boolean)?.toString() ||
    (t.proxyWallet
      ? `${t.proxyWallet.slice(0, 6)}...${t.proxyWallet.slice(-4)}`
      : 'Unknown');
  const userImage =
    t.profileImageOptimized || t.profileImage || '';
  const timestamp = t.timestamp != null ? Number(t.timestamp) : 0;

  return {
    id: t.transactionHash || `activity_${timestamp}_${t.asset || t.conditionId || 'x'}`,
    type: 'trade',
    userName,
    userImage,
    polymarketAddress: t.proxyWallet || null,
    action,
    amount: formatDollar(value),
    timeAgo: timeAgo(timestamp),
    marketQuestion: t.title || 'Market',
    price: formatDollar(price),
    value: formatDollar(value),
    shares: size >= 1 ? String(Math.round(size)) : size.toFixed(2),
    isProfit: false,
  };
}

/**
 * GET /feed/following?limit=50
 * For each followed address:
 *   GET https://data-api.polymarket.com/activity?user=0x...&limit=30&offset=0
 * Then merge, sort by timestamp desc, and return top N (default/max 50).
 */
router.get('/following', requireAuth, async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 50, 1), 50);
    const perUserLimit = 30;

    const wallet = await ensureWallet(req.user.id);
    const currentWallet = normalizeWalletAddress(wallet?.wallet_address);
    if (!currentWallet) return error(res, 'Wallet not available', 400);
    const addresses = await getFollowingAddresses(currentWallet);
    if (addresses.length === 0) {
      return success(res, {
        feedItems: [],
        pagination: { page: 1, limit, total: 0, totalPages: 1, hasMore: false, nextPage: null },
        source: 'polymarket_activity',
      });
    }

    const rowsPerAddress = await Promise.all(
      addresses.map((address) => fetchActivityForUser(address, perUserLimit, 0))
    );
    const merged = rowsPerAddress.flat();

    // Keep trade rows (activity may include non-trade events).
    const tradesOnly = merged.filter((row) => {
      const type = String(row?.type || '').toUpperCase();
      return type === 'TRADE' || row?.side != null;
    });

    tradesOnly.sort((a, b) => (Number(b.timestamp) || 0) - (Number(a.timestamp) || 0));
    const top = tradesOnly.slice(0, limit);
    const feedItems = top.map(activityToFeedItem);

    return success(res, {
      feedItems,
      pagination: {
        page: 1,
        limit,
        total: feedItems.length,
        totalPages: 1,
        hasMore: tradesOnly.length > limit,
        nextPage: tradesOnly.length > limit ? 2 : null,
      },
      source: 'polymarket_activity',
    });
  } catch (e) {
    console.error('[feed] GET following error', e);
    return error(res, e.message || 'Failed to load following feed', 500);
  }
});

export default router;
