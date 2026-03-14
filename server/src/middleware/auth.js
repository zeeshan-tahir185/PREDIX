import { createClient } from '@supabase/supabase-js';
import { config } from '../config.js';
import { error } from '../lib/response.js';

const supabase = config.supabase.url && config.supabase.anonKey
  ? createClient(config.supabase.url, config.supabase.anonKey)
  : null;

/**
 * Verify Supabase JWT from Authorization: Bearer <token>
 * Attaches req.user = { id, email } from the JWT (and optionally from DB profile).
 */
export async function requireAuth(req, res, next) {
  const authHeader = req.headers.authorization;
  const token = authHeader?.startsWith('Bearer ') ? authHeader.slice(7) : null;

  if (!token) {
    return error(res, 'Unauthorized', 401);
  }

  if (!supabase) {
    return error(res, 'Auth not configured', 503);
  }

  try {
    const { data: { user }, error: authError } = await supabase.auth.getUser(token);
    if (authError || !user) {
      return error(res, authError?.message || 'Invalid or expired token', 401);
    }
    req.user = {
      id: user.id,
      email: user.email ?? '',
    };
    next();
  } catch (e) {
    return error(res, 'Invalid token', 401);
  }
}
