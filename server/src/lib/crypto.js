import crypto from 'crypto';
import { config } from '../config.js';

const ALGO = 'aes-256-cbc';
const KEY_LEN = 32;

function getKey() {
  const raw = config.encryptionKey;
  if (!raw || typeof raw !== 'string') throw new Error('ENCRYPTION_KEY not set');
  const buf = Buffer.from(raw, 'hex');
  if (buf.length !== KEY_LEN) throw new Error('ENCRYPTION_KEY must be 64 hex chars (32 bytes)');
  return buf;
}

/**
 * Encrypt plaintext (e.g. private key). Returns "iv:ciphertext" both hex.
 */
export function encrypt(plaintext) {
  const key = getKey();
  const iv = crypto.randomBytes(16);
  const c = crypto.createCipheriv(ALGO, key, iv);
  const enc = Buffer.concat([c.update(plaintext, 'utf8'), c.final()]);
  return `${iv.toString('hex')}:${enc.toString('hex')}`;
}

/**
 * Decrypt "iv:ciphertext" (hex) back to plaintext.
 */
export function decrypt(encrypted) {
  const key = getKey();
  const [ivHex, encHex] = encrypted.split(':');
  if (!ivHex || !encHex) throw new Error('Invalid encrypted format');
  const iv = Buffer.from(ivHex, 'hex');
  const enc = Buffer.from(encHex, 'hex');
  const d = crypto.createDecipheriv(ALGO, key, iv);
  return d.update(enc) + d.final('utf8');
}
