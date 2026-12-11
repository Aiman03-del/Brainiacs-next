-- ============================================================================
-- Brainiacs — fix board creation (boards.owner_id) + profiles columns
-- Live project: yuxkprupwepcflgstjbl
--
-- Root cause found live: boards has an extra improvised column
--   owner_id uuid NOT NULL DEFAULT gen_random_uuid()
--   FK boards_owner_id_fkey -> profiles(id)
-- The app inserts created_by only, so owner_id gets a random uuid that is
-- not in profiles -> FK violation 23503 -> board creation fails.
-- Also profiles has ONLY id + email (display_name/photo_url missing).
--
-- Fully guarded: every step is wrapped so no single failure aborts the
-- script. Idempotent, non-destructive. Paste into Supabase SQL Editor -> Run.
-- The final SELECT returns one row with the self-test result.
-- ============================================================================

create temp table if not exists _fix_owner_result (result text);
delete from _fix_owner_result;

-- ----------------------------------------------------------------------------
-- 1. profiles: add missing columns, backfill from auth.users
-- ----------------------------------------------------------------------------
do $$
begin
  begin
    alter table public.profiles add column if not exists display_name text;
  exception when others then
    raise notice 'profiles.display_name skipped: % %', sqlstate, sqlerrm;
  end;
  begin
    alter table public.profiles add column if not exists photo_url text;
  exception when others then
    raise notice 'profiles.photo_url skipped: % %', sqlstate, sqlerrm;
  end;
  begin
    alter table public.profiles
      add column if not exists created_at timestamptz default now();
  exception when others then
    raise notice 'profiles.created_at skipped: % %', sqlstate, sqlerrm;
  end;
  begin
    alter table public.profiles alter column created_at set default now();
  exception when others then
    raise notice 'profiles.created_at default skipped: % %', sqlstate, sqlerrm;
  end;
end $$;

do $$
begin
  insert into public.profiles (id, email, display_name, photo_url, created_at)
  select
    u.id,
    u.email,
    coalesce(
      nullif(u.raw_user_meta_data ->> 'display_name', ''),
      nullif(u.raw_user_meta_data ->> 'full_name', ''),
      nullif(u.raw_user_meta_data ->> 'name', ''),
      split_part(coalesce(u.email, 'user'), '@', 1)
    ),
    coalesce(
      nullif(u.raw_user_meta_data ->> 'photo_url', ''),
      nullif(u.raw_user_meta_data ->> 'avatar_url', ''),
      nullif(u.raw_user_meta_data ->> 'picture', '')
    ),
    coalesce(u.created_at, now())
  from auth.users u
  on conflict (id) do update
    set email        = coalesce(excluded.email, public.profiles.email),
        display_name = coalesce(public.profiles.display_name, excluded.display_name),
        photo_url    = coalesce(public.profiles.photo_url, excluded.photo_url),
        created_at   = coalesce(public.profiles.created_at, excluded.created_at);
  raise notice 'profiles backfill from auth.users done';
exception when others then
  raise notice 'profiles backfill skipped: % %', sqlstate, sqlerrm;
end $$;

-- ----------------------------------------------------------------------------
-- 2. boards.owner_id: drop FK, drop NOT NULL, drop random default,
--    backfill from created_by, keep it synced on future inserts
-- ----------------------------------------------------------------------------
do $$
declare
  r record;
begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'boards'
      and column_name = 'owner_id'
  ) then
    raise notice 'boards.owner_id does not exist, nothing to fix';
    return;
  end if;

  -- Drop every FK constraint on boards.owner_id (incl. boards_owner_id_fkey)
  for r in
    select con.conname
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace nsp on nsp.oid = rel.relnamespace
    join pg_attribute att
      on att.attrelid = rel.oid and att.attnum = any (con.conkey)
    where nsp.nspname = 'public' and rel.relname = 'boards'
      and att.attname = 'owner_id' and con.contype = 'f'
  loop
    begin
      execute format('alter table public.boards drop constraint if exists %I', r.conname);
      raise notice 'dropped FK % on boards.owner_id', r.conname;
    exception when others then
      raise notice 'drop FK % skipped: % %', r.conname, sqlstate, sqlerrm;
    end;
  end loop;

  begin
    alter table public.boards alter column owner_id drop not null;
  exception when others then
    raise notice 'boards.owner_id drop not null skipped: % %', sqlstate, sqlerrm;
  end;

  begin
    alter table public.boards alter column owner_id drop default;
  exception when others then
    raise notice 'boards.owner_id drop default skipped: % %', sqlstate, sqlerrm;
  end;

  begin
    update public.boards set owner_id = created_by where owner_id is null;
    raise notice 'boards.owner_id backfilled from created_by';
  exception when others then
    raise notice 'boards.owner_id backfill skipped: % %', sqlstate, sqlerrm;
  end;
end $$;

-- Trigger: owner_id := coalesce(owner_id, created_by) on insert.
-- Only attached when the column exists; function itself never raises.
do $$
begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'boards'
      and column_name = 'owner_id'
  ) then
    raise notice 'boards owner trigger skipped: no owner_id column';
    return;
  end if;

  begin
    execute $fn$
      create or replace function public.set_board_owner_id()
      returns trigger
      language plpgsql
      as $body$
      begin
        begin
          new.owner_id := coalesce(new.owner_id, new.created_by);
        exception when others then
          null; -- never block a board insert
        end;
        return new;
      end;
      $body$
    $fn$;
  exception when others then
    raise notice 'set_board_owner_id function skipped: % %', sqlstate, sqlerrm;
    return;
  end;

  begin
    execute 'drop trigger if exists trg_set_board_owner_id on public.boards';
    execute 'create trigger trg_set_board_owner_id
               before insert on public.boards
               for each row execute function public.set_board_owner_id()';
    raise notice 'boards owner trigger installed';
  exception when others then
    raise notice 'boards owner trigger skipped: % %', sqlstate, sqlerrm;
  end;
end $$;

-- ----------------------------------------------------------------------------
-- 3. Generic safety sweep: any OTHER extra column (not in the app's known
--    column list) that is NOT NULL + DEFAULT gen_random_uuid() + FK to
--    profiles/auth.users is the same trap — relax it the same way.
-- ----------------------------------------------------------------------------
do $$
declare
  r record;
  c record;
begin
  for r in
    select col.table_name, col.column_name
    from information_schema.columns col
    where col.table_schema = 'public'
      and col.is_nullable = 'NO'
      and col.column_default ilike '%gen_random_uuid()%'
      -- FK from this column to profiles or auth.users
      and exists (
        select 1
        from pg_constraint con
        join pg_class rel on rel.oid = con.conrelid
        join pg_namespace nsp on nsp.oid = rel.relnamespace
        join pg_attribute att
          on att.attrelid = rel.oid and att.attnum = any (con.conkey)
        join pg_class ref on ref.oid = con.confrelid
        join pg_namespace refnsp on refnsp.oid = ref.relnamespace
        where nsp.nspname = 'public'
          and rel.relname = col.table_name
          and att.attname = col.column_name
          and con.contype = 'f'
          and ((refnsp.nspname = 'public' and ref.relname = 'profiles')
               or (refnsp.nspname = 'auth' and ref.relname = 'users'))
      )
      -- not a column the app code knows about
      and (col.table_name, col.column_name) not in (
        ('profiles','id'),('profiles','display_name'),('profiles','email'),
        ('profiles','photo_url'),('profiles','created_at'),
        ('boards','id'),('boards','name'),('boards','description'),
        ('boards','visibility'),('boards','theme'),('boards','created_by'),
        ('boards','created_at'),
        ('board_members','board_id'),('board_members','user_id'),
        ('board_members','role'),('board_members','joined_at'),
        ('columns','id'),('columns','board_id'),('columns','title'),
        ('columns','position'),('columns','created_at'),
        ('tasks','id'),('tasks','board_id'),('tasks','column_id'),
        ('tasks','title'),('tasks','description'),('tasks','start_at'),
        ('tasks','due_at'),('tasks','reminder'),('tasks','position'),
        ('tasks','created_at'),
        ('completed_tasks','task_id'),('completed_tasks','user_id'),
        ('completed_tasks','completed_at'),
        ('activities','id'),('activities','board_id'),('activities','user_id'),
        ('activities','entity'),('activities','action'),('activities','message'),
        ('activities','created_at'),
        ('join_requests','id'),('join_requests','board_id'),
        ('join_requests','sender_id'),('join_requests','receiver_id'),
        ('join_requests','status'),('join_requests','created_at'),
        ('messages','id'),('messages','board_id'),('messages','sender_id'),
        ('messages','text'),('messages','attachments'),('messages','reactions'),
        ('messages','is_pinned'),('messages','created_at'),
        ('messages','edited_at'),('messages','deleted_at'),
        ('polls','id'),('polls','board_id'),('polls','created_by'),
        ('polls','question'),('polls','options'),('polls','created_at'),
        ('poll_votes','poll_id'),('poll_votes','user_id'),
        ('poll_votes','option_index'),('poll_votes','created_at'),
        ('user_settings','user_id'),('user_settings','notify_invites'),
        ('user_settings','notify_task_reminders'),
        ('user_settings','allow_invites'),('user_settings','updated_at')
      )
  loop
    raise notice 'extra trap column found: %.%', r.table_name, r.column_name;

    for c in
      select con.conname
      from pg_constraint con
      join pg_class rel on rel.oid = con.conrelid
      join pg_namespace nsp on nsp.oid = rel.relnamespace
      join pg_attribute att
        on att.attrelid = rel.oid and att.attnum = any (con.conkey)
      where nsp.nspname = 'public' and rel.relname = r.table_name
        and att.attname = r.column_name and con.contype = 'f'
    loop
      begin
        execute format('alter table public.%I drop constraint if exists %I',
                       r.table_name, c.conname);
        raise notice 'dropped FK % on %.%', c.conname, r.table_name, r.column_name;
      exception when others then
        raise notice 'drop FK % on %.% skipped: % %',
          c.conname, r.table_name, r.column_name, sqlstate, sqlerrm;
      end;
    end loop;

    begin
      execute format('alter table public.%I alter column %I drop not null',
                     r.table_name, r.column_name);
    exception when others then
      raise notice '%.% drop not null skipped: % %',
        r.table_name, r.column_name, sqlstate, sqlerrm;
    end;

    begin
      execute format('alter table public.%I alter column %I drop default',
                     r.table_name, r.column_name);
      raise notice 'relaxed extra column %.%', r.table_name, r.column_name;
    exception when others then
      raise notice '%.% drop default skipped: % %',
        r.table_name, r.column_name, sqlstate, sqlerrm;
    end;
  end loop;
exception when others then
  raise notice 'generic sweep skipped: % %', sqlstate, sqlerrm;
end $$;

-- ----------------------------------------------------------------------------
-- 4. Self-test: insert a board exactly like the app does, then delete it.
--    Result is stored so the final SELECT shows it even if NOTICEs are hidden.
-- ----------------------------------------------------------------------------
do $$
declare
  v_uid uuid;
  v_board uuid;
begin
  select id into v_uid from public.profiles limit 1;
  if v_uid is null then
    insert into _fix_owner_result
    values ('self-test FAILED: no profiles row to use as created_by');
    raise notice 'self-test FAILED: no profiles row';
    return;
  end if;

  begin
    insert into public.boards (name, description, visibility, theme, created_by)
    values ('__fix_owner_selftest__', 'probe board, deleted immediately',
            'Public', '#3b82f6', v_uid)
    returning id into v_board;
  exception when others then
    insert into _fix_owner_result
    values (format('self-test FAILED: board insert error %s: %s', sqlstate, sqlerrm));
    raise notice 'self-test FAILED: % %', sqlstate, sqlerrm;
    return;
  end;

  begin
    delete from public.boards where id = v_board;
    insert into _fix_owner_result
    values ('self-test OK: board insert + delete succeeded');
    raise notice 'self-test OK';
  exception when others then
    insert into _fix_owner_result
    values (format('self-test OK insert, cleanup delete failed %s: %s (probe board %s left behind)',
                   sqlstate, sqlerrm, v_board));
    raise notice 'self-test insert OK, delete failed: % %', sqlstate, sqlerrm;
  end;
exception when others then
  insert into _fix_owner_result
  values (format('self-test FAILED: %s: %s', sqlstate, sqlerrm));
  raise notice 'self-test FAILED: % %', sqlstate, sqlerrm;
end $$;

-- Final result row (visible in the SQL Editor results grid)
select result as fix_owner_self_test from _fix_owner_result;
