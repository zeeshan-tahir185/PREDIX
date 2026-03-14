import 'dotenv/config';

export const config = {
  port: parseInt(process.env.PORT || '3000', 10),
  appUrl: process.env.APP_URL || 'https://predix.social',
  /** 32-byte key (64 hex chars) for AES-256. Generate: node -e "console.log(require('crypto').randomBytes(32).toString('hex'))" */
  encryptionKey: process.env.ENCRYPTION_KEY || null,
  supabase: {
    url: process.env.SUPABASE_URL,
    serviceRoleKey: process.env.SUPABASE_SERVICE_ROLE_KEY,
    anonKey: process.env.SUPABASE_ANON_KEY,
  },
  /** Polygon RPC URL for on-chain USDC.e balanceOf. Defaults to public RPC if unset. */
  polygonRpcUrl: process.env.POLYGON_RPC_URL || 'https://polygon-bor-rpc.publicnode.com',
  /** Polymarket CLOB config */
  clobHost: process.env.CLOB_HOST || 'https://clob.polymarket.com',
  clobChainId: parseInt(process.env.CLOB_CHAIN_ID || '137', 10),
  clobSignatureType: parseInt(process.env.CLOB_SIGNATURE_TYPE || '0', 10),
};

if (!config.supabase.url || !config.supabase.serviceRoleKey) {
  console.warn('Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY. Auth will fail.');
}
if (!config.encryptionKey || config.encryptionKey.length < 64) {
  console.warn('ENCRYPTION_KEY should be 64 hex chars (32 bytes). Wallet keys cannot be stored safely.');
}
