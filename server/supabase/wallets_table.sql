-- Run in Supabase SQL Editor. One row per user.

drop table if exists public.wallets cascade;

create table public.wallets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  wallet_address text not null unique,
  encrypted_private_key text not null,
  wallet_activated_at timestamptz null,
  balance numeric not null default 0,
  last_balance_sync_at timestamptz null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint wallets_wallet_address_format check (wallet_address ~ '^0x[a-fA-F0-9]{40}$')
);

create index if not exists idx_wallets_user_id on public.wallets(user_id);

alter table public.wallets enable row level security;

create policy "Service role only"
  on public.wallets for all using (false) with check (false);
