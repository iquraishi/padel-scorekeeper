-- 534Go groups: player list and match history shared by a group's phones.
-- Run once in Supabase → SQL Editor → New query → Run (after setup.sql). Safe to run again.
-- Everything goes through the functions below; players never read or write the tables directly.

create table if not exists public.groups (
  code        text primary key,          -- 6 characters, used to join the group
  view_code   text unique not null,      -- 8 characters, read-only link to the day summary
  name        text not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.group_players (
  id          uuid primary key default gen_random_uuid(),
  group_code  text not null references public.groups(code) on delete cascade,
  name        text not null,
  archived    boolean not null default false,
  created_at  timestamptz not null default now()
);
create index if not exists group_players_group on public.group_players (group_code);

-- One row per finished match. "result" is a snapshot: names are stored as they were when
-- the match was played, so renaming someone later never changes past results.
create table if not exists public.group_matches (
  id          uuid primary key,          -- chosen by the app, so several phones saving the same match count once
  group_code  text not null references public.groups(code) on delete cascade,
  played_on   date not null,             -- the phone's local date when the match finished
  started_at  timestamptz,
  ended_at    timestamptz,
  result      jsonb not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
-- a match belongs to one group per row; the same match can be saved to two groups
alter table public.group_matches drop constraint if exists group_matches_pkey;
alter table public.group_matches add primary key (group_code, id);
create index if not exists group_matches_day on public.group_matches (group_code, played_on);

alter table public.groups enable row level security;
alter table public.group_players enable row level security;
alter table public.group_matches enable row level security;
revoke all on public.groups, public.group_players, public.group_matches from anon, authenticated;

-- ---------- helpers ----------
create or replace function public._group_exists(p_code text)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from groups where code = upper(p_code)) $$;

create or replace function public._random_code(len int)
returns text language plpgsql volatile
as $$
declare alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; out text := '';
begin
  for i in 1..len loop out := out || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1); end loop;
  return out;
end $$;

-- ---------- groups ----------
create or replace function public.create_group(p_name text)
returns json language plpgsql security definer set search_path = public
as $$
declare n text := btrim(coalesce(p_name, '')); c text; v text;
begin
  if length(n) < 1 or length(n) > 40 then raise exception 'Group names have 1 to 40 characters'; end if;
  loop
    c := _random_code(6); v := _random_code(8);
    begin
      insert into groups (code, view_code, name) values (c, v, n);
      return json_build_object('code', c, 'view_code', v, 'name', n);
    exception when unique_violation then end;
  end loop;
end $$;

create or replace function public.get_group(p_code text)
returns json language sql stable security definer set search_path = public
as $$ select json_build_object('code', code, 'view_code', view_code, 'name', name) from groups where code = upper(p_code) $$;

-- ---------- players ----------
create or replace function public.list_players(p_code text)
returns json language sql stable security definer set search_path = public
as $$
  select coalesce(json_agg(json_build_object('id', id, 'name', name) order by lower(name)), '[]'::json)
    from group_players where group_code = upper(p_code) and not archived
$$;

create or replace function public.add_player(p_code text, p_name text)
returns json language plpgsql security definer set search_path = public
as $$
declare n text := btrim(coalesce(p_name, '')); r group_players;
begin
  if not _group_exists(p_code) then raise exception 'No group with that code'; end if;
  if length(n) < 1 or length(n) > 24 then raise exception 'Player names have 1 to 24 characters'; end if;
  select * into r from group_players where group_code = upper(p_code) and lower(name) = lower(n) and not archived;
  if found then return json_build_object('id', r.id, 'name', r.name, 'existing', true); end if;
  if (select count(*) from group_players where group_code = upper(p_code) and not archived) >= 200 then
    raise exception 'A group can have up to 200 players';
  end if;
  insert into group_players (group_code, name) values (upper(p_code), n) returning * into r;
  update groups set updated_at = now() where code = upper(p_code);
  return json_build_object('id', r.id, 'name', r.name, 'existing', false);
end $$;

create or replace function public.rename_player(p_code text, p_id uuid, p_name text)
returns boolean language plpgsql security definer set search_path = public
as $$
declare n text := btrim(coalesce(p_name, ''));
begin
  if length(n) < 1 or length(n) > 24 then raise exception 'Player names have 1 to 24 characters'; end if;
  if exists (select 1 from group_players where group_code = upper(p_code) and lower(name) = lower(n) and id <> p_id and not archived) then
    raise exception 'Another player already has that name';
  end if;
  update group_players set name = n where group_code = upper(p_code) and id = p_id;
  return found;
end $$;

create or replace function public.remove_player(p_code text, p_id uuid)
returns boolean language plpgsql security definer set search_path = public
as $$ begin
  update group_players set archived = true where group_code = upper(p_code) and id = p_id;
  return found;
end $$;

-- ---------- matches ----------
create or replace function public.save_match(p_code text, p_id uuid, p_played_on date, p_started timestamptz, p_ended timestamptz, p_result jsonb)
returns boolean language plpgsql security definer set search_path = public
as $$ begin
  if not _group_exists(p_code) then raise exception 'No group with that code'; end if;
  if p_result is null or jsonb_typeof(p_result) <> 'object' or pg_column_size(p_result) > 50000 then raise exception 'invalid result'; end if;
  insert into group_matches (id, group_code, played_on, started_at, ended_at, result)
       values (p_id, upper(p_code), p_played_on, p_started, p_ended, p_result)
  on conflict (group_code, id) do update
     set played_on = excluded.played_on, started_at = excluded.started_at, ended_at = excluded.ended_at,
         result = excluded.result, updated_at = now();
  update groups set updated_at = now() where code = upper(p_code);
  return true;
end $$;

create or replace function public.delete_match(p_code text, p_id uuid)
returns boolean language plpgsql security definer set search_path = public
as $$ begin
  delete from group_matches where group_code = upper(p_code) and id = p_id;
  return found;
end $$;

create or replace function public.list_matches(p_code text, p_date date)
returns json language sql stable security definer set search_path = public
as $$
  select coalesce(json_agg(json_build_object('id', id, 'played_on', played_on, 'started_at', started_at,
           'ended_at', ended_at, 'result', result) order by coalesce(ended_at, created_at)), '[]'::json)
    from group_matches where group_code = upper(p_code) and played_on = p_date
$$;

-- Days that have matches (newest first), for moving between days.
create or replace function public.list_days(p_code text)
returns json language sql stable security definer set search_path = public
as $$
  select coalesce(json_agg(json_build_object('day', played_on, 'matches', n) order by played_on desc), '[]'::json)
    from (select played_on, count(*) n from group_matches where group_code = upper(p_code)
           group by played_on order by played_on desc limit 120) d
$$;

-- Read-only summary page: uses the separate view code, so a shared link can't be used to join or edit.
create or replace function public.public_day(p_view text, p_date date)
returns json language sql stable security definer set search_path = public
as $$
  select json_build_object('name', g.name, 'date', p_date, 'matches',
           coalesce((select json_agg(json_build_object('id', m.id, 'started_at', m.started_at, 'ended_at', m.ended_at, 'result', m.result)
                                     order by coalesce(m.ended_at, m.created_at))
                       from group_matches m where m.group_code = g.code and m.played_on = p_date), '[]'::json))
    from groups g where g.view_code = upper(p_view)
$$;

do $$
declare f text;
begin
  foreach f in array array[
    'public._group_exists(text)', 'public.create_group(text)', 'public.get_group(text)',
    'public.list_players(text)', 'public.add_player(text, text)', 'public.rename_player(text, uuid, text)',
    'public.remove_player(text, uuid)', 'public.save_match(text, uuid, date, timestamptz, timestamptz, jsonb)',
    'public.delete_match(text, uuid)', 'public.list_matches(text, date)', 'public.list_days(text)',
    'public.public_day(text, date)'] loop
    execute format('revoke all on function %s from public', f);
  end loop;
  foreach f in array array[
    'public.create_group(text)', 'public.get_group(text)', 'public.list_players(text)', 'public.add_player(text, text)',
    'public.rename_player(text, uuid, text)', 'public.remove_player(text, uuid)',
    'public.save_match(text, uuid, date, timestamptz, timestamptz, jsonb)', 'public.delete_match(text, uuid)',
    'public.list_matches(text, date)', 'public.list_days(text)', 'public.public_day(text, date)'] loop
    execute format('grant execute on function %s to anon, authenticated', f);
  end loop;
end $$;
revoke all on function public._random_code(int) from public;
