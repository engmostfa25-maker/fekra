-- قايمة مشتريات مشتركة: القايمة، الأعضاء، العناصر، والانضمام بكود.
-- الصلاحيات: العضو بيقرا ويضيف ويعدّل، صاحب القايمة بس بيمسحها.

create table if not exists public.shared_lists (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null default 'قايمة المشتريات',
  join_code text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.shared_list_members (
  list_id uuid not null references public.shared_lists(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (list_id, user_id)
);

create table if not exists public.shared_list_items (
  id uuid primary key default gen_random_uuid(),
  list_id uuid not null references public.shared_lists(id) on delete cascade,
  title text not null,
  done boolean not null default false,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists shared_list_items_list_idx
  on public.shared_list_items(list_id, created_at);
create index if not exists shared_list_members_user_idx
  on public.shared_list_members(user_id);

alter table public.shared_lists enable row level security;
alter table public.shared_list_members enable row level security;
alter table public.shared_list_items enable row level security;

create or replace function public.shared_list_is_member(p_list uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.shared_list_members m
    where m.list_id = p_list and m.user_id = auth.uid()
  ) or exists (
    select 1 from public.shared_lists l
    where l.id = p_list and l.owner_id = auth.uid()
  );
$$;

drop policy if exists "member reads list" on public.shared_lists;
create policy "member reads list" on public.shared_lists
  for select using (public.shared_list_is_member(id));

drop policy if exists "owner creates list" on public.shared_lists;
create policy "owner creates list" on public.shared_lists
  for insert with check (auth.uid() = owner_id);

drop policy if exists "owner updates list" on public.shared_lists;
create policy "owner updates list" on public.shared_lists
  for update using (auth.uid() = owner_id) with check (auth.uid() = owner_id);

drop policy if exists "owner deletes list" on public.shared_lists;
create policy "owner deletes list" on public.shared_lists
  for delete using (auth.uid() = owner_id);

drop policy if exists "member reads members" on public.shared_list_members;
create policy "member reads members" on public.shared_list_members
  for select using (public.shared_list_is_member(list_id));

drop policy if exists "member leaves list" on public.shared_list_members;
create policy "member leaves list" on public.shared_list_members
  for delete using (auth.uid() = user_id);

drop policy if exists "member reads items" on public.shared_list_items;
create policy "member reads items" on public.shared_list_items
  for select using (public.shared_list_is_member(list_id));

drop policy if exists "member adds items" on public.shared_list_items;
create policy "member adds items" on public.shared_list_items
  for insert with check (public.shared_list_is_member(list_id));

drop policy if exists "member updates items" on public.shared_list_items;
create policy "member updates items" on public.shared_list_items
  for update using (public.shared_list_is_member(list_id))
  with check (public.shared_list_is_member(list_id));

drop policy if exists "member deletes items" on public.shared_list_items;
create policy "member deletes items" on public.shared_list_items
  for delete using (public.shared_list_is_member(list_id));

create or replace function public.shared_list_new_code()
returns text
language plpgsql
volatile
as $$
declare
  alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  code text;
  i int;
begin
  loop
    code := '';
    for i in 1..6 loop
      code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists (select 1 from public.shared_lists where join_code = code);
  end loop;
  return code;
end $$;

create or replace function public.create_shared_list(p_name text default 'قايمة المشتريات')
returns public.shared_lists
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.shared_lists;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated';
  end if;
  insert into public.shared_lists(owner_id, name, join_code)
  values (
    auth.uid(),
    coalesce(nullif(trim(p_name), ''), 'قايمة المشتريات'),
    public.shared_list_new_code()
  )
  returning * into v_row;
  insert into public.shared_list_members(list_id, user_id)
  values (v_row.id, auth.uid())
  on conflict do nothing;
  return v_row;
end $$;

create or replace function public.join_shared_list(p_code text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated';
  end if;
  select id into v_id from public.shared_lists
  where upper(join_code) = upper(trim(p_code));
  if v_id is null then
    raise exception 'code_not_found';
  end if;
  insert into public.shared_list_members(list_id, user_id)
  values (v_id, auth.uid())
  on conflict do nothing;
  return v_id;
end $$;

grant execute on function public.create_shared_list(text) to authenticated;
grant execute on function public.join_shared_list(text) to authenticated;
grant execute on function public.shared_list_is_member(uuid) to authenticated;
