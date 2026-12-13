-- Company / Team Groups for imin (Friends tab -> Nhóm)
-- Run this in Supabase Dashboard -> SQL Editor

create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 1 and 60),
  invite_code text not null unique,
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.group_members (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  unique (group_id, user_id)
);

create index if not exists idx_group_members_user on public.group_members(user_id);
create index if not exists idx_group_members_group on public.group_members(group_id);

alter table public.groups enable row level security;
alter table public.group_members enable row level security;

-- Helper to check membership without recursive RLS
create or replace function public.is_group_member(p_group_id uuid, p_user_id uuid)
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id = p_user_id
  );
$$;

-- Groups policies
drop policy if exists "groups_select_member" on public.groups;
create policy "groups_select_member" on public.groups
  for select to authenticated
  using (created_by = auth.uid() or public.is_group_member(id, auth.uid()));

drop policy if exists "groups_insert_owner" on public.groups;
create policy "groups_insert_owner" on public.groups
  for insert to authenticated
  with check (created_by = auth.uid());

drop policy if exists "groups_delete_owner" on public.groups;
create policy "groups_delete_owner" on public.groups
  for delete to authenticated
  using (created_by = auth.uid());

-- Group members policies
drop policy if exists "group_members_select_shared" on public.group_members;
create policy "group_members_select_shared" on public.group_members
  for select to authenticated
  using (public.is_group_member(group_id, auth.uid()));

drop policy if exists "group_members_insert_self" on public.group_members;
create policy "group_members_insert_self" on public.group_members
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists "group_members_delete_self" on public.group_members;
create policy "group_members_delete_self" on public.group_members
  for delete to authenticated
  using (user_id = auth.uid());

-- Allow group members to see each other's moments without 1-to-1 friendship
drop policy if exists "moments_select_group_members" on public.moments;
create policy "moments_select_group_members" on public.moments
  for select to authenticated
  using (
    sender_id = auth.uid()
    or exists (
      select 1
      from public.group_members gm1
      join public.group_members gm2 on gm1.group_id = gm2.group_id
      where gm1.user_id = auth.uid()
        and gm2.user_id = moments.sender_id
    )
  );

-- Join by invite code / share link (atomic & safe under strict groups RLS)
create or replace function public.join_group_by_code(p_invite_code text)
returns public.groups
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := upper(trim(coalesce(p_invite_code, '')));
  v_group public.groups;
begin
  if auth.uid() is null then
    raise exception 'Chưa đăng nhập.';
  end if;
  if v_code = '' then
    raise exception 'Mã nhóm không hợp lệ.';
  end if;

  select * into v_group
  from public.groups
  where upper(invite_code) = v_code
  limit 1;

  if not found then
    raise exception 'Không tìm thấy nhóm với mã %.', v_code;
  end if;

  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, auth.uid(), 'member')
  on conflict (group_id, user_id) do nothing;

  return v_group;
end;
$$;
