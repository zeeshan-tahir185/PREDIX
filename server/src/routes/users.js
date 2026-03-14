import { Router } from 'express';
import multer from 'multer';
import path from 'path';
import { requireAuth } from '../middleware/auth.js';
import { supabaseAdmin } from '../lib/supabase.js';
import { success, error } from '../lib/response.js';
import {
  normalizeWalletAddress,
  fetchGammaProfile,
  profileDisplayFromGamma,
  getOrCreateWalletIdentity,
} from '../lib/identity.js';
import { ensureWallet } from './wallet.js';

const router = Router();
const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 5 * 1024 * 1024 }, // 5MB max
});

/** Profile row (DB snake_case) → API response (camelCase) for the app. */
function userToJson(row) {
  if (!row) return null;
  return {
    id: row.wallet_address ?? row.user_id ?? null,
    walletAddress: row.wallet_address ?? null,
    polymarketAddress: row.wallet_address ?? null,
    isRegistered: !!row.user_id,
    email: row.email ?? '',
    name: row.name ?? null,
    username: row.username ?? null,
    handle: row.handle ?? null,
    avatarUrl: row.avatar_url ?? null,
    avatarPath: row.avatar_path ?? null,
    bio: row.bio ?? null,
    balance: row.balance ?? null,
    profit: row.profit ?? null,
    trades: row.trades ?? null,
    followers: row.followers ?? null,
    following: row.following ?? null,
    chartData: row.chart_data ?? null,
    createdAt: row.created_at ?? null,
  };
}

async function ensureProfile(supabase, userId, email) {
  const wallet = await ensureWallet(userId);
  const walletAddress = normalizeWalletAddress(wallet?.wallet_address);
  if (!walletAddress) return null;

  const { data: existing } = await supabase
    .from('profiles')
    .select('*')
    .eq('wallet_address', walletAddress)
    .maybeSingle();
  if (existing) return existing;

  const { data: inserted, err } = await supabase.from('profiles').insert({
    user_id: userId,
    wallet_address: walletAddress,
    email: email || '',
    updated_at: new Date().toISOString(),
  }).select().single();
  if (err) return null;
  await getOrCreateWalletIdentity(walletAddress, userId);
  return inserted;
}

/** Normalize following list: store only identifiers (array of strings).
 *  Each item is either "0x..." (40-char hex = Polymarket address) or a UUID (app user id).
 *  Accepts legacy format [{ polymarketAddress?, userId? }] for backward compatibility.
 */
async function getCurrentUserWalletAddress(userId) {
  const wallet = await ensureWallet(userId);
  return normalizeWalletAddress(wallet?.wallet_address);
}

async function resolveUserSummaryByWallet(walletAddress) {
  const normalized = normalizeWalletAddress(walletAddress);
  if (!normalized) return null;

  const { data: row } = await supabaseAdmin
    .from('profiles')
    .select('wallet_address, user_id, name, username, avatar_url, avatar_path')
    .eq('wallet_address', normalized)
    .maybeSingle();

  if (row) {
    return {
      id: row.wallet_address,
      walletAddress: row.wallet_address,
      polymarketAddress: row.wallet_address,
      isRegistered: !!row.user_id,
      username: row.username ?? null,
      name: row.name ?? null,
      avatarUrl: row.avatar_url ?? null,
      avatarPath: row.avatar_path ?? row.avatar_url ?? null,
    };
  }

  const gamma = await fetchGammaProfile(normalized);
  const display = profileDisplayFromGamma(gamma);
  return {
    id: normalized,
    walletAddress: normalized,
    polymarketAddress: normalized,
    isRegistered: false,
    username: display.username,
    name: display.name,
    avatarUrl: display.avatarUrl,
    avatarPath: display.avatarUrl,
  };
}

async function bumpProfileCounts(walletAddress, { followersDelta = 0, followingDelta = 0 }) {
  const wallet = normalizeWalletAddress(walletAddress);
  if (!wallet || (followersDelta === 0 && followingDelta === 0)) return;
  const now = new Date().toISOString();

  const { data: row } = await supabaseAdmin
    .from('profiles')
    .select('wallet_address, followers, following')
    .eq('wallet_address', wallet)
    .maybeSingle();

  if (!row) {
    const followers = Math.max(0, followersDelta);
    const following = Math.max(0, followingDelta);
    await supabaseAdmin.from('profiles').insert({
      wallet_address: wallet,
      followers,
      following,
      updated_at: now,
    });
    return;
  }

  const currentFollowers = Number(row.followers ?? 0);
  const currentFollowing = Number(row.following ?? 0);
  await supabaseAdmin
    .from('profiles')
    .update({
      followers: Math.max(0, currentFollowers + followersDelta),
      following: Math.max(0, currentFollowing + followingDelta),
      updated_at: now,
    })
    .eq('wallet_address', wallet);
}

function formatDollar(value) {
  const n = Number(value ?? 0);
  if (!Number.isFinite(n)) return '$0.00';
  if (Math.abs(n) >= 1000) {
    return `$${Math.round(n).toLocaleString('en-US')}`;
  }
  return `$${n.toFixed(2)}`;
}

function formatShares(value) {
  const n = Number(value ?? 0);
  if (!Number.isFinite(n) || n === 0) return '0';
  const abs = Math.abs(n);
  if (abs >= 1000) return Math.round(n).toLocaleString('en-US');
  if (abs >= 1) return Number.isInteger(n) ? String(n) : n.toFixed(2).replace(/\.?0+$/, '');
  if (abs < 0.0001) return n.toFixed(6);
  return n.toFixed(4).replace(/\.?0+$/, '');
}

function mapOpenPosition(row) {
  const conditionId = row?.conditionId ?? '';
  const asset = row?.asset ?? '';
  const id = conditionId ? `${conditionId}${asset ? `_${asset}` : ''}` : String(asset || Date.now());
  const curPrice = Number(row?.curPrice ?? row?.avgPrice ?? 0);
  const currentValue = Number(row?.currentValue ?? 0);
  const percentPnl = Number(row?.percentPnl ?? 0);
  const cashPnl = Number(row?.cashPnl ?? 0);
  const change = `${percentPnl >= 0 ? '+' : ''}${percentPnl.toFixed(1)} %`;
  return {
    id,
    title: row?.title ?? '',
    price: formatDollar(curPrice),
    value: formatDollar(currentValue),
    shares: formatShares(row?.size ?? 0),
    change,
    isProfit: cashPnl >= 0,
    iconPath: row?.icon ?? '',
    marketId: conditionId,
    polymarketId: conditionId || null,
  };
}

function mapClosedPosition(row) {
  const conditionId = row?.conditionId ?? '';
  const asset = row?.asset ?? '';
  const id = conditionId ? `${conditionId}${asset ? `_${asset}` : ''}` : String(asset || Date.now());
  const curPrice = Number(row?.curPrice ?? row?.avgPrice ?? 0);
  const totalBought = Number(row?.totalBought ?? 0);
  const realizedPnl = Number(row?.realizedPnl ?? 0);
  const percent = totalBought !== 0 ? (realizedPnl / totalBought) * 100 : realizedPnl;
  const change = `${percent >= 0 ? '+' : ''}${percent.toFixed(1)} %`;
  return {
    id,
    title: row?.title ?? '',
    price: formatDollar(curPrice),
    value: formatDollar(totalBought),
    shares: totalBought > 0 ? formatShares(totalBought) : '0',
    change,
    isProfit: realizedPnl >= 0,
    iconPath: row?.icon ?? '',
    marketId: conditionId,
    polymarketId: conditionId || null,
  };
}

async function resolvePositionAddresses(walletAddress) {
  const normalized = normalizeWalletAddress(walletAddress);
  if (!normalized) return [];
  const gamma = await fetchGammaProfile(normalized);
  const display = profileDisplayFromGamma(gamma);
  const addresses = new Set([normalized]);
  if (display.proxyWallet) addresses.add(display.proxyWallet);
  return [...addresses];
}

async function fetchPolymarketPositions(address, type = 'open') {
  const endpoint = type === 'closed' ? 'closed-positions' : 'positions';
  const url = new URL(`https://data-api.polymarket.com/${endpoint}`);
  url.searchParams.set('user', address);
  url.searchParams.set('limit', '100');
  url.searchParams.set('offset', '0');
  if (type !== 'closed') {
    url.searchParams.set('sizeThreshold', '0');
    url.searchParams.set('redeemable', 'false');
  }
  const res = await fetch(url.toString(), { headers: { Accept: 'application/json' } });
  if (!res.ok) return [];
  const json = await res.json();
  return Array.isArray(json) ? json : [];
}

async function resolveWalletAddressFromQuery({ polymarketAddress, username }) {
  const direct = normalizeWalletAddress(polymarketAddress);
  if (direct) return direct;
  if (!username || typeof username !== 'string') return null;
  const clean = username.trim().replace(/^@+/, '');
  if (!clean) return null;
  const searchUrl = new URL('https://gamma-api.polymarket.com/public-search');
  searchUrl.searchParams.set('q', clean);
  searchUrl.searchParams.set('search_profiles', 'true');
  searchUrl.searchParams.set('limit_per_type', '10');
  const res = await fetch(searchUrl.toString(), { headers: { Accept: 'application/json' } });
  if (!res.ok) return null;
  const body = await res.json();
  const profiles = Array.isArray(body?.profiles) ? body.profiles : [];
  for (const p of profiles) {
    const addr = normalizeWalletAddress(
      p?.proxyWallet ?? p?.wallet ?? p?.polymarketAddress ?? p?.address,
    );
    if (addr) return addr;
  }
  return null;
}

/** GET /users/following?type=following&timeFilter=... - list of users the current user follows (from metadata). Enriches name/username from Polymarket Gamma for addresses. */
router.get('/following', requireAuth, async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const type = (req.query.type || 'following').toString();
    const timeFilter = req.query.timeFilter || null;

    if (type !== 'following') {
      return success(res, { type: type || 'All', timeFilter, users: [] });
    }

    const currentWallet = await getCurrentUserWalletAddress(req.user.id);
    if (!currentWallet) return error(res, 'Wallet not available', 400);

    const { data: rows } = await supabaseAdmin
      .from('follows')
      .select('followed_wallet')
      .eq('follower_wallet', currentWallet);

    const followedWallets = [...new Set((rows || []).map((r) => normalizeWalletAddress(r.followed_wallet)).filter(Boolean))];
    const users = await Promise.all(followedWallets.map(resolveUserSummaryByWallet));

    return success(res, { type: 'following', timeFilter, users: users.filter(Boolean) });
  } catch (e) {
    console.error('[users] GET following error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** GET /users/profile - current user's profile (requireAuth). */
router.get('/profile', requireAuth, async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const { data: { user: authUser } } = await supabaseAdmin.auth.admin.getUserById(req.user.id);
    const email = authUser?.email ?? '';
    const profile = await ensureProfile(supabaseAdmin, req.user.id, email);
    const userJson = userToJson(profile || { user_id: req.user.id, email });
    return success(res, { user: userJson });
  } catch (e) {
    console.error('[users] GET profile error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** PUT /users/profile - update current user's profile (requireAuth).
 * Accepts either JSON body { name?, username?, bio? } or multipart with optional "avatar" file.
 */
router.put('/profile', requireAuth, upload.single('avatar'), async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const body = req.body || {};
    const updates = { updated_at: new Date().toISOString() };
    if (typeof body.name === 'string') updates.name = body.name.trim() || null;
    if (typeof body.username === 'string') {
      const cleaned = body.username.trim().replace(/^@+/, '');
      updates.username = cleaned || null;
    }
    if (typeof body.bio === 'string') updates.bio = body.bio.trim() || null;

    const currentWallet = await getCurrentUserWalletAddress(req.user.id);
    if (!currentWallet) return error(res, 'Wallet not available', 400);

    // If avatar file provided, upload to Supabase Storage and set avatar_url/avatar_path.
    if (req.file && supabaseAdmin) {
      try {
        const bucket = 'avatars';
        const ext = path.extname(req.file.originalname || '').toLowerCase() || '.jpg';
        const safeWallet = currentWallet.toLowerCase();
        const fileName = `${Date.now()}${ext}`;
        const storagePath = `${safeWallet}/${fileName}`;

        const { data: uploadData, error: uploadErr } = await supabaseAdmin.storage
          .from(bucket)
          .upload(storagePath, req.file.buffer, {
            contentType: req.file.mimetype || 'image/jpeg',
            upsert: true,
          });

        if (uploadErr) {
          console.error('[users] avatar upload error', uploadErr.message || uploadErr);
        } else if (uploadData?.path) {
          const { data: publicUrlData } = supabaseAdmin.storage.from(bucket).getPublicUrl(uploadData.path);
          const publicUrl = publicUrlData?.publicUrl || null;
          if (publicUrl) {
            updates.avatar_url = publicUrl;
            updates.avatar_path = uploadData.path;
          }
        }
      } catch (e) {
        console.error('[users] avatar upload exception', e.message || e);
      }
    }

    // Friendly pre-check for case-insensitive username uniqueness.
    if (updates.username) {
      const { data: existingUsername } = await supabaseAdmin
        .from('profiles')
        .select('wallet_address')
        .ilike('username', updates.username)
        .neq('wallet_address', currentWallet)
        .maybeSingle();
      if (existingUsername) {
        return error(res, 'Username already taken', 409);
      }
    }

    const { data: updated, error: updateErr } = await supabaseAdmin
      .from('profiles')
      .update(updates)
      .eq('wallet_address', currentWallet)
      .select()
      .single();

    if (updateErr) {
      if (updateErr.code === '23505') {
        return error(res, 'Username already taken', 409);
      }
      console.error('[users] PUT profile update error', updateErr.message);
      return error(res, updateErr.message || 'Update failed', 500);
    }
    return success(res, { user: userToJson(updated) });
  } catch (e) {
    console.error('[users] PUT profile error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** POST /users/:userId/follow - wallet-only follow (body: { polymarketAddress }). */
router.post('/:userId/follow', requireAuth, async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const body = req.body || {};
    const targetWallet = normalizeWalletAddress(body.polymarketAddress || req.params.userId);
    if (!targetWallet) return error(res, 'Provide valid polymarketAddress', 400);

    const currentWallet = await getCurrentUserWalletAddress(req.user.id);
    if (!currentWallet) return error(res, 'Wallet not available', 400);
    if (currentWallet === targetWallet) return error(res, 'Cannot follow self', 400);

    await getOrCreateWalletIdentity(currentWallet, req.user.id);
    await getOrCreateWalletIdentity(targetWallet, null);

    const { data: existingFollow } = await supabaseAdmin
      .from('follows')
      .select('follower_wallet, followed_wallet')
      .eq('follower_wallet', currentWallet)
      .eq('followed_wallet', targetWallet)
      .maybeSingle();
    if (!existingFollow) {
      const { error: followErr } = await supabaseAdmin
        .from('follows')
        .insert({
          follower_wallet: currentWallet,
          followed_wallet: targetWallet,
          created_at: new Date().toISOString(),
        });
      if (followErr) {
        return error(res, followErr.message || 'Follow failed', 500);
      }
      // Keep materialized counters hot for profile reads.
      await Promise.all([
        bumpProfileCounts(currentWallet, { followingDelta: 1 }),
        bumpProfileCounts(targetWallet, { followersDelta: 1 }),
      ]);
    }

    return success(res, { ok: true, followerWallet: currentWallet, followedWallet: targetWallet });
  } catch (e) {
    console.error('[users] POST follow error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** GET /users/resolve?walletAddress=0x... - normalized wallet identity envelope */
router.get('/resolve', async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const walletAddress = normalizeWalletAddress(req.query.walletAddress);
    if (!walletAddress) return error(res, 'Provide valid walletAddress', 400);
    const user = await resolveUserSummaryByWallet(walletAddress);
    if (!user) return error(res, 'User not found', 404);
    return success(res, { user });
  } catch (e) {
    console.error('[users] GET resolve error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** GET /users/stats?polymarketAddress=... - wallet-only stats from follows table */
router.get('/stats', async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const walletAddress = normalizeWalletAddress(req.query.polymarketAddress || req.query.walletAddress);
    if (!walletAddress) {
      return error(res, 'Provide polymarketAddress', 400);
    }

    const [{ count: followersCount }, { count: followingCount }] = await Promise.all([
      supabaseAdmin
        .from('follows')
        .select('*', { count: 'exact', head: true })
        .eq('followed_wallet', walletAddress),
      supabaseAdmin
        .from('follows')
        .select('*', { count: 'exact', head: true })
        .eq('follower_wallet', walletAddress),
    ]);

    return success(res, {
      followers: followersCount ?? 0,
      following: followingCount ?? 0,
      trades: null,
    });
  } catch (e) {
    console.error('[users] GET stats error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** GET /users/positions?type=open|closed&timeFilter=... - current user positions via Polymarket data-api */
router.get('/positions', requireAuth, async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const type = String(req.query.type || 'open').toLowerCase();
    if (type !== 'open' && type !== 'closed' && type !== 'all') {
      return error(res, 'type must be open, closed, or all', 400);
    }

    const currentWallet = await getCurrentUserWalletAddress(req.user.id);
    if (!currentWallet) return error(res, 'Wallet not available', 400);
    const addresses = await resolvePositionAddresses(currentWallet);

    const fetchTypes = type === 'all' ? ['open', 'closed'] : [type];
    const rows = [];
    for (const addr of addresses) {
      for (const t of fetchTypes) {
        const chunk = await fetchPolymarketPositions(addr, t);
        rows.push(...chunk.map((r) => ({ ...r, __kind: t })));
      }
    }

    const mapFn = type === 'closed' ? mapClosedPosition : mapOpenPosition;
    const mapped = rows
      .filter((r) => (type === 'all' ? true : r.__kind === type))
      .map((r) => (r.__kind === 'closed' ? mapClosedPosition(r) : mapFn(r)));

    return success(res, { positions: mapped });
  } catch (e) {
    console.error('[users] GET positions error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** GET /users/public/positions?polymarketAddress=0x...&type=open|closed|all */
router.get('/public/positions', async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const type = String(req.query.type || 'all').toLowerCase();
    if (type !== 'open' && type !== 'closed' && type !== 'all') {
      return error(res, 'type must be open, closed, or all', 400);
    }

    const walletAddress = await resolveWalletAddressFromQuery({
      polymarketAddress: req.query.polymarketAddress,
      username: req.query.username,
    });
    if (!walletAddress) {
      return error(res, 'Provide polymarketAddress or username', 400);
    }

    const addresses = await resolvePositionAddresses(walletAddress);
    const fetchTypes = type === 'all' ? ['open', 'closed'] : [type];
    const rows = [];
    for (const addr of addresses) {
      for (const t of fetchTypes) {
        const chunk = await fetchPolymarketPositions(addr, t);
        rows.push(...chunk.map((r) => ({ ...r, __kind: t })));
      }
    }

    const mapped = rows.map((r) =>
      r.__kind === 'closed' ? mapClosedPosition(r) : mapOpenPosition(r),
    );
    return success(res, { positions: mapped });
  } catch (e) {
    console.error('[users] GET public positions error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

/** DELETE /users/:userId/follow - wallet-only unfollow */
router.delete('/:userId/follow', requireAuth, async (req, res) => {
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const targetWallet = normalizeWalletAddress(
      req.query.polymarketAddress || req.body?.polymarketAddress || req.params.userId,
    );
    if (!targetWallet) return error(res, 'Provide valid polymarketAddress', 400);

    const currentWallet = await getCurrentUserWalletAddress(req.user.id);
    if (!currentWallet) return error(res, 'Wallet not available', 400);

    const { data: existingFollow } = await supabaseAdmin
      .from('follows')
      .select('follower_wallet, followed_wallet')
      .eq('follower_wallet', currentWallet)
      .eq('followed_wallet', targetWallet)
      .maybeSingle();

    if (existingFollow) {
      const { error: deleteErr } = await supabaseAdmin
        .from('follows')
        .delete()
        .eq('follower_wallet', currentWallet)
        .eq('followed_wallet', targetWallet);
      if (deleteErr) {
        return error(res, deleteErr.message || 'Unfollow failed', 500);
      }
      await Promise.all([
        bumpProfileCounts(currentWallet, { followingDelta: -1 }),
        bumpProfileCounts(targetWallet, { followersDelta: -1 }),
      ]);
    }
    return success(res, { ok: true, followerWallet: currentWallet, followedWallet: targetWallet });
  } catch (e) {
    console.error('[users] DELETE follow error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

export default router;
