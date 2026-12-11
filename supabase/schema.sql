-- ============================================================================
-- Brainiacs (Brainiacs-next) — full Supabase schema for a FRESH project
-- Paste this whole file into Supabase Dashboard → SQL Editor → Run.
-- Idempotent: safe to run more than once.
--
-- Reconstructed from repo Aiman03-del/Brainiacs-next (src/types/database.types.ts
-- + every .from()/.rpc()/storage/realtime call in app/ and src/).
-- The repo has no migrations, so RLS policies / function bodies below are a
-- faithful reconstruction of what the code assumes, not a copy of the old DB.
--
-- After running this, manual dashboard steps are still required:
--   1. Authentication → Providers → Email: ON (confirm email: your choice;
--      code handles both — signup passes emailRedirectTo /auth/callback).
--   2. Authentication → Providers → Google: ON, with Google Cloud OAuth
--      Client ID + Secret. In Google Cloud, Authorized redirect URI must be
--      https://<PROJECT-REF>.supabase.co/auth/v1/callback
--   3. Authentication → URL Configuration:
--        Site URL:      https://brainiacs-next.vercel.app
--        Redirect URLs: https://brainiacs-next.vercel.app/auth/callback
--                       https://brainiacs-next.vercel.app/auth/callback?next=/reset-password
--                       https://brainiacs-next.vercel.app/auth/callback?next=/dashboard/settings
--                       http://localhost:3000/auth/callback   (local dev)
--   4. Vercel env vars (Production):
--        NEXT_PUBLIC_SUPABASE_URL              = https://<PROJECT-REF>.supabase.co
--        NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY  = publishable/anon key
--        SUPABASE_SERVICE_ROLE_KEY             = service role key (server only)
--        GROQ_API_KEY, GROQ_MODEL (optional)   = for AI chat/summary
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- Tables
-- ----------------------------------------------------------------------------

create table if not exists public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  email        text,
  photo_url    text,
  created_at   timestamptz not null default now()
);

create table if not exists public.boards (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  description text,
  visibility  text not null default 'Public' check (visibility in ('Public', 'Private')),
  theme       text not null default '#3b82f6',
  created_by  uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now()
);

create table if not exists public.board_members (
  board_id  uuid not null references public.boards (id) on delete cascade,
  user_id   uuid not null references public.profiles (id) on delete cascade,
  role      text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  primary key (board_id, user_id)
);

create table if not exists public.columns (
  id         uuid primary key default gen_random_uuid(),
  board_id   uuid not null references public.boards (id) on delete cascade,
  title      text not null,
  position   integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.tasks (
  id          uuid primary key default gen_random_uuid(),
  board_id    uuid not null references public.boards (id) on delete cascade,
  column_id   uuid not null references public.columns (id) on delete cascade,
  title       text not null,
  description text,
  start_at    timestamptz,
  due_at      timestamptz,
  reminder    text,
  position    integer not null default 0,
  created_at  timestamptz not null default now()
);

create table if not exists public.completed_tasks (
  task_id      uuid not null references public.tasks (id) on delete cascade,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  completed_at timestamptz not null default now(),
  primary key (task_id, user_id)
);

create table if not exists public.activities (
  id         uuid primary key default gen_random_uuid(),
  board_id   uuid not null references public.boards (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  entity     text not null,
  action     text not null,
  message    text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.join_requests (
  id          uuid primary key default gen_random_uuid(),
  board_id    uuid not null references public.boards (id) on delete cascade,
  sender_id   uuid not null references public.profiles (id) on delete cascade,
  receiver_id uuid not null references public.profiles (id) on delete cascade,
  status      text not null default 'pending' check (status in ('pending', 'accepted', 'rejected')),
  created_at  timestamptz not null default now()
);

create table if not exists public.messages (
  id          uuid primary key default gen_random_uuid(),
  board_id    uuid not null references public.boards (id) on delete cascade,
  sender_id   uuid not null references public.profiles (id) on delete cascade,
  text        text,
  attachments jsonb not null default '[]'::jsonb,
  reactions   jsonb not null default '{}'::jsonb,
  is_pinned   boolean not null default false,
  created_at  timestamptz not null default now(),
  edited_at   timestamptz,
  deleted_at  timestamptz
);

create table if not exists public.polls (
  id         uuid primary key default gen_random_uuid(),
  board_id   uuid not null references public.boards (id) on delete cascade,
  created_by uuid not null references public.profiles (id) on delete cascade,
  question   text not null,
  options    jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.poll_votes (
  poll_id      uuid not null references public.polls (id) on delete cascade,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  option_index integer not null,
  created_at   timestamptz not null default now(),
  primary key (poll_id, user_id)
);

create table if not exists public.user_settings (
  user_id               uuid primary key references public.profiles (id) on delete cascade,
  notify_invites        boolean not null default true,
  notify_task_reminders boolean not null default true,
  allow_invites         text not null default 'everyone' check (allow_invites in ('everyone', 'nobody')),
  updated_at            timestamptz not null default now()
);

-- Indexes for the app's common filters
create index if not exists idx_board_members_user   on public.board_members (user_id);
create index if not exists idx_columns_board        on public.columns (board_id, position);
create index if not exists idx_tasks_board          on public.tasks (board_id, column_id, position);
create index if not exists idx_activities_board     on public.activities (board_id, created_at desc);
create index if not exists idx_messages_board       on public.messages (board_id, created_at);
create index if not exists idx_polls_board          on public.polls (board_id, created_at desc);
create index if not exists idx_join_requests_recv   on public.join_requests (receiver_id, status);
create index if not exists idx_completed_tasks_user on public.completed_tasks (user_id);

-- ----------------------------------------------------------------------------
-- Leaderboard view (points = 10 per completed task; original formula unknown)
-- ----------------------------------------------------------------------------
create or replace view public.leaderboard as
select
  p.id as user_id,
  p.display_name,
  p.photo_url,
  (count(ct.task_id) * 10)::bigint as points
from public.profiles p
left join public.completed_tasks ct on ct.user_id = p.id
group by p.id, p.display_name, p.photo_url;

-- ----------------------------------------------------------------------------
-- Helper functions (security definer → no RLS recursion)
-- ----------------------------------------------------------------------------
create or replace function public.is_board_member(p_board_id uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.board_members
    where board_id = p_board_id and user_id = auth.uid()
  );
$$;

create or replace function public.is_board_owner(p_board_id uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.board_members
    where board_id = p_board_id and user_id = auth.uid() and role = 'owner'
  ) or exists (
    select 1 from public.boards
    where id = p_board_id and created_by = auth.uid()
  );
$$;

-- ----------------------------------------------------------------------------
-- Triggers the code silently depends on
-- (code never inserts into profiles, and board creation never inserts the
--  owner into board_members — both must happen in the database)
-- ----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles (id, display_name, email, photo_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name',
             new.raw_user_meta_data ->> 'full_name',
             new.raw_user_meta_data ->> 'name'),
    new.email,
    coalesce(new.raw_user_meta_data ->> 'avatar_url',
             new.raw_user_meta_data ->> 'picture')
  )
  on conflict (id) do nothing;
  insert into public.user_settings (user_id)
  values (new.id)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.handle_new_board()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  insert into public.board_members (board_id, user_id, role)
  values (new.id, new.created_by, 'owner')
  on conflict (board_id, user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_board_created on public.boards;
create trigger on_board_created
  after insert on public.boards
  for each row execute function public.handle_new_board();

-- ----------------------------------------------------------------------------
-- RPC functions used by the code
-- ----------------------------------------------------------------------------

-- KanbanBoard: items = [{id, position}]
create or replace function public.reorder_columns(items jsonb)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  update public.columns c
  set position = (item ->> 'position')::integer
  from jsonb_array_elements(items) as item
  where c.id = (item ->> 'id')::uuid
    and public.is_board_member(c.board_id);
end;
$$;

-- KanbanBoard: items = [{id, column_id, position}] (also moves across columns)
create or replace function public.reorder_tasks(items jsonb)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  update public.tasks t
  set position  = (item ->> 'position')::integer,
      column_id = coalesce((item ->> 'column_id')::uuid, t.column_id)
  from jsonb_array_elements(items) as item
  where t.id = (item ->> 'id')::uuid
    and public.is_board_member(t.board_id);
end;
$$;

-- ChatWindow: reactions jsonb = { "👍": ["user-uuid", ...] }; returns new reactions
create or replace function public.toggle_reaction(p_message_id uuid, p_emoji text)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_board_id uuid;
  v_reactions jsonb;
  v_users jsonb;
begin
  select board_id, reactions into v_board_id, v_reactions
  from public.messages where id = p_message_id;
  if v_board_id is null or not public.is_board_member(v_board_id) then
    raise exception 'not allowed';
  end if;

  v_users := coalesce(v_reactions -> p_emoji, '[]'::jsonb);
  if v_users @> to_jsonb(auth.uid()::text) then
    select coalesce(jsonb_agg(u), '[]'::jsonb) into v_users
    from jsonb_array_elements_text(v_users) as u
    where u <> auth.uid()::text;
  else
    v_users := v_users || to_jsonb(auth.uid()::text);
  end if;

  if jsonb_array_length(v_users) = 0 then
    v_reactions := v_reactions - p_emoji;
  else
    v_reactions := jsonb_set(v_reactions, array[p_emoji], v_users, true);
  end if;

  update public.messages set reactions = v_reactions where id = p_message_id;
  return v_reactions;
end;
$$;

-- ChatWindow: pin/unpin (any board member)
create or replace function public.set_message_pinned(p_message_id uuid, p_pinned boolean)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  update public.messages
  set is_pinned = p_pinned
  where id = p_message_id and public.is_board_member(board_id);
  if not found then
    raise exception 'not allowed';
  end if;
end;
$$;

-- InvitesBell: receiver accepts/rejects; accept adds receiver as member
create or replace function public.respond_to_join_request(request_id uuid, new_status text)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  v_req public.join_requests%rowtype;
begin
  if new_status not in ('accepted', 'rejected') then
    raise exception 'invalid status';
  end if;
  select * into v_req from public.join_requests where id = request_id;
  if v_req.id is null or v_req.receiver_id <> auth.uid() then
    raise exception 'not allowed';
  end if;

  update public.join_requests set status = new_status where id = request_id;

  if new_status = 'accepted' then
    insert into public.board_members (board_id, user_id, role)
    values (v_req.board_id, v_req.receiver_id, 'member')
    on conflict (board_id, user_id) do nothing;
  end if;
end;
$$;

-- Account delete route (service-role client): deletes the user's rows and
-- returns their chat-attachment storage paths so the API can remove files.
-- Boards the user owns are deleted whole (cascade); shared boards only lose
-- the user's own content/membership. Auth user itself is deleted by the API.
create or replace function public.delete_user_data(p_user_id uuid)
returns text[]
language plpgsql security definer set search_path = public
as $$
declare
  v_paths text[];
begin
  select coalesce(array_agg(att ->> 'path'), '{}')
  into v_paths
  from public.messages m,
       jsonb_array_elements(coalesce(m.attachments, '[]'::jsonb)) as att
  where m.sender_id = p_user_id and att ->> 'path' is not null;

  delete from public.boards where created_by = p_user_id;
  delete from public.messages where sender_id = p_user_id;
  delete from public.polls where created_by = p_user_id;
  delete from public.activities where user_id = p_user_id;
  delete from public.completed_tasks where user_id = p_user_id;
  delete from public.poll_votes where user_id = p_user_id;
  delete from public.join_requests where sender_id = p_user_id or receiver_id = p_user_id;
  delete from public.board_members where user_id = p_user_id;
  delete from public.user_settings where user_id = p_user_id;
  delete from public.profiles where id = p_user_id;

  return v_paths;
end;
$$;

-- delete_user_data must only ever run with the service role key
revoke all on function public.delete_user_data(uuid) from public, anon, authenticated;
grant execute on function public.delete_user_data(uuid) to service_role;

-- ----------------------------------------------------------------------------
-- Row Level Security
-- ----------------------------------------------------------------------------
alter table public.profiles        enable row level security;
alter table public.boards          enable row level security;
alter table public.board_members   enable row level security;
alter table public.columns         enable row level security;
alter table public.tasks           enable row level security;
alter table public.completed_tasks enable row level security;
alter table public.activities      enable row level security;
alter table public.join_requests   enable row level security;
alter table public.messages        enable row level security;
alter table public.polls           enable row level security;
alter table public.poll_votes      enable row level security;
alter table public.user_settings   enable row level security;

-- profiles: any signed-in user can view (member search, avatars, leaderboard);
-- only self can insert/update. No direct delete (account-delete API only).
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select to authenticated using (true);
drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles
  for insert to authenticated with check (id = auth.uid());
drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- boards: members + creator + anyone signed-in for Public boards;
-- create as self; edit/delete owner only (code expects exactly this).
drop policy if exists boards_select on public.boards;
create policy boards_select on public.boards
  for select to authenticated
  using (visibility = 'Public' or created_by = auth.uid() or public.is_board_member(id));
drop policy if exists boards_insert on public.boards;
create policy boards_insert on public.boards
  for insert to authenticated with check (created_by = auth.uid());
drop policy if exists boards_update on public.boards;
create policy boards_update on public.boards
  for update to authenticated
  using (public.is_board_owner(id)) with check (public.is_board_owner(id));
drop policy if exists boards_delete on public.boards;
create policy boards_delete on public.boards
  for delete to authenticated using (public.is_board_owner(id));

-- board_members: visible to fellow members (and self);
-- direct insert owner-only (owner row + invites come from trigger/RPC);
-- remove: owner removes members, or a member leaves. Owner row can't be removed.
drop policy if exists board_members_select on public.board_members;
create policy board_members_select on public.board_members
  for select to authenticated
  using (user_id = auth.uid() or public.is_board_member(board_id));
drop policy if exists board_members_insert on public.board_members;
create policy board_members_insert on public.board_members
  for insert to authenticated with check (public.is_board_owner(board_id));
drop policy if exists board_members_delete on public.board_members;
create policy board_members_delete on public.board_members
  for delete to authenticated
  using (role <> 'owner' and (user_id = auth.uid() or public.is_board_owner(board_id)));

-- columns & tasks: full CRUD for board members
drop policy if exists columns_all on public.columns;
create policy columns_all on public.columns
  for all to authenticated
  using (public.is_board_member(board_id))
  with check (public.is_board_member(board_id));

drop policy if exists tasks_all on public.tasks;
create policy tasks_all on public.tasks
  for all to authenticated
  using (public.is_board_member(board_id))
  with check (public.is_board_member(board_id));

-- completed_tasks: own rows only (leaderboard view aggregates for everyone)
drop policy if exists completed_tasks_all on public.completed_tasks;
create policy completed_tasks_all on public.completed_tasks
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- activities: members read; insert only as self into own boards
drop policy if exists activities_select on public.activities;
create policy activities_select on public.activities
  for select to authenticated using (public.is_board_member(board_id));
drop policy if exists activities_insert on public.activities;
create policy activities_insert on public.activities
  for insert to authenticated
  with check (user_id = auth.uid() and public.is_board_member(board_id));

-- join_requests (board invites): sender/receiver see them; sender creates
-- (blocked if receiver set allow_invites = 'nobody'); receiver responds
-- (normally via respond_to_join_request RPC); either side can delete.
drop policy if exists join_requests_select on public.join_requests;
create policy join_requests_select on public.join_requests
  for select to authenticated
  using (sender_id = auth.uid() or receiver_id = auth.uid());
drop policy if exists join_requests_insert on public.join_requests;
create policy join_requests_insert on public.join_requests
  for insert to authenticated
  with check (
    sender_id = auth.uid()
    and public.is_board_member(board_id)
    and not exists (
      select 1 from public.user_settings s
      where s.user_id = receiver_id and s.allow_invites = 'nobody'
    )
  );
drop policy if exists join_requests_update on public.join_requests;
create policy join_requests_update on public.join_requests
  for update to authenticated
  using (receiver_id = auth.uid()) with check (receiver_id = auth.uid());
drop policy if exists join_requests_delete on public.join_requests;
create policy join_requests_delete on public.join_requests
  for delete to authenticated
  using (sender_id = auth.uid() or receiver_id = auth.uid());

-- messages: members read; send as self; edit/soft-delete own only
-- (reactions + pin go through RPCs, so no member-wide update policy)
drop policy if exists messages_select on public.messages;
create policy messages_select on public.messages
  for select to authenticated using (public.is_board_member(board_id));
drop policy if exists messages_insert on public.messages;
create policy messages_insert on public.messages
  for insert to authenticated
  with check (sender_id = auth.uid() and public.is_board_member(board_id));
drop policy if exists messages_update on public.messages;
create policy messages_update on public.messages
  for update to authenticated
  using (sender_id = auth.uid()) with check (sender_id = auth.uid());
drop policy if exists messages_delete on public.messages;
create policy messages_delete on public.messages
  for delete to authenticated using (sender_id = auth.uid());

-- polls: members read/create; creator deletes
drop policy if exists polls_select on public.polls;
create policy polls_select on public.polls
  for select to authenticated using (public.is_board_member(board_id));
drop policy if exists polls_insert on public.polls;
create policy polls_insert on public.polls
  for insert to authenticated
  with check (created_by = auth.uid() and public.is_board_member(board_id));
drop policy if exists polls_delete on public.polls;
create policy polls_delete on public.polls
  for delete to authenticated using (created_by = auth.uid());

-- poll_votes: board members see votes; vote/change only as self (upsert)
drop policy if exists poll_votes_select on public.poll_votes;
create policy poll_votes_select on public.poll_votes
  for select to authenticated
  using (exists (
    select 1 from public.polls p
    where p.id = poll_id and public.is_board_member(p.board_id)
  ));
drop policy if exists poll_votes_insert on public.poll_votes;
create policy poll_votes_insert on public.poll_votes
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.polls p
      where p.id = poll_id and public.is_board_member(p.board_id)
    )
  );
drop policy if exists poll_votes_update on public.poll_votes;
create policy poll_votes_update on public.poll_votes
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists poll_votes_delete on public.poll_votes;
create policy poll_votes_delete on public.poll_votes
  for delete to authenticated using (user_id = auth.uid());

-- user_settings: own row only
drop policy if exists user_settings_all on public.user_settings;
create policy user_settings_all on public.user_settings
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- leaderboard: signed-in users only
revoke all on public.leaderboard from anon;
grant select on public.leaderboard to authenticated;

-- ----------------------------------------------------------------------------
-- Realtime (postgres_changes subscriptions in ChatWindow, KanbanBoard,
-- ActivityFeed, InvitesBell). REPLICA IDENTITY FULL so DELETE events carry
-- old row data the client filters on.
-- ----------------------------------------------------------------------------
alter table public.messages      replica identity full;
alter table public.polls         replica identity full;
alter table public.poll_votes    replica identity full;
alter table public.columns       replica identity full;
alter table public.tasks         replica identity full;
alter table public.activities    replica identity full;
alter table public.join_requests replica identity full;

do $$
declare t text;
begin
  foreach t in array array['messages','polls','poll_votes','columns','tasks','activities','join_requests']
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- Storage buckets
--   avatars          PUBLIC  (ProfileForm uses getPublicUrl; path: <userId>/avatar-<ts>.<ext>)
--   chat-attachments PRIVATE (MessageItem uses createSignedUrl; path: <boardId>/<uuid>-<name>)
-- ----------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true),
       ('chat-attachments', 'chat-attachments', false)
on conflict (id) do update set public = excluded.public;

-- avatars: public read; write only inside own <userId>/ folder
drop policy if exists avatars_public_read on storage.objects;
create policy avatars_public_read on storage.objects
  for select to public using (bucket_id = 'avatars');
drop policy if exists avatars_insert_own on storage.objects;
create policy avatars_insert_own on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists avatars_update_own on storage.objects;
create policy avatars_update_own on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists avatars_delete_own on storage.objects;
create policy avatars_delete_own on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

-- chat-attachments: only members of the board named by the first path segment
drop policy if exists chat_attachments_select on storage.objects;
create policy chat_attachments_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'chat-attachments'
    and public.is_board_member(((storage.foldername(name))[1])::uuid)
  );
drop policy if exists chat_attachments_insert on storage.objects;
create policy chat_attachments_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'chat-attachments'
    and public.is_board_member(((storage.foldername(name))[1])::uuid)
  );
drop policy if exists chat_attachments_delete on storage.objects;
create policy chat_attachments_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'chat-attachments'
    and public.is_board_member(((storage.foldername(name))[1])::uuid)
  );

-- Done. Next: Auth provider + URL settings and Vercel env vars (see header).
