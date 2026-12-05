create table if not exists public.vault_watch (
  user_id uuid primary key references auth.users(id),
  enabled boolean not null default true,
  trusted_name text not null default '',
  trusted_email text not null default '',
  trusted_phone text not null default '',
  inactivity_days int not null default 60,
  last_activity_at timestamptz not null default now(),
  warn_sent_at timestamptz,
  delivered_at timestamptz,
  cancel_token uuid not null default gen_random_uuid(),
  updated_at timestamptz not null default now()
);

alter table public.vault_watch enable row level security;

drop policy if exists "own vault row" on public.vault_watch;
create policy "own vault row" on public.vault_watch
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
