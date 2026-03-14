import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import { supabaseAdmin } from '../lib/supabase.js';
import { success, error } from '../lib/response.js';
import { config } from '../config.js';

const router = Router();

/** Find auth user whose user_metadata.referral_code matches (one page only – for validate). */
async function findUserByReferralCode(code) {
  const normalized = (code || '').trim().toUpperCase();
  if (!normalized) return null;
  const { data, error: err } = await supabaseAdmin.auth.admin.listUsers({ page: 1, perPage: 1000 });
  if (err || !data?.users?.length) return null;
  return data.users.find((u) => (u.user_metadata?.referral_code || '').toUpperCase() === normalized) ?? null;
}

// GET /referrals/validate?code=...
router.get('/validate', async (req, res) => {
  const code = (req.query?.code ?? '').trim();
  console.log('[referrals] GET /validate', code ? 'code=***' : 'no code');
  if (!supabaseAdmin) return res.status(200).json({ valid: false });
  try {
    const referrer = await findUserByReferralCode(code);
    if (!referrer) {
      console.log('[referrals] validate invalid');
      return res.status(200).json({ valid: false });
    }
    console.log('[referrals] validate ok', 'referrerId=' + referrer.id);
    const { data: profile } = await supabaseAdmin.from('profiles').select('name, username, avatar_url, avatar_path').eq('id', referrer.id).single();
    return res.status(200).json({
      valid: true,
      referrer: profile ? { name: profile.name, username: profile.username, profileImage: profile.avatar_url ?? profile.avatar_path } : {},
      estimatedReward: '$0.00',
    });
  } catch (e) {
    console.error('[referrals] validate error', e.message);
    return res.status(200).json({ valid: false });
  }
});

// POST /referrals/apply  { code }  – just set user_metadata.referred_by (tracking only)
router.post('/apply', requireAuth, async (req, res) => {
  const code = (req.body?.code ?? '').trim();
  console.log('[referrals] POST /apply', 'userId=' + req.user?.id, code ? 'code=***' : 'no code');
  if (!code) return res.status(400).json({ success: false, message: 'Code is required' });
  if (!supabaseAdmin) return res.status(503).json({ success: false, message: 'Not configured' });
  try {
    const referrer = await findUserByReferralCode(code);
    if (!referrer) {
      console.log('[referrals] apply invalid code');
      return res.status(200).json({ success: false, message: 'Invalid referral code' });
    }
    if (referrer.id === req.user.id) {
      console.log('[referrals] apply own code');
      return res.status(200).json({ success: false, message: "Can't use your own code" });
    }
    const { data: { user } } = await supabaseAdmin.auth.admin.getUserById(req.user.id);
    const meta = user?.user_metadata || {};
    if (meta.referred_by) {
      console.log('[referrals] apply already applied');
      return res.status(200).json({ success: false, message: 'Already applied a referral code' });
    }
    await supabaseAdmin.auth.admin.updateUserById(req.user.id, {
      user_metadata: { ...meta, referred_by: referrer.id },
    });
    const { data: profile } = await supabaseAdmin.from('profiles').select('name').eq('id', referrer.id).single();
    console.log('[referrals] apply ok', 'referred_by=' + referrer.id);
    return res.status(200).json({ success: true, message: 'Referral code applied', referrerName: profile?.name ?? null });
  } catch (e) {
    console.error('[referrals] apply error', e.message);
    return res.status(500).json({ success: false, message: e.message || 'Failed' });
  }
});

// GET /referrals/status
router.get('/status', requireAuth, async (req, res) => {
  console.log('[referrals] GET /status', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return res.status(200).json({ hasAppliedCode: false });
  try {
    const { data: { user } } = await supabaseAdmin.auth.admin.getUserById(req.user.id);
    return res.status(200).json({ hasAppliedCode: !!user?.user_metadata?.referred_by });
  } catch (e) {
    console.error('[referrals] status error', e.message);
    return res.status(200).json({ hasAppliedCode: false });
  }
});

// GET /referrals  – your code + link only (no income, no list of referred users for now)
router.get('/', requireAuth, async (req, res) => {
  console.log('[referrals] GET /', 'userId=' + req.user?.id);
  if (!supabaseAdmin) return error(res, 'Not configured', 503);
  try {
    const { data: { user } } = await supabaseAdmin.auth.admin.getUserById(req.user.id);
    const code = user?.user_metadata?.referral_code ?? null;
    const link = code ? `${config.appUrl}/r/${code}` : '';
    return success(res, {
      totalEarned: '0.00',
      earnedLast7d: '0.00',
      friendsReferred: 0,
      referralLink: link,
      referralCode: code,
      referrals: [],
    });
  } catch (e) {
    console.error('[referrals] list error', e.message);
    return error(res, e.message || 'Failed', 500);
  }
});

export default router;
