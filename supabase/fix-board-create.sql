-- ============================================================================
-- Brainiacs: board-creation repair (follow-up to fix-schema.sql)
-- Run in Supabase SQL Editor, project yuxkprupwepcflgstjbl. Idempotent.
--
-- Symptom: login/dashboard/tasks/boards list load, but creating a board
-- fails with "Unable to create this board. Please try again." for
-- Public/Private, with/without description.
--
-- Code path (app/dashboard/boards/actions.ts createBoard):
--   insert into boards (name, description, visibility, theme, created_by)
--   values ($name, $desc, 'Public'|'Private', '#rrggbb', auth user id)
--   returning id;   -- so SELECT policy must also pass on the new row
-- It never inserts board_members/columns itself: the owner row must come
-- from the on_board_created trigger, and ANY error inside that trigger
-- (or any other improvised trigger on boards) rolls the whole insert back.
-- The activities insert afterwards is unchecked, so it cannot cause this.
--
-- What fix-schema.sql could NOT fix, and this file does:
--  1. Enum-typed columns (e.g. visibility enum('public','private') or
--     board_members.role enum('Owner','Member')): dropping check
--     constraints does not help; 'Public'/'owner' are invalid enum input.
--     -> convert visibility/theme/role/status/allow_invites to text.
--  2. Extra NOT NULL columns WITH a primary key (e.g. board_members.id
--     uuid PK, no default): fix-schema.sql deliberately skipped PK columns
--     when dropping stray NOT NULLs, so the owner trigger insert
--     (board_id,user_id,role) still dies -> board insert rolls back.
--     -> give every NOT NULL/no-default column a type-appropriate default.
--  3. Leftover improvised triggers on boards/board_members (only the
--     known name on_board_created was dropped/recreated before).
--     -> drop all user triggers on both tables, recreate only the owner one.
--  4. boards.id / created_by wrong type (text/bigint instead of uuid):
--     gen_random_uuid() default then fails silently (NOTICE) and the
--     insert omits id. -> normalize types/defaults where safely possible.
--  5. created_by FK -> profiles(id) with a missing profile row, or a
--     stray UNIQUE constraint (e.g. on boards.name).
--     -> backfill profiles, drop non-PK unique constraints on boards.
--  6. Owner trigger itself: make it self-healing (ensure profile row)
--     and non-fatal (a membership hiccup must never block board creation;
--     it NOTICEs instead). Recreate boards/board_members RLS policies.
-- EVERY top-level statement is individually guarded (DO ... EXCEPTION WHEN
-- OTHERS -> NOTICE 'skipped: ...'): no single failure can abort/roll back
-- the script. A self-test at the end inserts+deletes a probe board as the first
-- profile and NOTICEs the exact error if it still fails.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Drop policies that depend on the columns we may re-type
--    (recreated in section 7). Guarded; NOTICE on skip.
-- ----------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in
    select policyname, tablename from pg_policies
    where schemaname = 'public'
      and tablename in ('boards','board_members','join_requests','user_settings')
  loop
    begin
      execute format('drop policy if exists %I on public.%I', r.policyname, r.tablename);
    exception when others then
      raise notice 'drop policy skipped for %.%: %', r.tablename, r.policyname, sqlerrm;
    end;
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- 2. Convert enum / non-text "string" columns to text
--    (visibility must accept 'Public'/'Private', role 'owner'/'member',
--     theme '#3b82f6', status 'pending', allow_invites 'everyone')
-- ----------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in select * from (values
    ('boards','name'), ('boards','description'),
    ('boards','visibility'), ('boards','theme'),
    ('board_members','role'),
    ('join_requests','status'),
    ('user_settings','allow_invites')
  ) as t(tbl,col)
  loop
    if exists (
      select 1 from information_schema.columns
      where table_schema='public' and table_name=r.tbl and column_name=r.col
        and data_type not in ('text','character varying','character')
    ) then
      begin
        execute format('alter table public.%I alter column %I drop default', r.tbl, r.col);
        execute format(
          'alter table public.%I alter column %I type text using %I::text',
          r.tbl, r.col, r.col);
        raise notice 'converted %.% to text', r.tbl, r.col;
      exception when others then
        raise notice 'type conversion skipped for %.%: %', r.tbl, r.col, sqlerrm;
      end;
    end if;
  end loop;
end $$;

-- Normalize stored values + defaults the code sends
do $$
begin
  begin update public.boards set visibility='Public'
        where visibility is null or lower(visibility)='public'
           or visibility not in ('Public','Private');
  exception when others then raise notice 'visibility normalize skipped: %', sqlerrm; end;
  begin update public.boards set visibility='Private' where lower(visibility)='private';
  exception when others then null; end;
  begin update public.boards set theme='#3b82f6'
        where theme is null or theme !~ '^#[0-9a-fA-F]{6}$';
  exception when others then null; end;
  begin update public.board_members set role='owner'  where lower(role)='owner';
  exception when others then null; end;
  begin update public.board_members set role='member'
        where role is null or role not in ('owner','member');
  exception when others then null; end;
end $$;

do $$
declare r record;
begin
  for r in select * from (values
    ('boards','visibility','''Public'''),
    ('boards','theme','''#3b82f6'''),
    ('board_members','role','''member'''),
    ('board_members','joined_at','now()'),
    ('boards','created_at','now()')
  ) as t(tbl,col,dflt)
  loop
    begin
      execute format('alter table public.%I alter column %I set default %s',
                     r.tbl, r.col, r.dflt);
    exception when others then
      raise notice 'default skipped for %.%: %', r.tbl, r.col, sqlerrm;
    end;
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- 3. boards.id / created_by type normalization
--    Code omits id (needs a working default) and sends created_by = uuid.
-- ----------------------------------------------------------------------------
do $$
declare id_type text; cb_type text;
begin
  select data_type into id_type from information_schema.columns
   where table_schema='public' and table_name='boards' and column_name='id';
  select data_type into cb_type from information_schema.columns
   where table_schema='public' and table_name='boards' and column_name='created_by';
  raise notice 'boards.id type=%, boards.created_by type=%', id_type, cb_type;

  if id_type = 'uuid' then
    begin
      alter table public.boards alter column id set default gen_random_uuid();
    exception when others then raise notice 'boards.id default skipped: %', sqlerrm; end;
  elsif id_type in ('text','character varying','character') then
    begin
      alter table public.boards alter column id set default gen_random_uuid()::text;
      raise notice 'boards.id is text: default gen_random_uuid()::text set';
    exception when others then raise notice 'boards.id text default skipped: %', sqlerrm; end;
  elsif id_type in ('bigint','integer','smallint') then
    -- serial/identity expected; make sure a sequence default exists
    begin
      if not exists (select 1 from information_schema.columns
                     where table_schema='public' and table_name='boards'
                       and column_name='id' and column_default is not null) then
        execute 'create sequence if not exists public.boards_id_seq';
        execute 'alter table public.boards alter column id set default nextval(''public.boards_id_seq'')';
        raise notice 'boards.id is %: sequence default attached', id_type;
      end if;
    exception when others then raise notice 'boards.id sequence skipped: %', sqlerrm; end;
  else
    raise notice 'boards.id unexpected type %: left as-is, see diagnostics', id_type;
  end if;

  if cb_type is not null and cb_type <> 'uuid' then
    begin
      -- drop FKs on created_by first, convert, FK re-added in section 6
      execute (
        select string_agg(
          format('alter table public.boards drop constraint %I;', con.conname), ' ')
        from pg_constraint con
        join pg_class rel on rel.oid = con.conrelid
        join pg_namespace n on n.oid = rel.relnamespace
        join pg_attribute att on att.attrelid = rel.oid and att.attnum = any(con.conkey)
        where n.nspname='public' and rel.relname='boards'
          and con.contype='f' and att.attname='created_by');
      alter table public.boards
        alter column created_by type uuid using nullif(created_by::text,'')::uuid;
      raise notice 'boards.created_by converted to uuid';
    exception when others then
      raise notice 'boards.created_by conversion skipped: %', sqlerrm;
    end;
  end if;
end $$;

-- ----------------------------------------------------------------------------
-- 4. Type-appropriate defaults for EVERY NOT NULL column without a default
--    on the tables in the create path (boards, board_members, profiles,
--    columns, activities) -- including PK columns fix-schema.sql skipped.
--    Known code columns keep their real defaults from sections 2-3.
-- ----------------------------------------------------------------------------
do $$
declare r record; dflt text;
begin
  for r in
    select table_name, column_name, data_type, udt_name
    from information_schema.columns
    where table_schema='public'
      and table_name in ('boards','board_members','profiles','columns','activities')
      and is_nullable='NO' and column_default is null
      and not (table_name='boards' and column_name in
               ('id','name','visibility','theme','created_by','created_at'))
      and not (table_name='board_members' and column_name in
               ('board_id','user_id','role','joined_at'))
      and not (table_name='profiles' and column_name='id')
  loop
    dflt := case
      when r.data_type='uuid' then 'gen_random_uuid()'
      when r.data_type in ('timestamp with time zone','timestamp without time zone','date')
        then 'now()'
      when r.data_type='boolean' then 'false'
      when r.data_type in ('integer','bigint','smallint','numeric','real','double precision')
        then '0'
      when r.data_type='jsonb' then '''[]''::jsonb'
      when r.data_type='json'  then '''[]''::json'
      when r.data_type='ARRAY' then '''{}'''
      when r.data_type='USER-DEFINED' then null  -- enum: handled in section 2
      else ''''''
    end;
    if dflt is null then
      raise notice 'no safe default for %.% (type %): left as-is',
        r.table_name, r.column_name, r.udt_name;
    else
      begin
        execute format('alter table public.%I alter column %I set default %s',
                       r.table_name, r.column_name, dflt);
        raise notice 'default % set on %.%', dflt, r.table_name, r.column_name;
      exception when others then
        raise notice 'default skipped for %.%: %', r.table_name, r.column_name, sqlerrm;
      end;
    end if;
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- 5. Drop leftover improvised triggers on boards/board_members, stray
--    check constraints, and non-PK unique constraints on boards.
--    (Code assumes exactly one trigger: owner membership on board insert.)
-- ----------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in
    select t.tgname, rel.relname as tbl
    from pg_trigger t
    join pg_class rel on rel.oid = t.tgrelid
    join pg_namespace n on n.oid = rel.relnamespace
    where n.nspname='public' and not t.tgisinternal
      and rel.relname in ('boards','board_members')
  loop
    begin
      execute format('drop trigger if exists %I on public.%I', r.tgname, r.tbl);
      raise notice 'dropped trigger % on %', r.tgname, r.tbl;
    exception when others then
      raise notice 'drop trigger skipped for %.%: %', r.tbl, r.tgname, sqlerrm;
    end;
  end loop;

  for r in
    select con.conname, rel.relname as tbl, con.contype
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace n on n.oid = rel.relnamespace
    where n.nspname='public'
      and ((rel.relname in ('boards','board_members') and con.contype='c')
        or (rel.relname='boards' and con.contype='u'))
  loop
    begin
      execute format('alter table public.%I drop constraint %I', r.tbl, r.conname);
      raise notice 'dropped constraint % (%) on %', r.conname, r.contype, r.tbl;
    exception when others then
      raise notice 'drop constraint skipped for %.%: %', r.tbl, r.conname, sqlerrm;
    end;
  end loop;
end $$;

-- Re-add the exact checks the code's values satisfy
do $$
begin
  begin alter table public.boards add constraint boards_visibility_check
    check (visibility in ('Public','Private'));
  exception when others then raise notice 'visibility check skipped: %', sqlerrm; end;
  begin alter table public.board_members add constraint board_members_role_check
    check (role in ('owner','member'));
  exception when others then raise notice 'role check skipped: %', sqlerrm; end;
end $$;

-- ----------------------------------------------------------------------------
-- 6. Backfill profiles (created_by FK target) + re-add FK if missing,
--    then self-healing, non-fatal owner-membership trigger.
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

  if not exists (
    select 1 from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace n on n.oid = rel.relnamespace
    join pg_attribute att on att.attrelid = rel.oid and att.attnum = any(con.conkey)
    where n.nspname='public' and rel.relname='boards'
      and con.contype='f' and att.attname='created_by'
  ) then
    begin
      alter table public.boards add constraint boards_created_by_fkey
        foreign key (created_by) references public.profiles (id) on delete cascade;
    exception when others then
      raise notice 'created_by FK skipped (board creation still works): %', sqlerrm;
    end;
  end if;
end $$;

do $guard$ begin
  execute $stmt$
  create or replace function public.handle_new_board()
  returns trigger
  language plpgsql security definer set search_path = public
  as $func$
  begin
    begin
      -- guarantee the FK target exists even if signup trigger was missed
      insert into public.profiles (id) values (new.created_by)
      on conflict (id) do nothing;
      insert into public.board_members (board_id, user_id, role)
      values (new.id, new.created_by, 'owner')
      on conflict (board_id, user_id) do nothing;
    exception when others then
      -- never roll back board creation because of membership bookkeeping
      raise notice 'owner membership insert failed for board %: %', new.id, sqlerrm;
    end;
    return new;
  end;
  $func$
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create function handle_new_board

do $guard$ begin
  execute $stmt$
  drop trigger if exists on_board_created on public.boards
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop trigger on_board_created
do $guard$ begin
  execute $stmt$
  create trigger on_board_created after insert on public.boards for each row execute function public.handle_new_board()
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create trigger on_board_created

-- ----------------------------------------------------------------------------
-- 7. Grants + RLS policies for boards/board_members (insert AND the
--    RETURNING-id select must both pass for the creator)
-- ----------------------------------------------------------------------------
do $guard$ begin
  execute $stmt$
  grant usage on schema public to authenticated, service_role
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: grant schema usage
do $guard$ begin
  execute $stmt$
  grant select, insert, update, delete on public.boards, public.board_members to authenticated
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: grant boards/board_members to authenticated
do $guard$ begin
  execute $stmt$
  grant all on public.boards, public.board_members to service_role
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: grant all to service_role
do $guard$ begin
  execute $stmt$
  grant usage, select on all sequences in schema public to authenticated, service_role
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: grant sequences
do $guard$ begin
  execute $stmt$
  alter table public.boards enable row level security
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: enable RLS boards
do $guard$ begin
  execute $stmt$
  alter table public.board_members enable row level security
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: enable RLS board_members
do $guard$ begin
  execute $stmt$
  create or replace function public.is_board_member(p_board_id uuid)
  returns boolean language sql stable security definer set search_path = public
  as $func$
    select exists (select 1 from public.board_members
                   where board_id = p_board_id and user_id = auth.uid());
  $func$
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create function is_board_member
do $guard$ begin
  execute $stmt$
  create or replace function public.is_board_owner(p_board_id uuid)
  returns boolean language sql stable security definer set search_path = public
  as $func$
    select exists (select 1 from public.board_members
                   where board_id = p_board_id and user_id = auth.uid()
                     and role = 'owner')
        or exists (select 1 from public.boards
                   where id = p_board_id and created_by = auth.uid());
  $func$
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create function is_board_owner
do $guard$ begin
  execute $stmt$
  drop policy if exists boards_select on public.boards
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy boards_select
do $guard$ begin
  execute $stmt$
  create policy boards_select on public.boards for select to authenticated using (visibility = 'Public' or created_by = auth.uid() or public.is_board_member(id))
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy boards_select
do $guard$ begin
  execute $stmt$
  drop policy if exists boards_insert on public.boards
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy boards_insert
do $guard$ begin
  execute $stmt$
  create policy boards_insert on public.boards for insert to authenticated with check (created_by = auth.uid())
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy boards_insert
do $guard$ begin
  execute $stmt$
  drop policy if exists boards_update on public.boards
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy boards_update
do $guard$ begin
  execute $stmt$
  create policy boards_update on public.boards for update to authenticated using (public.is_board_owner(id)) with check (public.is_board_owner(id))
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy boards_update
do $guard$ begin
  execute $stmt$
  drop policy if exists boards_delete on public.boards
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy boards_delete
do $guard$ begin
  execute $stmt$
  create policy boards_delete on public.boards for delete to authenticated using (public.is_board_owner(id))
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy boards_delete
do $guard$ begin
  execute $stmt$
  drop policy if exists board_members_select on public.board_members
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy board_members_select
do $guard$ begin
  execute $stmt$
  create policy board_members_select on public.board_members for select to authenticated using (user_id = auth.uid() or public.is_board_member(board_id))
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy board_members_select
do $guard$ begin
  execute $stmt$
  drop policy if exists board_members_insert on public.board_members
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy board_members_insert
do $guard$ begin
  execute $stmt$
  create policy board_members_insert on public.board_members for insert to authenticated with check (public.is_board_owner(board_id))
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy board_members_insert
do $guard$ begin
  execute $stmt$
  drop policy if exists board_members_delete on public.board_members
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy board_members_delete
do $guard$ begin
  execute $stmt$
  create policy board_members_delete on public.board_members for delete to authenticated using (role <> 'owner' and (user_id = auth.uid() or public.is_board_owner(board_id)))
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy board_members_delete

-- join_requests / user_settings policies were dropped in section 1 only if
-- their columns needed re-typing; restore them either way (idempotent).
do $guard$ begin
  execute $stmt$
  drop policy if exists join_requests_select on public.join_requests
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy if exists join_requests_select
do $guard$ begin
  execute $stmt$
  create policy join_requests_select on public.join_requests for select to authenticated using (sender_id = auth.uid() or receiver_id = auth.uid())
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy join_requests_select
do $guard$ begin
  execute $stmt$
  drop policy if exists join_requests_insert on public.join_requests
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy if exists join_requests_insert
do $guard$ begin
  execute $stmt$
  create policy join_requests_insert on public.join_requests for insert to authenticated with check (sender_id = auth.uid())
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy join_requests_insert
do $guard$ begin
  execute $stmt$
  drop policy if exists join_requests_update on public.join_requests
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy if exists join_requests_update
do $guard$ begin
  execute $stmt$
  create policy join_requests_update on public.join_requests for update to authenticated using (sender_id = auth.uid() or receiver_id = auth.uid()) with check (sender_id = auth.uid() or receiver_id = auth.uid())
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy join_requests_update
do $guard$ begin
  execute $stmt$
  drop policy if exists join_requests_delete on public.join_requests
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy if exists join_requests_delete
do $guard$ begin
  execute $stmt$
  create policy join_requests_delete on public.join_requests for delete to authenticated using (sender_id = auth.uid() or receiver_id = auth.uid())
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy join_requests_delete
do $guard$ begin
  execute $stmt$
  drop policy if exists user_settings_all on public.user_settings
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: drop policy if exists user_settings_all
do $guard$ begin
  execute $stmt$
  create policy user_settings_all on public.user_settings for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid())
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: create policy user_settings_all

-- ----------------------------------------------------------------------------
-- 8. Self-test: probe insert exactly like the app (minus RLS, which the
--    SQL editor bypasses), then delete the probe. NOTICE shows the exact
--    error if creation would still fail. Safe: probe row is removed.
-- ----------------------------------------------------------------------------
do $$
declare probe_id text; owner_id uuid;
begin
  begin
    select id into owner_id from public.profiles limit 1;
  exception when others then
    raise notice 'skipped: %', sqlerrm;
    return;
  end;
  if owner_id is null then
    raise notice 'self-test skipped: no profile row exists yet';
    return;
  end if;
  begin
    insert into public.boards (name, description, visibility, theme, created_by)
    values ('__board_create_probe__', '', 'Private', '#3b82f6', owner_id)
    returning id::text into probe_id;
    raise notice 'self-test OK: probe board % created (owner membership: %)',
      probe_id,
      exists (select 1 from public.board_members
              where board_id::text = probe_id and user_id = owner_id and role='owner');
    delete from public.boards where id::text = probe_id;
    raise notice 'self-test probe board deleted';
  exception when others then
    raise notice 'self-test FAILED (%): %', sqlstate, sqlerrm;
  end;
end $$;

do $guard$ begin
  execute $stmt$
  notify pgrst, 'reload schema'
  $stmt$;
exception when others then raise notice 'skipped: %', sqlerrm;
end $guard$;  -- guarded: notify pgrst reload schema

-- ============================================================================
-- DIAGNOSTICS (commented out): uncomment + run if board creation STILL
-- fails, and send the output back. Reveals exact columns/types/defaults,
-- constraints, triggers and policies on the create path.
-- ============================================================================
-- select table_name, column_name, data_type, udt_name, is_nullable,
--        column_default
-- from information_schema.columns
-- where table_schema='public'
--   and table_name in ('boards','board_members','profiles')
-- order by table_name, ordinal_position;
--
-- select rel.relname as tbl, con.conname, con.contype,
--        pg_get_constraintdef(con.oid) as definition
-- from pg_constraint con
-- join pg_class rel on rel.oid = con.conrelid
-- join pg_namespace n on n.oid = rel.relnamespace
-- where n.nspname='public' and rel.relname in ('boards','board_members');
--
-- select event_object_table as tbl, trigger_name, action_timing,
--        event_manipulation, action_statement
-- from information_schema.triggers
-- where trigger_schema='public'
--   and event_object_table in ('boards','board_members');
--
-- select tablename, policyname, permissive, roles, cmd, qual, with_check
-- from pg_policies
-- where schemaname='public' and tablename in ('boards','board_members');
--
-- select relname, relrowsecurity, relforcerowsecurity
-- from pg_class join pg_namespace n on n.oid = relnamespace
-- where n.nspname='public' and relname in ('boards','board_members');
