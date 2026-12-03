create table if not exists public.promo_codes (
  code text primary key,
  duration_days int not null default 30,
  max_uses int not null default 1,
  used_count int not null default 0,
  active boolean not null default true,
  expires_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.promo_redemptions (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id),
  code text not null references public.promo_codes(code),
  redeemed_at timestamptz not null default now(),
  unique (user_id, code)
);

alter table public.promo_codes enable row level security;
alter table public.promo_redemptions enable row level security;

create or replace function public.redeem_promo_code(input_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  c promo_codes%rowtype;
  new_expires timestamptz;
begin
  if uid is null then
    return jsonb_build_object('success', false, 'error', 'not_authenticated');
  end if;
  select * into c from promo_codes where code = upper(trim(input_code)) and active;
  if not found then
    return jsonb_build_object('success', false, 'error', 'invalid_code');
  end if;
  if c.expires_at is not null and c.expires_at < now() then
    return jsonb_build_object('success', false, 'error', 'expired_code');
  end if;
  if c.used_count >= c.max_uses then
    return jsonb_build_object('success', false, 'error', 'code_fully_used');
  end if;
  insert into promo_redemptions (user_id, code) values (uid, c.code);
  update promo_codes set used_count = used_count + 1 where code = c.code;
  new_expires := now() + make_interval(days => c.duration_days);
  return jsonb_build_object('success', true, 'duration_days', c.duration_days, 'expires_at', new_expires);
exception when unique_violation then
  return jsonb_build_object('success', false, 'error', 'already_redeemed');
end;
$$;

grant execute on function public.redeem_promo_code(text) to authenticated;
