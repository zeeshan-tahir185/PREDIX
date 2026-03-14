import { supabaseAdmin } from './supabase.js';

const GAMMA_API = 'https://gamma-api.polymarket.com';

export function normalizeWalletAddress(value) {
  if (typeof value !== 'string') return null;
  const lower = value.trim().toLowerCase();
  return /^0x[a-f0-9]{40}$/.test(lower) ? lower : null;
}

export async function fetchGammaProfile(address) {
  const walletAddress = normalizeWalletAddress(address);
  if (!walletAddress) return null;
  try {
    const res = await fetch(
      `${GAMMA_API}/public-profile?address=${encodeURIComponent(walletAddress)}`,
      { headers: { Accept: 'application/json' } },
    );
    if (!res.ok) return null;
    const json = await res.json();
    return json && typeof json === 'object' ? json : null;
  } catch (_) {
    return null;
  }
}

export function profileDisplayFromGamma(gamma) {
  if (!gamma) return { name: null, username: null, avatarUrl: null, proxyWallet: null };
  const name = gamma.name ?? gamma.pseudonym ?? null;
  const username = name ? (String(name).startsWith('@') ? String(name) : `@${name}`) : null;
  return {
    name: name ?? null,
    username,
    avatarUrl: gamma.profileImage ?? null,
    proxyWallet: normalizeWalletAddress(gamma.proxyWallet),
  };
}

export async function getWalletAddressForUserId(userId) {
  if (!supabaseAdmin || !userId) return null;
  const { data: walletRow } = await supabaseAdmin
    .from('wallets')
    .select('wallet_address')
    .eq('user_id', userId)
    .maybeSingle();
  return normalizeWalletAddress(walletRow?.wallet_address);
}

export async function getOrCreateWalletIdentity(walletAddress, userId = null) {
  const normalized = normalizeWalletAddress(walletAddress);
  if (!normalized || !supabaseAdmin) return null;

  const { data: existing } = await supabaseAdmin
    .from('wallet_identities')
    .select('*')
    .eq('wallet_address', normalized)
    .maybeSingle();
  if (existing) return existing;

  const payload = {
    wallet_address: normalized,
    user_id: userId,
    is_registered: !!userId,
    source: userId ? 'local' : 'polymarket',
    updated_at: new Date().toISOString(),
  };
  const { data: inserted } = await supabaseAdmin
    .from('wallet_identities')
    .insert(payload)
    .select('*')
    .single();
  return inserted ?? null;
}

