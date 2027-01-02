-- 534Go shared sessions: run this once in Supabase → SQL Editor → New query → Run.
-- Safe to run again; it updates the functions in place.

-- One row per shared match: its code, the whole shared state and a version number.
create table if not exists public.sessions (
  code        text primary key,
  state       jsonb not null,
  version     integer not null default 1,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- Players can read a session (they need its code), but never write to the table directly.
alter table public.sessions enable row level security;
drop policy if exists "Anyone can read a session" on public.sessions;
create policy "Anyone can read a session" on public.sessions
  for select to anon, authenticated using (true);
grant select on public.sessions to anon, authenticated;
revoke insert, update, delete on public.sessions from anon, authenticated;

-- Start a shared match: stores the state under a new 5-character code and returns the code.
-- Also tidies away sessions nobody has touched for 3 days.
create or replace function public.create_session(p_state jsonb)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';  -- no 0/O, 1/I/L
  new_code text;
begin
  if p_state is null or jsonb_typeof(p_state) <> 'object' or pg_column_size(p_state) > 200000 then
    raise exception 'invalid state';
  end if;
  delete from sessions where updated_at < now() - interval '3 days';
  loop
    new_code := '';
    for i in 1..5 loop
      new_code := new_code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    begin
      insert into sessions (code, state) values (new_code, p_state);
      return new_code;
    exception when unique_violation then
      -- code already taken: try another
    end;
  end loop;
end;
$$;

-- Save a change. Only succeeds if the phone was looking at the latest version,
-- so two phones can never overwrite each other.
-- Returns the new version, -1 if someone else changed it first, -2 if the code doesn't exist.
create or replace function public.push_state(p_code text, p_version integer, p_state jsonb)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  new_version integer;
begin
  if p_state is null or jsonb_typeof(p_state) <> 'object' or pg_column_size(p_state) > 200000 then
    raise exception 'invalid state';
  end if;
  update sessions
     set state = p_state, version = version + 1, updated_at = now()
   where code = upper(p_code) and version = p_version
  returning version into new_version;
  if new_version is null then
    if exists (select 1 from sessions where code = upper(p_code)) then
      return -1;
    end if;
    return -2;
  end if;
  return new_version;
end;
$$;

-- Tiny query used by the GitHub job so the free project doesn't pause for inactivity.
create or replace function public.keep_alive()
returns integer
language sql
security definer
set search_path = public
as $$ select count(*)::integer from sessions $$;

revoke all on function public.create_session(jsonb) from public;
revoke all on function public.push_state(text, integer, jsonb) from public;
revoke all on function public.keep_alive() from public;
grant execute on function public.create_session(jsonb) to anon, authenticated;
grant execute on function public.push_state(text, integer, jsonb) to anon, authenticated;
grant execute on function public.keep_alive() to anon, authenticated;

-- Send live updates for this table to subscribed phones.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'sessions'
  ) then
    alter publication supabase_realtime add table public.sessions;
  end if;
end;
$$;
