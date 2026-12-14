-- خزنة الداتا الصحية: الدوا، الدورة، المية، الوزن.
-- الجهاز هو المصدر الأساسي. السيرفر بيخزّن نسخة مشفّرة (تشفير على مستوى العمود)
-- بمفتاح في supabase_vault، والوصول كله عن طريق دالتين، والجدول نفسه مقفول.

create table if not exists public.health_vault (
  user_id uuid primary key references auth.users(id) on delete cascade,
  payload_enc bytea not null,
  rev int not null default 1,
  updated_at timestamptz not null default now()
);

alter table public.health_vault enable row level security;
-- مفيش أي policy: مفيش قراءة ولا كتابة مباشرة من العميل.

-- مفتاح التشفير مرة واحدة في الخزنة.
do $$
begin
  if not exists (select 1 from vault.secrets where name = 'health_vault_key') then
    perform vault.create_secret(
      encode(gen_random_bytes(32), 'hex'),
      'health_vault_key',
      'مفتاح تشفير الداتا الصحية'
    );
  end if;
end $$;

create or replace function public.health_vault_key()
returns text
language sql
stable
security definer
set search_path = public, vault
as $$
  select decrypted_secret from vault.decrypted_secrets where name = 'health_vault_key';
$$;

revoke all on function public.health_vault_key() from anon, authenticated;

-- حفظ: العميل بيبعت الـJSON، السيرفر بيشفّره ويخزّنه.
create or replace function public.health_save(p_payload jsonb)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_key text := public.health_vault_key();
  v_rev int;
begin
  if v_user is null then
    raise exception 'not_authenticated';
  end if;
  if v_key is null then
    raise exception 'no_key';
  end if;

  insert into public.health_vault(user_id, payload_enc, rev, updated_at)
  values (v_user, pgp_sym_encrypt(p_payload::text, v_key), 1, now())
  on conflict (user_id) do update set
    payload_enc = excluded.payload_enc,
    rev = public.health_vault.rev + 1,
    updated_at = now()
  returning rev into v_rev;

  return v_rev;
end $$;

-- استرجاع: بيرجّع الـJSON مفكوك لصاحبه بس.
create or replace function public.health_load()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_key text := public.health_vault_key();
  v_enc bytea;
  v_rev int;
  v_updated timestamptz;
begin
  if v_user is null then
    raise exception 'not_authenticated';
  end if;

  select payload_enc, rev, updated_at into v_enc, v_rev, v_updated
  from public.health_vault where user_id = v_user;

  if v_enc is null then
    return null;
  end if;

  return jsonb_build_object(
    'rev', v_rev,
    'updated_at', v_updated,
    'payload', pgp_sym_decrypt(v_enc, v_key)::jsonb
  );
end $$;

-- بصمة بسيطة (بدون فك تشفير) عشان العميل يعرف فيه نسخة أحدث ولا لأ.
create or replace function public.health_meta()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object('rev', rev, 'updated_at', updated_at)
  from public.health_vault where user_id = auth.uid();
$$;

grant execute on function public.health_save(jsonb) to authenticated;
grant execute on function public.health_load() to authenticated;
grant execute on function public.health_meta() to authenticated;

-- المفتاح مايتقراش غير جوه الدوال (من غير كده PUBLIC بياخد EXECUTE افتراضيًا).
revoke all on function public.health_vault_key() from public;
revoke all on function public.health_vault_key() from anon, authenticated;
revoke all on function public.health_save(jsonb) from public;
revoke all on function public.health_load() from public;
revoke all on function public.health_meta() from public;
grant execute on function public.health_save(jsonb) to authenticated;
grant execute on function public.health_load() to authenticated;
grant execute on function public.health_meta() to authenticated;
