-- ============================================================================
-- Loop (free TikTok-clone MVP) — Supabase schema + Row Level Security
-- ----------------------------------------------------------------------------
-- Run this ONCE in the Supabase dashboard: SQL Editor -> New query ->
-- paste this whole file -> Run. Safe to re-run (idempotent-ish).
--
-- Data model mirrors the original Firestore plan (firestore.rules):
--   profiles, videos, comments, likes, follows, chats + chat_members,
--   messages, notifications, live_rooms, live_chat_messages, reports, blocks.
--
-- Principles:
-- - Public read where it makes sense (profiles, active videos, comments,
--   likes, follows, live rooms/chat) — like a public short-video app.
-- - Writes are owner-only: you can only create/edit/delete your own rows.
-- - Messages are visible only to members of that chat.
-- - Reports are insert-only for users; the owner reviews them in the
--   Supabase dashboard (Table Editor), which bypasses RLS.
-- - Counters (followers/likes/comments) are maintained by triggers, and
--   direct edits to counter columns are reverted by protect triggers.
-- - The app uses the anon key; RLS below is what actually guards the data.
--   NEVER put the service_role key in the app.
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- Tables
-- ----------------------------------------------------------------------------

-- One row per auth user. id = auth.users.id. username is null until the
-- username-setup step in the app.
create table if not exists public.profiles (
  id              uuid primary key references auth.users (id) on delete cascade,
  username        text unique
                    check (username is null or username ~ '^[a-z0-9._]{3,24}$'),
  display_name    text not null default '',
  photo_url       text,
  bio             text not null default '' check (char_length(bio) <= 300),
  followers_count integer not null default 0 check (followers_count >= 0),
  following_count integer not null default 0 check (following_count >= 0),
  likes_count     integer not null default 0 check (likes_count >= 0),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create table if not exists public.videos (
  id             uuid primary key default gen_random_uuid(),
  owner_id       uuid not null references public.profiles (id) on delete cascade,
  video_url      text not null,          -- Supabase Storage public URL (Week 2; R2 baad mein)
  thumbnail_url  text,
  caption        text not null default '' check (char_length(caption) <= 2200),
  duration_sec   integer check (duration_sec is null or duration_sec <= 60),
  status         text not null default 'active'
                   check (status in ('active', 'removed')),
  likes_count    integer not null default 0 check (likes_count >= 0),
  comments_count integer not null default 0 check (comments_count >= 0),
  shares_count   integer not null default 0 check (shares_count >= 0),
  views_count    integer not null default 0 check (views_count >= 0),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);
create index if not exists videos_feed_idx
  on public.videos (status, created_at desc);
create index if not exists videos_owner_idx
  on public.videos (owner_id, created_at desc);

create table if not exists public.comments (
  id         uuid primary key default gen_random_uuid(),
  video_id   uuid not null references public.videos (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists comments_video_idx
  on public.comments (video_id, created_at);

-- Primary key (video_id, user_id) prevents double-like.
create table if not exists public.likes (
  video_id   uuid not null references public.videos (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (video_id, user_id)
);

-- Primary key (follower_id, following_id) prevents double-follow.
create table if not exists public.follows (
  follower_id  uuid not null references public.profiles (id) on delete cascade,
  following_id uuid not null references public.profiles (id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (follower_id, following_id),
  check (follower_id <> following_id)
);
create index if not exists follows_following_idx
  on public.follows (following_id);

-- Direct-message conversation (2 members in the MVP, via chat_members).
create table if not exists public.chats (
  id           uuid primary key default gen_random_uuid(),
  created_by   uuid not null references public.profiles (id) on delete cascade,
  last_message text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create table if not exists public.chat_members (
  chat_id   uuid not null references public.chats (id) on delete cascade,
  user_id   uuid not null references public.profiles (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (chat_id, user_id)
);
create index if not exists chat_members_user_idx
  on public.chat_members (user_id);

create table if not exists public.messages (
  id         uuid primary key default gen_random_uuid(),
  chat_id    uuid not null references public.chats (id) on delete cascade,
  sender_id  uuid not null references public.profiles (id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 2000),
  seen       boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists messages_chat_idx
  on public.messages (chat_id, created_at);

create table if not exists public.notifications (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles (id) on delete cascade, -- recipient
  from_user_id uuid not null references public.profiles (id) on delete cascade, -- actor
  type         text not null check (type in ('like', 'comment', 'follow', 'mention', 'live')),
  video_id     uuid references public.videos (id) on delete cascade,
  is_read      boolean not null default false,
  created_at   timestamptz not null default now()
);
create index if not exists notifications_user_idx
  on public.notifications (user_id, created_at desc);

create table if not exists public.live_rooms (
  id           uuid primary key default gen_random_uuid(),
  host_id      uuid not null references public.profiles (id) on delete cascade,
  title        text not null default '' check (char_length(title) <= 120),
  status       text not null default 'live' check (status in ('live', 'ended')),
  viewer_count integer not null default 0 check (viewer_count >= 0),
  started_at   timestamptz not null default now(),
  ended_at     timestamptz
);
create index if not exists live_rooms_status_idx
  on public.live_rooms (status, started_at desc);

create table if not exists public.live_chat_messages (
  id         uuid primary key default gen_random_uuid(),
  room_id    uuid not null references public.live_rooms (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 500),
  created_at timestamptz not null default now()
);
create index if not exists live_chat_room_idx
  on public.live_chat_messages (room_id, created_at);

-- Insert-only for users (see policies). Owner reviews in the dashboard.
create table if not exists public.reports (
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles (id) on delete cascade,
  target_type text not null check (target_type in ('video', 'user', 'comment', 'live_room')),
  target_id   uuid not null,
  reason      text not null check (char_length(reason) between 1 and 1000),
  status      text not null default 'open'
                check (status in ('open', 'reviewed', 'dismissed')),
  created_at  timestamptz not null default now()
);

-- Hafta 6 safety: user blocks. Ek user doosray ko ek hi dafa block
-- kar sakta hai (primary key pair); khud ko block nahi.
create table if not exists public.blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index if not exists blocks_blocked_idx
  on public.blocks (blocked_id);

-- ----------------------------------------------------------------------------
-- Helper functions (security definer so RLS checks do not recurse)
-- ----------------------------------------------------------------------------

create or replace function public.is_chat_member(p_chat_id uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.chat_members
    where chat_id = p_chat_id and user_id = auth.uid()
  );
$$;

create or replace function public.is_chat_creator(p_chat_id uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.chats
    where id = p_chat_id and created_by = auth.uid()
  );
$$;

-- ----------------------------------------------------------------------------
-- Counter triggers + counter protection
-- ----------------------------------------------------------------------------

create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- Direct (depth 1) writes may not set counters; trigger-driven updates
-- (depth > 1) may. Stops users faking their own follower/like counts.
create or replace function public.protect_profile_counters()
returns trigger language plpgsql as $$
begin
  if pg_trigger_depth() = 1 then
    if tg_op = 'INSERT' then
      new.followers_count = 0;
      new.following_count = 0;
      new.likes_count = 0;
    else
      new.followers_count = old.followers_count;
      new.following_count = old.following_count;
      new.likes_count = old.likes_count;
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.protect_video_counters()
returns trigger language plpgsql as $$
begin
  -- increment_share_count RPC ek khaas flag set karta hai; sirf tab
  -- shares_count badal sakta hai, baaki counters phir bhi protected.
  if pg_trigger_depth() = 1
     and coalesce(current_setting('loop.allow_share_count', true), '') = '1'
     and tg_op = 'UPDATE' then
    new.likes_count = old.likes_count;
    new.comments_count = old.comments_count;
    new.views_count = old.views_count;
    return new;
  end if;
  if pg_trigger_depth() = 1 then
    if tg_op = 'INSERT' then
      new.likes_count = 0;
      new.comments_count = 0;
      new.shares_count = 0;
      new.views_count = 0;
    else
      new.likes_count = old.likes_count;
      new.comments_count = old.comments_count;
      new.shares_count = old.shares_count;
      new.views_count = old.views_count;
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.on_like_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner uuid;
begin
  if tg_op = 'INSERT' then
    update public.videos set likes_count = likes_count + 1
      where id = new.video_id returning owner_id into v_owner;
    update public.profiles set likes_count = likes_count + 1
      where id = v_owner;
    return new;
  else
    update public.videos set likes_count = greatest(likes_count - 1, 0)
      where id = old.video_id returning owner_id into v_owner;
    update public.profiles set likes_count = greatest(likes_count - 1, 0)
      where id = v_owner;
    return old;
  end if;
end;
$$;

create or replace function public.on_comment_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    update public.videos set comments_count = comments_count + 1
      where id = new.video_id;
    return new;
  else
    update public.videos
      set comments_count = greatest(comments_count - 1, 0)
      where id = old.video_id;
    return old;
  end if;
end;
$$;

create or replace function public.on_follow_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    update public.profiles set followers_count = followers_count + 1
      where id = new.following_id;
    update public.profiles set following_count = following_count + 1
      where id = new.follower_id;
    return new;
  else
    update public.profiles
      set followers_count = greatest(followers_count - 1, 0)
      where id = old.following_id;
    update public.profiles
      set following_count = greatest(following_count - 1, 0)
      where id = old.follower_id;
    return old;
  end if;
end;
$$;

-- Only the receiver may flip `seen`; message body/sender/chat are immutable.
create or replace function public.protect_message_update()
returns trigger language plpgsql as $$
begin
  new.chat_id = old.chat_id;
  new.sender_id = old.sender_id;
  new.body = old.body;
  new.created_at = old.created_at;
  if auth.uid() = old.sender_id then
    new.seen = old.seen;
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before update on public.profiles
  for each row execute function public.touch_updated_at();
drop trigger if exists profiles_protect_counters on public.profiles;
create trigger profiles_protect_counters before insert or update on public.profiles
  for each row execute function public.protect_profile_counters();

drop trigger if exists videos_touch on public.videos;
create trigger videos_touch before update on public.videos
  for each row execute function public.touch_updated_at();
drop trigger if exists videos_protect_counters on public.videos;
create trigger videos_protect_counters before insert or update on public.videos
  for each row execute function public.protect_video_counters();

drop trigger if exists comments_touch on public.comments;
create trigger comments_touch before update on public.comments
  for each row execute function public.touch_updated_at();

drop trigger if exists chats_touch on public.chats;
create trigger chats_touch before update on public.chats
  for each row execute function public.touch_updated_at();

drop trigger if exists likes_counter on public.likes;
create trigger likes_counter after insert or delete on public.likes
  for each row execute function public.on_like_change();

drop trigger if exists comments_counter on public.comments;
create trigger comments_counter after insert or delete on public.comments
  for each row execute function public.on_comment_change();

drop trigger if exists follows_counter on public.follows;
create trigger follows_counter after insert or delete on public.follows
  for each row execute function public.on_follow_change();

drop trigger if exists messages_protect on public.messages;
create trigger messages_protect before update on public.messages
  for each row execute function public.protect_message_update();

-- ----------------------------------------------------------------------------
-- Row Level Security
-- ----------------------------------------------------------------------------

alter table public.profiles           enable row level security;
alter table public.videos             enable row level security;
alter table public.comments           enable row level security;
alter table public.likes              enable row level security;
alter table public.follows            enable row level security;
alter table public.chats              enable row level security;
alter table public.chat_members       enable row level security;
alter table public.messages           enable row level security;
alter table public.notifications      enable row level security;
alter table public.live_rooms         enable row level security;
alter table public.live_chat_messages enable row level security;
alter table public.reports            enable row level security;
alter table public.blocks             enable row level security;

-- profiles: public read; create/edit only your own row; no delete.
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select to anon, authenticated using (true);
drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles
  for insert to authenticated with check (id = auth.uid());
drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles
  for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- videos: public read of active videos (owner also sees own removed ones);
-- create/edit/delete only your own.
drop policy if exists videos_select on public.videos;
create policy videos_select on public.videos
  for select to anon, authenticated
  using (status = 'active' or owner_id = auth.uid());
drop policy if exists videos_insert on public.videos;
create policy videos_insert on public.videos
  for insert to authenticated
  with check (owner_id = auth.uid() and status = 'active');
drop policy if exists videos_update on public.videos;
create policy videos_update on public.videos
  for update to authenticated
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists videos_delete on public.videos;
create policy videos_delete on public.videos
  for delete to authenticated using (owner_id = auth.uid());

-- comments: public read; write only your own.
drop policy if exists comments_select on public.comments;
create policy comments_select on public.comments
  for select to anon, authenticated using (true);
drop policy if exists comments_insert on public.comments;
create policy comments_insert on public.comments
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists comments_update on public.comments;
create policy comments_update on public.comments
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists comments_delete on public.comments;
create policy comments_delete on public.comments
  for delete to authenticated using (user_id = auth.uid());

-- likes: public read; like/unlike only as yourself; no update.
drop policy if exists likes_select on public.likes;
create policy likes_select on public.likes
  for select to anon, authenticated using (true);
drop policy if exists likes_insert on public.likes;
create policy likes_insert on public.likes
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists likes_delete on public.likes;
create policy likes_delete on public.likes
  for delete to authenticated using (user_id = auth.uid());

-- follows: public read; follow/unfollow only as yourself; no update.
drop policy if exists follows_select on public.follows;
create policy follows_select on public.follows
  for select to anon, authenticated using (true);
drop policy if exists follows_insert on public.follows;
create policy follows_insert on public.follows
  for insert to authenticated with check (follower_id = auth.uid());
drop policy if exists follows_delete on public.follows;
create policy follows_delete on public.follows
  for delete to authenticated using (follower_id = auth.uid());

-- chats: members only. Creator creates the chat, then adds both members
-- via chat_members. Members may update (last_message). No delete.
drop policy if exists chats_select on public.chats;
create policy chats_select on public.chats
  for select to authenticated
  using (created_by = auth.uid() or public.is_chat_member(id));
drop policy if exists chats_insert on public.chats;
create policy chats_insert on public.chats
  for insert to authenticated with check (created_by = auth.uid());
drop policy if exists chats_update on public.chats;
create policy chats_update on public.chats
  for update to authenticated
  using (public.is_chat_member(id))
  with check (public.is_chat_member(id));

-- chat_members: members see the member list; the chat creator adds members
-- (including the other person); a member may remove only themselves.
drop policy if exists chat_members_select on public.chat_members;
create policy chat_members_select on public.chat_members
  for select to authenticated
  using (user_id = auth.uid() or public.is_chat_member(chat_id));
drop policy if exists chat_members_insert on public.chat_members;
create policy chat_members_insert on public.chat_members
  for insert to authenticated
  with check (public.is_chat_creator(chat_id) or user_id = auth.uid());
drop policy if exists chat_members_delete on public.chat_members;
create policy chat_members_delete on public.chat_members
  for delete to authenticated using (user_id = auth.uid());

-- messages: chat members only; send as yourself; receiver marks seen
-- (protect trigger keeps everything else immutable); no delete.
drop policy if exists messages_select on public.messages;
create policy messages_select on public.messages
  for select to authenticated using (public.is_chat_member(chat_id));
drop policy if exists messages_insert on public.messages;
create policy messages_insert on public.messages
  for insert to authenticated
  with check (sender_id = auth.uid() and public.is_chat_member(chat_id));
drop policy if exists messages_update on public.messages;
create policy messages_update on public.messages
  for update to authenticated
  using (public.is_chat_member(chat_id) and sender_id <> auth.uid())
  with check (public.is_chat_member(chat_id));

-- notifications: recipient reads/marks-read/deletes own; another user
-- creates one for you (like/comment/follow) as themselves.
drop policy if exists notifications_select on public.notifications;
create policy notifications_select on public.notifications
  for select to authenticated using (user_id = auth.uid());
drop policy if exists notifications_insert on public.notifications;
create policy notifications_insert on public.notifications
  for insert to authenticated with check (from_user_id = auth.uid());
drop policy if exists notifications_update on public.notifications;
create policy notifications_update on public.notifications
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists notifications_delete on public.notifications;
create policy notifications_delete on public.notifications
  for delete to authenticated using (user_id = auth.uid());

-- live_rooms: public read; host creates/controls/ends own room.
-- (viewer_count is updated by the host app in the MVP; move to the
-- Cloudflare Worker in Phase 2.)
drop policy if exists live_rooms_select on public.live_rooms;
create policy live_rooms_select on public.live_rooms
  for select to anon, authenticated using (true);
drop policy if exists live_rooms_insert on public.live_rooms;
create policy live_rooms_insert on public.live_rooms
  for insert to authenticated with check (host_id = auth.uid());
drop policy if exists live_rooms_update on public.live_rooms;
create policy live_rooms_update on public.live_rooms
  for update to authenticated
  using (host_id = auth.uid()) with check (host_id = auth.uid());
drop policy if exists live_rooms_delete on public.live_rooms;
create policy live_rooms_delete on public.live_rooms
  for delete to authenticated using (host_id = auth.uid());

-- live_chat_messages: public read; post as yourself; immutable.
drop policy if exists live_chat_select on public.live_chat_messages;
create policy live_chat_select on public.live_chat_messages
  for select to anon, authenticated using (true);
drop policy if exists live_chat_insert on public.live_chat_messages;
create policy live_chat_insert on public.live_chat_messages
  for insert to authenticated with check (user_id = auth.uid());

-- reports: insert-only for signed-in users. No select/update/delete
-- policies on purpose — the owner reviews reports in the dashboard.
drop policy if exists reports_insert on public.reports;
create policy reports_insert on public.reports
  for insert to authenticated with check (reporter_id = auth.uid());

-- blocks: sirf apni block list dekho/banao/hatao. Doosra user ye
-- nahi dekh sakta ke usay kis ne block kiya hai.
drop policy if exists blocks_select on public.blocks;
create policy blocks_select on public.blocks
  for select to authenticated using (blocker_id = auth.uid());
drop policy if exists blocks_insert on public.blocks;
create policy blocks_insert on public.blocks
  for insert to authenticated with check (blocker_id = auth.uid());
drop policy if exists blocks_delete on public.blocks;
create policy blocks_delete on public.blocks
  for delete to authenticated using (blocker_id = auth.uid());

-- Done. Next: copy Project URL + anon public key from
-- Project Settings -> API and run the app with --dart-define (README.md).

-- ----------------------------------------------------------------------------
-- Table privileges (RLS policies above still decide row access)
-- ----------------------------------------------------------------------------
grant usage on schema public to anon, authenticated;
grant select on public.profiles, public.videos, public.comments, public.likes,
  public.follows, public.live_rooms, public.live_chat_messages to anon;
grant select, insert, update, delete on public.profiles, public.videos,
  public.comments, public.likes, public.follows, public.chats,
  public.chat_members, public.messages, public.notifications,
  public.live_rooms, public.live_chat_messages, public.reports,
  public.blocks
  to authenticated;

-- ----------------------------------------------------------------------------
-- Storage: video bucket (Week 2)
-- Cloudflare R2 card mangta hai, is liye videos abhi Supabase Storage par
-- hain. Bucket public hai (feed bina login ke bhi chal sakti hai), lekin
-- upload/update/delete sirf apne {user_id}/ folder mein. Limits: 50MB,
-- sirf mp4/quicktime/webm. App mein bhi yehi limits + roz 5 uploads hain.
-- ----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'loop-videos',
  'loop-videos',
  true,
  52428800, -- 50MB
  array['video/mp4', 'video/quicktime', 'video/webm']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Public read (bucket public hai, phir bhi policy wazeh rakhi hai).
drop policy if exists loop_videos_select on storage.objects;
create policy loop_videos_select on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'loop-videos');

-- Upload sirf apne folder mein: loop-videos/{auth.uid()}/...
drop policy if exists loop_videos_insert on storage.objects;
create policy loop_videos_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'loop-videos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists loop_videos_update on storage.objects;
create policy loop_videos_update on storage.objects
  for update to authenticated
  using (
    bucket_id = 'loop-videos'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'loop-videos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists loop_videos_delete on storage.objects;
create policy loop_videos_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'loop-videos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- ----------------------------------------------------------------------------
-- Realtime (Week 4 DM): messages + notifications live updates.
-- Idempotent hai — dobara chalane par error nahi aata.
-- Replica identity full taake seen/is_read update ka poora row mile
-- (warna realtime update mein sirf primary key aati hai).
-- ----------------------------------------------------------------------------
alter table public.messages replica identity full;
alter table public.notifications replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public' and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;

-- ----------------------------------------------------------------------------
-- Realtime + viewer count (Week 5 LIVE)
-- Idempotent hai — dobara chalane par error nahi aata.
-- ----------------------------------------------------------------------------
alter table public.live_chat_messages replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public' and tablename = 'live_chat_messages'
  ) then
    alter publication supabase_realtime add table public.live_chat_messages;
  end if;
end $$;

-- Viewer count: live_rooms update RLS sirf host ko deti hai, is liye
-- viewers ke liye ye chhota sa security-definer RPC hai. Sirf count
-- badalta hai, wo bhi sirf live room ka, aur 0 se neeche nahi jata.
create or replace function public.adjust_viewer_count(
  p_room uuid,
  p_delta integer
)
returns void
language sql
security definer
set search_path = public
as $$
  update public.live_rooms
  set viewer_count = greatest(viewer_count + p_delta, 0)
  where id = p_room and status = 'live';
$$;

revoke all on function public.adjust_viewer_count(uuid, integer) from public;
grant execute on function public.adjust_viewer_count(uuid, integer)
  to authenticated;


-- ----------------------------------------------------------------------------
-- Share count (Hafta 6): videos update RLS sirf owner ko deti hai aur
-- counter-protect trigger direct edit revert karta hai, is liye share
-- count is chhotay security-definer RPC se badhta hai. Flag sirf isi
-- transaction ke liye set hota hai (set_config local = true).
-- ----------------------------------------------------------------------------
create or replace function public.increment_share_count(p_video uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform set_config('loop.allow_share_count', '1', true);
  update public.videos
  set shares_count = shares_count + 1
  where id = p_video and status = 'active';
end;
$$;

revoke all on function public.increment_share_count(uuid) from public;
grant execute on function public.increment_share_count(uuid)
  to authenticated;


-- ----------------------------------------------------------------------------
-- Delete own account (launch blocker): security-definer RPC sirf
-- auth.uid() wala user delete karta hai. profiles.id auth.users se
-- cascade hai, aur videos/comments/likes/follows/chats/messages/
-- notifications/live_rooms/reports/blocks sab profiles se cascade hain,
-- is liye ek delete se saara data saaf ho jata hai. Storage files app
-- pehle khud delete karti hai (SQL se storage.objects delete karna asal
-- file nahi urata).
-- ----------------------------------------------------------------------------
create or replace function public.delete_own_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not authenticated';
  end if;
  delete from auth.users where id = v_uid;
end;
$$;

revoke all on function public.delete_own_account() from public, anon;
grant execute on function public.delete_own_account() to authenticated;


-- ----------------------------------------------------------------------------
-- Device tokens (growth: remote push ki tayyari)
-- OneSignal/FCM token yahan save hoga jab SDK lagega (PUSH_SETUP.md).
-- RLS: har user sirf apne tokens dekh/badhal sakta hai. Edge Function
-- service_role se parh kar push bhejegi (wo key app mein kabhi nahi).
-- ----------------------------------------------------------------------------
create table if not exists public.device_tokens (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles (id) on delete cascade,
  token      text not null,
  platform   text not null default 'android'
             check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now(),
  unique (user_id, token)
);
create index if not exists device_tokens_user_idx
  on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;

drop policy if exists device_tokens_select_own on public.device_tokens;
create policy device_tokens_select_own on public.device_tokens
  for select to authenticated using (user_id = auth.uid());
drop policy if exists device_tokens_insert_own on public.device_tokens;
create policy device_tokens_insert_own on public.device_tokens
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists device_tokens_update_own on public.device_tokens;
create policy device_tokens_update_own on public.device_tokens
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists device_tokens_delete_own on public.device_tokens;
create policy device_tokens_delete_own on public.device_tokens
  for delete to authenticated using (user_id = auth.uid());

grant select, insert, update, delete on public.device_tokens to authenticated;
