-- Wallet-first identity tables.

drop table if exists public.follows cascade;
drop table if exists public.wallet_identities cascade;

create table public.wallet_identities (
  wallet_address text primary key,
  user_id uuid unique references auth.users(id) on delete set null,
  is_registered boolean not null default false,
  source text not null default 'polymarket' check (source in ('local', 'polymarket', 'merged')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint wallet_identities_wallet_address_format check (wallet_address ~ '^0x[a-f0-9]{40}$')
);

create table public.follows (
  follower_wallet text not null references public.wallet_identities(wallet_address) on delete cascade,
  followed_wallet text not null references public.wallet_identities(wallet_address) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_wallet, followed_wallet),
  constraint follows_no_self check (follower_wallet <> followed_wallet)
);

create index if not exists idx_follows_follower_wallet on public.follows(follower_wallet);
create index if not exists idx_follows_followed_wallet on public.follows(followed_wallet);

alter table public.wallet_identities enable row level security;
alter table public.follows enable row level security;

create policy "Service role only wallet identities"
  on public.wallet_identities for all using (false) with check (false);

create policy "Service role only follows"
  on public.follows for all using (false) with check (false);

