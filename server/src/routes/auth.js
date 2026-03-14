import { Router } from 'express';
import crypto from 'crypto';
import { requireAuth } from '../middleware/auth.js';
import { supabaseAdmin } from '../lib/supabase.js';
import { success, error } from '../lib/response.js';
import { config } from '../config.js';
import { ensureWallet } from './wallet.js';
import { getOrCreateWalletIdentity } from '../lib/identity.js';

const router = Router();
const supabaseUrl = config.supabase?.url;
const supabaseAnonKey = config.supabase?.anonKey;

function generateReferralCode() {
  return crypto.randomBytes(4).toString('hex').toUpperCase();
}

/** Set auth user metadata: referral_code (for sharing). Called after verify/session. */
async function ensureReferralMetadata(supabase, userId) {
  const { data: { user } } = await supabase.auth.admin.getUserById(userId);
  if (!user?.user_metadata?.referral_code) {
    const meta = user?.user_metadata || {};
    await supabase.auth.admin.updateUserById(userId, {
      user_metadata: { ...meta, referral_code: generateReferralCode() },
    });
  }
}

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
  const walletAddress = wallet?.wallet_address?.toLowerCase() ?? null;
  if (!walletAddress) return null;

  const { data: existing } = await supabase
    .from('profiles')
    .select('*')
    .eq('wallet_address', walletAddress)
    .maybeSingle();
  if (existing) return existing;

  // Generate a deterministic "random" username based on wallet so every new signup gets one.
  // Example: 215d3f11 (first 8 chars of wallet without 0x).
  let username = null;
  try {
    const base = walletAddress.replace(/^0x/i, '').slice(0, 8);
    username = base;
  } catch (_) {
    username = null;
  }

  const { data: inserted, err } = await supabase.from('profiles').insert({
    user_id: userId,
    wallet_address: walletAddress,
    email: email || '',
    username,
    updated_at: new Date().toISOString(),
  }).select().single();
  if (err) return null;
  await getOrCreateWalletIdentity(walletAddress, userId);
  return inserted;
}

/**
 * POST /auth/send-code
 * Body: { email }
 * Calls Supabase to send 6-digit OTP to email.
 */
router.post('/send-code', async (req, res) => {
  const email = req.body?.email?.trim();
  console.log('[auth] POST /send-code', email ? `email=${email.replace(/(.{2}).*(@.*)/, '$1***$2')}` : 'no email');
  if (!email) {
    return error(res, 'Email is required', 400);
  }
  if (!supabaseUrl || !supabaseAnonKey) {
    return error(res, 'Auth not configured', 503);
  }
  try {
    const r = await fetch(`${supabaseUrl}/auth/v1/otp`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        apikey: supabaseAnonKey,
        Authorization: `Bearer ${supabaseAnonKey}`,
      },
      body: JSON.stringify({
        email,
        create_user: true,
        data: {},
      }),
    });
    const data = await r.json();
    if (!r.ok) {
      console.log('[auth] send-code failed', r.status, data?.msg || data?.error_description);
      return error(res, data?.msg || data?.error_description || 'Failed to send code', r.status);
    }
    console.log('[auth] send-code ok');
    return success(res, { message: 'Code sent' });
  } catch (e) {
    console.error('[auth] send-code error', e.message);
    return error(res, e.message || 'Send code failed', 500);
  }
});

/**
 * POST /auth/verify
 * Body: { email, token } (token = 6-digit code)
 * Verifies OTP with Supabase, ensures profile, returns { user, token }.
 */
router.post('/verify', async (req, res) => {
  const email = req.body?.email?.trim();
  const token = req.body?.token?.trim();
  console.log('[auth] POST /verify', email ? `email=${email.replace(/(.{2}).*(@.*)/, '$1***$2')}` : 'no email', token ? 'code=***' : 'no code');
  if (!email || !token) {
    return error(res, 'Email and code are required', 400);
  }
  if (!supabaseUrl || !supabaseAnonKey) {
    return error(res, 'Auth not configured', 503);
  }
  if (!supabaseAdmin) {
    return error(res, 'Auth not configured', 503);
  }
  try {
    const r = await fetch(`${supabaseUrl}/auth/v1/verify`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        apikey: supabaseAnonKey,
        Authorization: `Bearer ${supabaseAnonKey}`,
      },
      body: JSON.stringify({
        type: 'email',
        email,
        token,
      }),
    });
    const data = await r.json();
    if (!r.ok) {
      return error(res, data?.msg || data?.error_description || 'Invalid or expired code', r.status);
    }
    const accessToken = data?.access_token;
    const refreshToken = data?.refresh_token;
    if (!accessToken) {
      return error(res, 'Verification failed', 500);
    }
    const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(accessToken);
    if (authError || !user) {
      return error(res, authError?.message || 'Invalid session', 401);
    }
    const profile = await ensureProfile(supabaseAdmin, user.id, user.email);
    await ensureReferralMetadata(supabaseAdmin, user.id);
    const userJson = userToJson(profile || { id: user.id, email: user.email ?? '' });
    console.log('[auth] verify ok', 'userId=' + user.id);
    return success(res, {
      user: userJson,
      token: accessToken,
      refreshToken: refreshToken || null,
    });
  } catch (e) {
    console.error('[auth] verify error', e.message);
    return error(res, e.message || 'Verify failed', 500);
  }
});

/**
 * POST /auth/session
 * Body: { access_token } (Supabase access token from OTP verification)
 * Returns: { user, token } so the app can store token and use as Bearer.
 */
router.post('/session', async (req, res) => {
  const accessToken = req.body?.access_token || req.headers.authorization?.replace(/^Bearer\s+/i, '');
  console.log('[auth] POST /session', accessToken ? 'token=***' : 'no token');
  if (!accessToken) {
    return error(res, 'access_token required', 400);
  }
  if (!supabaseAdmin) {
    return error(res, 'Auth not configured', 503);
  }
  try {
    const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(accessToken);
    if (authError || !user) {
      return error(res, authError?.message || 'Invalid token', 401);
    }
    const profile = await ensureProfile(supabaseAdmin, user.id, user.email);
    await ensureReferralMetadata(supabaseAdmin, user.id);
    const userJson = userToJson(profile || { id: user.id, email: user.email ?? '' });
    console.log('[auth] session ok', 'userId=' + user.id);
    return success(res, {
      user: userJson,
      token: accessToken,
    });
  } catch (e) {
    console.error('[auth] session error', e.message);
    return error(res, e.message || 'Session failed', 500);
  }
});

/**
 * POST /auth/refresh
 * Body: { refresh_token }
 * Refreshes the access token using Supabase refresh token API.
 */
router.post('/refresh', async (req, res) => {
  const refreshToken = req.body?.refresh_token || req.headers.authorization?.replace(/^Bearer\s+/i, '');
  console.log('[auth] POST /refresh', refreshToken ? 'token=***' : 'no token');
  if (!refreshToken) {
    return error(res, 'refresh_token required', 400);
  }
  if (!supabaseUrl || !supabaseAnonKey) {
    return error(res, 'Auth not configured', 503);
  }
  try {
    const r = await fetch(`${supabaseUrl}/auth/v1/token?grant_type=refresh_token`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        apikey: supabaseAnonKey,
        Authorization: `Bearer ${supabaseAnonKey}`,
      },
      body: JSON.stringify({
        refresh_token: refreshToken,
      }),
    });
    const data = await r.json();
    if (!r.ok) {
      console.log('[auth] refresh failed', r.status, data?.msg || data?.error_description);
      return error(res, data?.msg || data?.error_description || 'Refresh failed', r.status);
    }
    const accessToken = data?.access_token;
    const newRefreshToken = data?.refresh_token;
    if (!accessToken) {
      return error(res, 'Refresh failed', 500);
    }
    const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(accessToken);
    if (authError || !user) {
      return error(res, authError?.message || 'Invalid session', 401);
    }
    const profile = await ensureProfile(supabaseAdmin, user.id, user.email);
    const userJson = userToJson(profile || { id: user.id, email: user.email ?? '' });
    console.log('[auth] refresh ok', 'userId=' + user.id);
    return success(res, {
      user: userJson,
      token: accessToken,
      refreshToken: newRefreshToken || refreshToken,
    });
  } catch (e) {
    console.error('[auth] refresh error', e.message);
    return error(res, e.message || 'Refresh failed', 500);
  }
});

/**
 * POST /auth/logout
 * Client clears token; this is a no-op for Supabase (client-side signOut).
 */
router.post('/logout', requireAuth, async (req, res) => {
  console.log('[auth] POST /logout', 'userId=' + req.user?.id);
  return success(res, {});
});

/**
 * DELETE /auth/account
 * Deletes the user (Supabase auth + profile). Requires admin or same user.
 */
router.delete('/account', requireAuth, async (req, res) => {
  console.log('[auth] DELETE /account', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    await supabaseAdmin.from('profiles').delete().eq('id', req.user.id);
    await supabaseAdmin.auth.admin.deleteUser(req.user.id);
    console.log('[auth] account deleted');
    return success(res, {});
  } catch (e) {
    console.error('[auth] delete account error', e.message);
    return error(res, e.message || 'Delete account failed', 500);
  }
});

export default router;
