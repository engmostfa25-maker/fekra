-- أسعار الذهب والدولار: سحب واحد يوميًا على السيرفر، ومخزّن لكل المستخدمين.
-- التكلفة: طلبين HTTP في اليوم مهما زاد عدد المستخدمين.

create extension if not exists pg_cron;
create extension if not exists pg_net;

create table if not exists public.price_snapshots (
  day date primary key,
  gold_usd_oz numeric not null,
  usd_egp numeric not null,
  gold_egp_gram_24 numeric not null,
  gold_egp_gram_21 numeric not null,
  gold_egp_gram_18 numeric not null,
  gold_source text not null default 'gold-api.com',
  fx_source text not null default 'exchangerate-api.com',
  fetched_at timestamptz not null default now()
);

alter table public.price_snapshots enable row level security;

drop policy if exists "prices readable by everyone" on public.price_snapshots;
create policy "prices readable by everyone" on public.price_snapshots
  for select to anon, authenticated using (true);

create table if not exists public.price_fetch_requests (
  id bigserial primary key,
  request_id bigint not null,
  kind text not null,
  created_at timestamptz not null default now()
);

alter table public.price_fetch_requests enable row level security;

-- بيطلب السعرين من المصدرين (pg_net بيشتغل في الخلفية)
create or replace function public.request_price_fetch()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  gold_req bigint;
  fx_req bigint;
begin
  select net.http_get('https://api.gold-api.com/price/XAU') into gold_req;
  select net.http_get('https://open.er-api.com/v6/latest/USD') into fx_req;
  insert into public.price_fetch_requests(request_id, kind)
  values (gold_req, 'gold'), (fx_req, 'fx');
end $$;

-- بيقرا الردود ويحسب ويخزّن
create or replace function public.apply_price_fetch()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  gold_req bigint;
  fx_req bigint;
  gold_body text;
  fx_body text;
  gold_usd numeric;
  fx_rate numeric;
  gram_24 numeric;
begin
  select request_id into gold_req from public.price_fetch_requests
  where kind = 'gold' order by id desc limit 1;
  select request_id into fx_req from public.price_fetch_requests
  where kind = 'fx' order by id desc limit 1;
  if gold_req is null or fx_req is null then
    return;
  end if;

  select content into gold_body from net._http_response where id = gold_req;
  select content into fx_body from net._http_response where id = fx_req;
  if gold_body is null or fx_body is null then
    return;
  end if;

  gold_usd := (gold_body::jsonb ->> 'price')::numeric;
  fx_rate := (fx_body::jsonb -> 'rates' ->> 'EGP')::numeric;
  if gold_usd is null or fx_rate is null or gold_usd <= 0 or fx_rate <= 0 then
    return;
  end if;

  gram_24 := gold_usd / 31.1034768 * fx_rate;

  insert into public.price_snapshots(
    day, gold_usd_oz, usd_egp,
    gold_egp_gram_24, gold_egp_gram_21, gold_egp_gram_18
  ) values (
    (now() at time zone 'Africa/Cairo')::date,
    round(gold_usd, 2),
    round(fx_rate, 4),
    round(gram_24, 2),
    round(gram_24 * 21 / 24, 2),
    round(gram_24 * 18 / 24, 2)
  )
  on conflict (day) do update set
    gold_usd_oz = excluded.gold_usd_oz,
    usd_egp = excluded.usd_egp,
    gold_egp_gram_24 = excluded.gold_egp_gram_24,
    gold_egp_gram_21 = excluded.gold_egp_gram_21,
    gold_egp_gram_18 = excluded.gold_egp_gram_18,
    fetched_at = now();
end $$;

revoke all on function public.request_price_fetch() from anon, authenticated;
revoke all on function public.apply_price_fetch() from anon, authenticated;

select cron.schedule('prices-fetch', '10 6 * * *', $$select public.request_price_fetch()$$);
select cron.schedule('prices-apply', '11 6 * * *', $$select public.apply_price_fetch()$$);
