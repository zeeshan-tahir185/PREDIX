-- Wallet-first profile schema (hard migration safe when DB has no users).

drop table if exists public.profiles cascade;

create table public.profiles (
  wallet_address text primary key,
  user_id uuid unique references auth.users(id) on delete set null,
  email text not null default '',
  name text,
  username text,
  handle text,
  avatar_url text,
  avatar_path text,
  bio text,
  balance numeric,
  profit text,
  trades text,
  followers integer not null default 0,
  following integer not null default 0,
  chart_data jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_wallet_address_format check (wallet_address ~ '^0x[a-f0-9]{40}$'),
  constraint profiles_username_no_at check (username is null or username !~ '^@')
);

create index if not exists idx_profiles_user_id on public.profiles(user_id);
create index if not exists idx_profiles_username on public.profiles(username);
create unique index if not exists idx_profiles_username_unique_ci
  on public.profiles (lower(username))
  where username is not null and length(trim(username)) > 0;

alter table public.profiles enable row level security;

create policy "Users can read own profile"
  on public.profiles for select
  using (auth.uid() = user_id);

create policy "Users can update own profile"
  on public.profiles for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
