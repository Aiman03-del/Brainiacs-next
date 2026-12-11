-- ============================================================================
-- Brainiacs — FIX schema for the LIVE project yuxkprupwepcflgstjbl
-- Symptom: signup/login work, dashboard shell loads, but every data query
-- fails ("Dashboard couldn't load", "Unable to load saved profile details").
--
-- Why: the live DB was built in sections. profiles/boards/board_members/
-- tasks/activities may come from an earlier improvised run (different
-- columns, missing foreign keys, extra NOT NULL columns, wrong check
-- values), and schema.sql never GRANTed table privileges to the
-- `authenticated` API role. PostgREST embeds (boards(...) inside
-- board_members, profiles(...) inside messages, columns(title) inside
-- tasks, sender:profiles!sender_id) also fail hard if the foreign keys
-- do not exist, even when the columns do.
--
-- This file is idempotent and non-destructive: it creates missing
-- tables/columns, adds missing FKs/PKs/defaults, relaxes stray NOT NULLs,
-- backfills profiles/settings/owner rows, grants privileges, replaces
-- RLS policies, and (re)creates the view/functions/triggers/RPCs,
-- realtime publication and storage buckets the code needs.
-- It drops NO tables and NO user rows. Safe to run more than once.
-- Paste into Supabase Dashboard -> SQL Editor -> Run.
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. Create any missing tables (no-op where they already exist)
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

-- ----------------------------------------------------------------------------
-- 2. Add every column the code selects/inserts, if an improvised table
--    is missing it (add column if not exists; existing data untouched)
-- ----------------------------------------------------------------------------
alter table public.profiles add column if not exists display_name text;
alter table public.profiles add column if not exists email        text;
alter table public.profiles add column if not exists photo_url    text;
alter table public.profiles add column if not exists created_at   timestamptz not null default now();

alter table public.boards add column if not exists name        text;
alter table public.boards add column if not exists description text;
alter table public.boards add column if not exists visibility  text not null default 'Public';
alter table public.boards add column if not exists theme       text not null default '#3b82f6';
alter table public.boards add column if not exists created_by  uuid;
alter table public.boards add column if not exists created_at  timestamptz not null default now();

alter table public.board_members add column if not exists role      text not null default 'member';
alter table public.board_members add column if not exists joined_at timestamptz not null default now();

alter table public.columns add column if not exists board_id   uuid;
alter table public.columns add column if not exists title      text;
alter table public.columns add column if not exists position   integer not null default 0;
alter table public.columns add column if not exists created_at timestamptz not null default now();

alter table public.tasks add column if not exists board_id    uuid;
alter table public.tasks add column if not exists column_id   uuid;
alter table public.tasks add column if not exists title       text;
alter table public.tasks add column if not exists description text;
alter table public.tasks add column if not exists start_at    timestamptz;
alter table public.tasks add column if not exists due_at      timestamptz;
alter table public.tasks add column if not exists reminder    text;
alter table public.tasks add column if not exists position    integer not null default 0;
alter table public.tasks add column if not exists created_at  timestamptz not null default now();

alter table public.completed_tasks add column if not exists completed_at timestamptz not null default now();

alter table public.activities add column if not exists board_id   uuid;
alter table public.activities add column if not exists user_id    uuid;
alter table public.activities add column if not exists entity     text;
alter table public.activities add column if not exists action     text;
alter table public.activities add column if not exists message    text;
alter table public.activities add column if not exists created_at timestamptz not null default now();

alter table public.join_requests add column if not exists board_id    uuid;
alter table public.join_requests add column if not exists sender_id   uuid;
alter table public.join_requests add column if not exists receiver_id uuid;
alter table public.join_requests add column if not exists status      text not null default 'pending';
alter table public.join_requests add column if not exists created_at  timestamptz not null default now();

alter table public.messages add column if not exists board_id    uuid;
alter table public.messages add column if not exists sender_id   uuid;
alter table public.messages add column if not exists text        text;
alter table public.messages add column if not exists attachments jsonb not null default '[]'::jsonb;
alter table public.messages add column if not exists reactions   jsonb not null default '{}'::jsonb;
alter table public.messages add column if not exists is_pinned   boolean not null default false;
alter table public.messages add column if not exists created_at  timestamptz not null default now();
alter table public.messages add column if not exists edited_at   timestamptz;
alter table public.messages add column if not exists deleted_at  timestamptz;

alter table public.polls add column if not exists board_id   uuid;
alter table public.polls add column if not exists created_by uuid;
alter table public.polls add column if not exists question   text;
alter table public.polls add column if not exists options    jsonb not null default '[]'::jsonb;
alter table public.polls add column if not exists created_at timestamptz not null default now();

alter table public.poll_votes add column if not exists option_index integer;
alter table public.poll_votes add column if not exists created_at   timestamptz not null default now();

alter table public.user_settings add column if not exists notify_invites        boolean not null default true;
alter table public.user_settings add column if not exists notify_task_reminders boolean not null default true;
alter table public.user_settings add column if not exists allow_invites         text not null default 'everyone';
alter table public.user_settings add column if not exists updated_at            timestamptz not null default now();

-- ----------------------------------------------------------------------------
-- 3. Defaults the code relies on (inserts omit id/created_at/etc.)
-- ----------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in
    select * from (values
      ('boards','id','gen_random_uuid()'), ('columns','id','gen_random_uuid()'),
      ('tasks','id','gen_random_uuid()'), ('activities','id','gen_random_uuid()'),
      ('join_requests','id','gen_random_uuid()'), ('messages','id','gen_random_uuid()'),
      ('polls','id','gen_random_uuid()'),
      ('profiles','created_at','now()'), ('boards','created_at','now()'),
      ('columns','created_at','now()'), ('tasks','created_at','now()'),
      ('activities','created_at','now()'), ('join_requests','created_at','now()'),
      ('messages','created_at','now()'), ('polls','created_at','now()'),
      ('poll_votes','created_at','now()'),
      ('board_members','joined_at','now()'), ('completed_tasks','completed_at','now()'),
      ('user_settings','updated_at','now()'),
      ('boards','visibility','''Public'''), ('boards','theme','''#3b82f6'''),
      ('board_members','role','''member'''),
      ('columns','position','0'), ('tasks','position','0'),
      ('join_requests','status','''pending'''),
      ('messages','attachments','''[]''::jsonb'), ('messages','reactions','''{}''::jsonb'),
      ('messages','is_pinned','false'),
      ('polls','options','''[]''::jsonb'),
      ('user_settings','notify_invites','true'),
      ('user_settings','notify_task_reminders','true'),
      ('user_settings','allow_invites','''everyone''')
    ) as t(tbl, col, dflt)
  loop
    begin
      execute format('alter table public.%I alter column %I set default %s', r.tbl, r.col, r.dflt);
    exception when others then
      raise notice 'default skipped for %.%: %', r.tbl, r.col, sqlerrm;
    end;
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- 4. Relax stray NOT NULLs: any column the code does not know about, and
--    known-optional columns, must not block inserts. (No data is changed.)
-- ----------------------------------------------------------------------------
do $$
declare r record;
  expected text[] := array[
    'profiles.id','profiles.display_name','profiles.email','profiles.photo_url','profiles.created_at',
    'boards.id','boards.name','boards.description','boards.visibility','boards.theme','boards.created_by','boards.created_at',
    'board_members.board_id','board_members.user_id','board_members.role','board_members.joined_at',
    'columns.id','columns.board_id','columns.title','columns.position','columns.created_at',
    'tasks.id','tasks.board_id','tasks.column_id','tasks.title','tasks.description','tasks.start_at','tasks.due_at','tasks.reminder','tasks.position','tasks.created_at',
    'completed_tasks.task_id','completed_tasks.user_id','completed_tasks.completed_at',
    'activities.id','activities.board_id','activities.user_id','activities.entity','activities.action','activities.message','activities.created_at',
    'join_requests.id','join_requests.board_id','join_requests.sender_id','join_requests.receiver_id','join_requests.status','join_requests.created_at',
    'messages.id','messages.board_id','messages.sender_id','messages.text','messages.attachments','messages.reactions','messages.is_pinned','messages.created_at','messages.edited_at','messages.deleted_at',
    'polls.id','polls.board_id','polls.created_by','polls.question','polls.options','polls.created_at',
    'poll_votes.poll_id','poll_votes.user_id','poll_votes.option_index','poll_votes.created_at',
    'user_settings.user_id','user_settings.notify_invites','user_settings.notify_task_reminders','user_settings.allow_invites','user_settings.updated_at'
  ];
begin
  for r in
    select table_name, column_name from information_schema.columns
    where table_schema = 'public' and is_nullable = 'NO' and column_default is null
      and table_name in ('profiles','boards','board_members','columns','tasks','completed_tasks',
                         'activities','join_requests','messages','polls','poll_votes','user_settings')
      and not (table_name || '.' || column_name = any(expected))
      -- never touch primary-key columns: DROP NOT NULL on a PK column
      -- raises 42P16 and would abort the whole script
      and not exists (
        select 1
        from pg_constraint con
        join pg_class rel on rel.oid = con.conrelid
        join pg_namespace n on n.oid = rel.relnamespace
        join pg_attribute att on att.attrelid = rel.oid and att.attnum = any(con.conkey)
        where n.nspname = 'public' and con.contype = 'p'
          and rel.relname = information_schema.columns.table_name
          and att.attname = information_schema.columns.column_name
      )
  loop
    begin
      execute format('alter table public.%I alter column %I drop not null', r.table_name, r.column_name);
      raise notice 'dropped stray NOT NULL on %.%', r.table_name, r.column_name;
    exception when others then
      raise notice 'drop NOT NULL skipped for %.%: %', r.table_name, r.column_name, sqlerrm;
    end;
  end loop;
end $$;

-- Known-optional columns stay nullable even if improvised as NOT NULL
do $$
declare r record;
begin
  for r in select * from (values
    ('profiles','display_name'),('profiles','email'),('profiles','photo_url'),
    ('boards','description'),
    ('tasks','description'),('tasks','start_at'),('tasks','due_at'),('tasks','reminder'),
    ('messages','text'),('messages','edited_at'),('messages','deleted_at')
  ) as t(tbl,col)
  loop
    begin
      execute format('alter table public.%I alter column %I drop not null', r.tbl, r.col);
    exception when others then
      raise notice 'drop NOT NULL skipped for %.%: %', r.tbl, r.col, sqlerrm;
    end;
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- 5. Check constraints: drop improvised ones on the enum-like columns
--    (e.g. visibility in ('public','private') would reject the code's
--    'Public'), then add the values the code actually sends.
-- ----------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in
    select con.conname, rel.relname as tbl
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace n on n.oid = rel.relnamespace
    where n.nspname = 'public' and con.contype = 'c'
      and rel.relname in ('boards','board_members','join_requests','user_settings')
  loop
    begin
      execute format('alter table public.%I drop constraint %I', r.tbl, r.conname);
    exception when others then
      raise notice 'drop check constraint skipped for %.%: %', r.tbl, r.conname, sqlerrm;
    end;
  end loop;
end $$;

-- Normalize any lowercase enum values already stored, then re-add checks
do $$
begin
  begin update public.boards set visibility = 'Public'  where lower(visibility::text) = 'public';
  exception when others then raise notice 'visibility normalize skipped: %', sqlerrm; end;
  begin update public.boards set visibility = 'Private' where lower(visibility::text) = 'private';
  exception when others then null; end;
  begin update public.boards set visibility = 'Public'
        where visibility is null or visibility::text not in ('Public','Private');
  exception when others then null; end;
  begin update public.board_members set role = 'member'
        where role is null or role::text not in ('owner','member');
  exception when others then null; end;
  begin update public.join_requests set status = 'pending'
        where status is null or status::text not in ('pending','accepted','rejected');
  exception when others then null; end;
  begin update public.user_settings set allow_invites = 'everyone'
        where allow_invites is null or allow_invites::text not in ('everyone','nobody');
  exception when others then null; end;
end $$;

do $$
begin
  begin alter table public.boards add constraint boards_visibility_check
    check (visibility in ('Public','Private'));
  exception when others then raise notice 'add check constraint skipped: %', sqlerrm; end;
  begin alter table public.board_members add constraint board_members_role_check
    check (role in ('owner','member'));
  exception when others then raise notice 'add check constraint skipped: %', sqlerrm; end;
  begin alter table public.join_requests add constraint join_requests_status_check
    check (status in ('pending','accepted','rejected'));
  exception when others then raise notice 'add check constraint skipped: %', sqlerrm; end;
  begin alter table public.user_settings add constraint user_settings_allow_invites_check
    check (allow_invites in ('everyone','nobody'));
  exception when others then raise notice 'add check constraint skipped: %', sqlerrm; end;
end $$;

-- ----------------------------------------------------------------------------
-- 6. Primary keys / unique indexes the code's upserts & 23505 handling need
--    (board_members + completed_tasks + poll_votes on-conflict targets,
--     user_settings upsert on user_id, duplicate pending invite = 23505)
-- ----------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in select * from (values
    ('profiles','id'), ('boards','id'), ('columns','id'), ('tasks','id'),
    ('activities','id'), ('join_requests','id'), ('messages','id'), ('polls','id'),
    ('user_settings','user_id')
  ) as t(tbl,col)
  loop
    if not exists (select 1 from pg_constraint con
                   join pg_class rel on rel.oid = con.conrelid
                   join pg_namespace n on n.oid = rel.relnamespace
                   where n.nspname='public' and rel.relname=r.tbl and con.contype='p') then
      begin
        execute format('alter table public.%I add primary key (%I)', r.tbl, r.col);
      exception when others then
        raise notice 'PK skipped for %: %', r.tbl, sqlerrm;
      end;
    end if;
  end loop;

  for r in select * from (values
    ('board_members','board_id, user_id'),
    ('completed_tasks','task_id, user_id'),
    ('poll_votes','poll_id, user_id')
  ) as t(tbl,cols)
  loop
    if not exists (select 1 from pg_constraint con
                   join pg_class rel on rel.oid = con.conrelid
                   join pg_namespace n on n.oid = rel.relnamespace
                   where n.nspname='public' and rel.relname=r.tbl and con.contype in ('p','u')) then
      begin
        execute format('alter table public.%I add primary key (%s)', r.tbl, r.cols);
      exception when others then
        raise notice 'composite PK skipped for %: %', r.tbl, sqlerrm;
      end;
    end if;
  end loop;
end $$;

do $$
begin
  create unique index if not exists join_requests_one_pending_per_receiver
    on public.join_requests (board_id, receiver_id) where status = 'pending';
exception when others then
  raise notice 'pending-invite unique index skipped: %', sqlerrm;
end $$;

-- ----------------------------------------------------------------------------
-- 7. Foreign keys — REQUIRED for PostgREST embeds to resolve at all:
--    board_members->boards, board_members->profiles, boards->board_members,
--    tasks->columns, tasks->boards, messages->profiles, messages->boards,
--    activities->boards/profiles, join_requests->boards/profiles(sender_id),
--    completed_tasks->tasks, polls->poll_votes, etc.
--    Added only where no FK exists on that column; failures are noticed,
--    not fatal (orphan rows / wrong column type need manual cleanup).
-- ----------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in select * from (values
    ('boards','created_by','profiles','id'),
    ('board_members','board_id','boards','id'),
    ('board_members','user_id','profiles','id'),
    ('columns','board_id','boards','id'),
    ('tasks','board_id','boards','id'),
    ('tasks','column_id','columns','id'),
    ('completed_tasks','task_id','tasks','id'),
    ('completed_tasks','user_id','profiles','id'),
    ('activities','board_id','boards','id'),
    ('activities','user_id','profiles','id'),
    ('join_requests','board_id','boards','id'),
    ('join_requests','sender_id','profiles','id'),
    ('join_requests','receiver_id','profiles','id'),
    ('messages','board_id','boards','id'),
    ('messages','sender_id','profiles','id'),
    ('polls','board_id','boards','id'),
    ('polls','created_by','profiles','id'),
    ('poll_votes','poll_id','polls','id'),
    ('poll_votes','user_id','profiles','id'),
    ('user_settings','user_id','profiles','id')
  ) as t(tbl,col,ref_tbl,ref_col)
  loop
    if not exists (
      select 1 from pg_constraint con
      join pg_class rel on rel.oid = con.conrelid
      join pg_namespace n on n.oid = rel.relnamespace
      join pg_attribute att on att.attrelid = rel.oid and att.attnum = any(con.conkey)
      where n.nspname='public' and rel.relname=r.tbl and con.contype='f' and att.attname=r.col
    ) then
      begin
        execute format(
          'alter table public.%I add constraint %I foreign key (%I) references public.%I (%I) on delete cascade',
          r.tbl, r.tbl || '_' || r.col || '_fkey', r.col, r.ref_tbl, r.ref_col);
      exception when others then
        raise notice 'FK skipped for %.% -> %.%: %', r.tbl, r.col, r.ref_tbl, r.ref_col, sqlerrm;
      end;
    end if;
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- 8. Backfill rows the code assumes exist: a profile + settings row for
--    every auth user (incl. the test signup), owner membership per board.
--    (Dashboard layout does profiles.single(); board creation never
--     inserts the owner into board_members itself.)
-- ----------------------------------------------------------------------------
do $$
begin
  begin
    insert into public.profiles (id, display_name, email, photo_url)
    select u.id,
           coalesce(u.raw_user_meta_data ->> 'display_name',
                    u.raw_user_meta_data ->> 'full_name',
                    u.raw_user_meta_data ->> 'name'),
           u.email,
           coalesce(u.raw_user_meta_data ->> 'avatar_url',
                    u.raw_user_meta_data ->> 'picture')
    from auth.users u
    on conflict (id) do nothing;
  exception when others then raise notice 'profiles backfill skipped: %', sqlerrm; end;
  begin
    insert into public.user_settings (user_id)
    select id from public.profiles
    on conflict (user_id) do nothing;
  exception when others then raise notice 'user_settings backfill skipped: %', sqlerrm; end;
  begin
    insert into public.board_members (board_id, user_id, role)
    select b.id, b.created_by, 'owner' from public.boards b
    where b.created_by is not null
    on conflict (board_id, user_id) do nothing;
  exception when others then raise notice 'owner membership backfill skipped: %', sqlerrm; end;
end $$;

-- ----------------------------------------------------------------------------
-- 9. GRANTS — schema.sql never granted table privileges. Without these the
--    `authenticated` API role gets "permission denied" on every query no
--    matter what RLS says. RLS below still restricts rows per user.
-- ----------------------------------------------------------------------------
grant usage on schema public to anon, authenticated, service_role;
grant select, insert, update, delete on
  public.profiles, public.boards, public.board_members, public.columns,
  public.tasks, public.completed_tasks, public.activities,
  public.join_requests, public.messages, public.polls, public.poll_votes,
  public.user_settings
to authenticated;
grant all on
  public.profiles, public.boards, public.board_members, public.columns,
  public.tasks, public.completed_tasks, public.activities,
  public.join_requests, public.messages, public.polls, public.poll_votes,
  public.user_settings
to service_role;
grant usage, select on all sequences in schema public to authenticated, service_role;

-- invites_disabled: MembersButton checks the error message for this string
create or replace function public.check_invites_allowed()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  if exists (select 1 from public.user_settings s
             where s.user_id = new.receiver_id and s.allow_invites = 'nobody') then
    raise exception 'invites_disabled';
  end if;
  return new;
end;
$$;
drop trigger if exists on_join_request_created on public.join_requests;
create trigger on_join_request_created
  before insert on public.join_requests
  for each row execute function public.check_invites_allowed();

-- Indexes for the app's common filters
do $$ begin
  create index if not exists idx_board_members_user   on public.board_members (user_id);
exception when others then raise notice 'create index skipped: %', sqlerrm; end $$;
do $$ begin
  create index if not exists idx_columns_board        on public.columns (board_id, position);
exception when others then raise notice 'create index skipped: %', sqlerrm; end $$;
do $$ begin
  create index if not exists idx_tasks_board          on public.tasks (board_id, column_id, position);
exception when others then raise notice 'create index skipped: %', sqlerrm; end $$;
do $$ begin
  create index if not exists idx_activities_board     on public.activities (board_id, created_at desc);
exception when others then raise notice 'create index skipped: %', sqlerrm; end $$;
do $$ begin
  create index if not exists idx_messages_board       on public.messages (board_id, created_at);
exception when others then raise notice 'create index skipped: %', sqlerrm; end $$;
do $$ begin
  create index if not exists idx_polls_board          on public.polls (board_id, created_at desc);
exception when others then raise notice 'create index skipped: %', sqlerrm; end $$;
do $$ begin
  create index if not exists idx_join_requests_recv   on public.join_requests (receiver_id, status);
exception when others then raise notice 'create index skipped: %', sqlerrm; end $$;
do $$ begin
  create index if not exists idx_completed_tasks_user on public.completed_tasks (user_id);
exception when others then raise notice 'create index skipped: %', sqlerrm; end $$;

-- ----------------------------------------------------------------------------
-- Leaderboard view (points = 10 per completed task; original formula unknown)
-- ----------------------------------------------------------------------------
do $$
begin
  if exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
             where n.nspname = 'public' and c.relname = 'leaderboard' and c.relkind = 'r') then
    raise notice 'leaderboard exists as a TABLE, leaving it untouched (check manually)';
  else
    execute $v$
      create or replace view public.leaderboard as
      select
        p.id as user_id,
        p.display_name,
        p.photo_url,
        (count(ct.task_id) * 10)::bigint as points
      from public.profiles p
      left join public.completed_tasks ct on ct.user_id = p.id
      group by p.id, p.display_name, p.photo_url
    $v$;
  end if;
end $$;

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
-- First drop EVERY existing policy on the 12 app tables: an improvised
-- restrictive policy would keep blocking reads even after correct policies
-- are added below (permissive policies OR together, restrictive ones AND).
-- ----------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in
    select policyname, tablename from pg_policies
    where schemaname = 'public'
      and tablename in ('profiles','boards','board_members','columns','tasks',
                        'completed_tasks','activities','join_requests','messages',
                        'polls','poll_votes','user_settings')
  loop
    begin
      execute format('drop policy if exists %I on public.%I', r.policyname, r.tablename);
    exception when others then
      raise notice 'drop policy skipped for %.%: %', r.tablename, r.policyname, sqlerrm;
    end;
  end loop;
end $$;
do $$ begin
  alter table public.profiles        enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.boards          enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.board_members   enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.columns         enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.tasks           enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.completed_tasks enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.activities      enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.join_requests   enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.messages        enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.polls           enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.poll_votes      enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.user_settings   enable row level security;
exception when others then raise notice 'enable RLS skipped: %', sqlerrm; end $$;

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
do $$ begin
  alter table public.messages      replica identity full;
exception when others then raise notice 'replica identity skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.polls         replica identity full;
exception when others then raise notice 'replica identity skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.poll_votes    replica identity full;
exception when others then raise notice 'replica identity skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.columns       replica identity full;
exception when others then raise notice 'replica identity skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.tasks         replica identity full;
exception when others then raise notice 'replica identity skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.activities    replica identity full;
exception when others then raise notice 'replica identity skipped: %', sqlerrm; end $$;
do $$ begin
  alter table public.join_requests replica identity full;
exception when others then raise notice 'replica identity skipped: %', sqlerrm; end $$;

do $$
declare t text;
begin
  foreach t in array array['messages','polls','poll_votes','columns','tasks','activities','join_requests']
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      begin
        execute format('alter publication supabase_realtime add table public.%I', t);
      exception when others then
        raise notice 'realtime add skipped for %: %', t, sqlerrm;
      end;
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

-- ----------------------------------------------------------------------------
-- 10. Tell PostgREST to reload its schema cache so new columns/FKs/grants
--     are visible to the API immediately.
-- ----------------------------------------------------------------------------
notify pgrst, 'reload schema';
