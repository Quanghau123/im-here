-- imin (Locket + Friends) Supabase Schema
-- Run this in Supabase Dashboard -> SQL Editor

create extension if not exists pgcrypto;

-- 1. Profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null check (username ~ '^[a-z0-9_]{3,24}$'),
  display_name text not null check (char_length(display_name) between 1 and 50),
  expo_push_token text,
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "Profiles are readable by authenticated users"
  on public.profiles for select
  to authenticated
  using (true);

create policy "Users can insert own profile"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

create policy "Users can update own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id);

-- 2. Friendships
create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles(id) on delete cascade,
  addressee_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  constraint friendships_no_self check (requester_id <> addressee_id)
);

create unique index if not exists friendships_pair_unique
  on public.friendships (least(requester_id, addressee_id), greatest(requester_id, addressee_id));

alter table public.friendships enable row level security;

create policy "Users can read their friendships"
  on public.friendships for select
  to authenticated
  using (auth.uid() = requester_id or auth.uid() = addressee_id);

create policy "Users can send friend requests"
  on public.friendships for insert
  to authenticated
  with check (auth.uid() = requester_id and status = 'pending');

create policy "Addressee can accept friend requests"
  on public.friendships for update
  to authenticated
  using (auth.uid() = addressee_id);

create policy "Either user can remove friendship"
  on public.friendships for delete
  to authenticated
  using (auth.uid() = requester_id or auth.uid() = addressee_id);

-- Helper: check if two users are accepted friends
create or replace function public.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester_id = a and f.addressee_id = b)
        or (f.requester_id = b and f.addressee_id = a))
  );
$$;

-- 3. Moments (Locket feed)
create table if not exists public.moments (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  media_path text not null,
  media_type text not null default 'photo' check (media_type in ('photo', 'video')),
  caption text not null default '' check (char_length(caption) <= 120),
  recipient_ids uuid[],
  created_at timestamptz not null default now()
);

create index if not exists moments_created_idx on public.moments (created_at desc);

alter table public.moments enable row level security;

create policy "Sender and targeted friends can read moments"
  on public.moments for select
  to authenticated
  using (
    auth.uid() = sender_id
    or (
      public.are_friends(auth.uid(), sender_id)
      and (recipient_ids is null or cardinality(recipient_ids) = 0 or auth.uid() = any(recipient_ids))
    )
  );

create policy "Users can insert own moments"
  on public.moments for insert
  to authenticated
  with check (auth.uid() = sender_id);

create policy "Users can delete own moments"
  on public.moments for delete
  to authenticated
  using (auth.uid() = sender_id);

-- 4. Moment Reactions
create table if not exists public.moment_reactions (
  id uuid primary key default gen_random_uuid(),
  moment_id uuid not null references public.moments(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 8),
  created_at timestamptz not null default now(),
  unique (moment_id, user_id)
);

alter table public.moment_reactions enable row level security;

create policy "Users can read reactions on visible moments"
  on public.moment_reactions for select
  to authenticated
  using (
    exists (
      select 1 from public.moments m
      where m.id = moment_id
        and (
          m.sender_id = auth.uid()
          or (
            public.are_friends(auth.uid(), m.sender_id)
            and (m.recipient_ids is null or cardinality(m.recipient_ids) = 0 or auth.uid() = any(m.recipient_ids))
          )
        )
    )
  );

create policy "Users can upsert own reactions"
  on public.moment_reactions for insert
  to authenticated
  with check (auth.uid() = user_id);

create policy "Users can update own reactions"
  on public.moment_reactions for update
  to authenticated
  using (auth.uid() = user_id);

-- 5. Storage bucket for moments
insert into storage.buckets (id, name, public)
values ('moments', 'moments', true)
on conflict (id) do nothing;

create policy "Authenticated users can upload own moment media"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'moments' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "Anyone can read moment media"
  on storage.objects for select
  to public
  using (bucket_id = 'moments');

create policy "Users can delete own moment media"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'moments' and (storage.foldername(name))[1] = auth.uid()::text);

-- 6. Enable Realtime
alter publication supabase_realtime add table public.moments;
alter publication supabase_realtime add table public.moment_reactions;
alter publication supabase_realtime add table public.friendships;
