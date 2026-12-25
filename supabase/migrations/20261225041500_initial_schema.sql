-- Bunchaway initial schema: trips, people, free days, places, costs.
--
-- Costs, votes and free days point at trip_members rather than at accounts, so
-- the sums still add up after somebody leaves or deletes their account.
-- Money is stored in whole cents. Bunchaway records who owes what; it never moves money.

create schema if not exists private;
grant usage on schema private to authenticated;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'Traveler' check (char_length(btrim(display_name)) between 1 and 40),
  created_at   timestamptz not null default now()
);

create table public.trips (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(btrim(name)) between 1 and 40),
  cover       text not null default 'beach' check (cover in
                ('beach','city','mountains','island','snow','camping','road_trip','lake','desert','countryside')),
  nights      integer not null default 3 check (nights between 1 and 30),
  currency    text not null default 'USD' check (currency ~ '^[A-Z]{3}$'),
  invite_code text not null unique,
  start_date  date,   -- final dates, set by the organizer
  place_id    uuid,   -- final place, set by the organizer
  created_at  timestamptz not null default now()
);

create table public.trip_members (
  id        uuid primary key default gen_random_uuid(),
  trip_id   uuid not null references public.trips (id) on delete cascade,
  user_id   uuid references public.profiles (id) on delete set null,
  name      text not null,
  role      text not null default 'member' check (role in ('organizer', 'member')),
  joined_at timestamptz not null default now(),
  left_at   timestamptz,
  removed   boolean not null default false,   -- taken out by the organizer, so the code no longer works for them
  unique (trip_id, user_id),
  unique (id, trip_id)
);
create index trip_members_user_idx on public.trip_members (user_id);
create unique index trip_one_organizer_idx on public.trip_members (trip_id) where role = 'organizer';

create table public.free_days (
  trip_id   uuid not null,
  member_id uuid not null,
  day       date not null,
  primary key (member_id, day),
  foreign key (member_id, trip_id) references public.trip_members (id, trip_id) on delete cascade
);
create index free_days_trip_idx on public.free_days (trip_id, day);

create table public.places (
  id           uuid primary key default gen_random_uuid(),
  trip_id      uuid not null references public.trips (id) on delete cascade,
  name         text not null check (char_length(btrim(name)) between 1 and 60),
  suggested_by uuid not null,
  created_at   timestamptz not null default now(),
  unique (id, trip_id),
  foreign key (suggested_by, trip_id) references public.trip_members (id, trip_id) on delete cascade
);
create index places_trip_idx on public.places (trip_id);
create index places_suggested_by_idx on public.places (suggested_by, trip_id);

alter table public.trips add constraint trips_place_fk
  foreign key (place_id, id) references public.places (id, trip_id) on delete set null (place_id);
create index trips_place_idx on public.trips (place_id, id);

create table public.place_votes (
  trip_id   uuid not null,
  place_id  uuid not null,
  member_id uuid not null,
  primary key (place_id, member_id),
  foreign key (place_id, trip_id)  references public.places (id, trip_id) on delete cascade,
  foreign key (member_id, trip_id) references public.trip_members (id, trip_id) on delete cascade
);
create index place_votes_trip_idx on public.place_votes (trip_id);
create index place_votes_member_idx on public.place_votes (member_id, trip_id);

create table public.costs (
  id           uuid primary key default gen_random_uuid(),
  trip_id      uuid not null references public.trips (id) on delete cascade,
  what         text not null check (char_length(btrim(what)) between 1 and 60),
  amount_cents bigint not null check (amount_cents between 1 and 99999999),
  paid_by      uuid not null,
  added_by     uuid not null,
  created_at   timestamptz not null default now(),
  unique (id, trip_id),
  foreign key (paid_by, trip_id)  references public.trip_members (id, trip_id) on delete cascade,
  foreign key (added_by, trip_id) references public.trip_members (id, trip_id) on delete cascade
);
create index costs_trip_idx on public.costs (trip_id, created_at desc);
create index costs_paid_by_idx on public.costs (paid_by, trip_id);
create index costs_added_by_idx on public.costs (added_by, trip_id);

create table public.cost_shares (
  trip_id     uuid not null,
  cost_id     uuid not null,
  member_id   uuid not null,
  share_cents bigint not null check (share_cents >= 0),
  primary key (cost_id, member_id),
  foreign key (cost_id, trip_id)   references public.costs (id, trip_id) on delete cascade,
  foreign key (member_id, trip_id) references public.trip_members (id, trip_id) on delete cascade
);
create index cost_shares_trip_idx on public.cost_shares (trip_id);
create index cost_shares_member_idx on public.cost_shares (member_id, trip_id);

create table public.payments (
  id           uuid primary key default gen_random_uuid(),
  trip_id      uuid not null references public.trips (id) on delete cascade,
  from_member  uuid not null,
  to_member    uuid not null,
  amount_cents bigint not null check (amount_cents between 1 and 9999999999),
  recorded_by  uuid not null,
  created_at   timestamptz not null default now(),
  check (from_member <> to_member),
  foreign key (from_member, trip_id) references public.trip_members (id, trip_id) on delete cascade,
  foreign key (to_member, trip_id)   references public.trip_members (id, trip_id) on delete cascade,
  foreign key (recorded_by, trip_id) references public.trip_members (id, trip_id) on delete cascade
);
create index payments_trip_idx on public.payments (trip_id);
create index payments_from_idx on public.payments (from_member, trip_id);
create index payments_to_idx on public.payments (to_member, trip_id);
create index payments_recorded_by_idx on public.payments (recorded_by, trip_id);

create table public.devices (
  token      text primary key,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  platform   text not null check (platform in ('ios', 'android')),
  updated_at timestamptz not null default now()
);
create index devices_user_idx on public.devices (user_id);

create table public.blocks (
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, blocked_id),
  check (user_id <> blocked_id)
);
create index blocks_blocked_idx on public.blocks (blocked_id);

create table public.reports (
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid default auth.uid() references public.profiles (id) on delete set null,
  reported_id uuid references public.profiles (id) on delete set null,
  trip_id     uuid references public.trips (id) on delete set null,
  reason      text check (char_length(reason) <= 1000),
  created_at  timestamptz not null default now()
);
create index reports_reporter_idx on public.reports (reporter_id);
create index reports_reported_idx on public.reports (reported_id);
create index reports_trip_idx on public.reports (trip_id);

-- ---------------------------------------------------------------------------
-- Helpers. They live in "private", which the API does not expose, and run with
-- definer rights so that security rules can use them without recursion.
-- ---------------------------------------------------------------------------

-- The caller's own active membership of a trip, or null
create function private.my_member(t uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select id from public.trip_members
  where trip_id = t and user_id = (select auth.uid()) and left_at is null;
$$;

create function private.is_member(t uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.my_member(t) is not null;
$$;

create function private.is_organizer(t uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.trip_members
    where trip_id = t and user_id = (select auth.uid()) and left_at is null and role = 'organizer');
$$;

create function private.shares_trip_with(other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.trip_members me
    join public.trip_members them on them.trip_id = me.trip_id
    where me.user_id = (select auth.uid()) and me.left_at is null and them.user_id = other);
$$;

-- 6 characters without look-alikes (no 0/O, 1/I/L), from a secure random source
create function private.new_invite_code() returns text
language plpgsql volatile security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  code text;
begin
  loop
    select string_agg(substr(alphabet, 1 + (('x' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 7))::bit(28)::int % 31), 1), '')
      into code from generate_series(1, 6);
    exit when not exists (select 1 from public.trips where invite_code = code);
  end loop;
  return code;
end;
$$;

create function private.on_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(nullif(left(btrim(new.raw_user_meta_data ->> 'full_name'), 40), ''), 'Traveler'));
  return new;
end;
$$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.on_new_user();

-- Keep the name shown in trips in step with the profile
create function private.on_profile_renamed() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.trip_members set name = new.display_name where user_id = new.id;
  return new;
end;
$$;
create trigger on_profile_renamed after update of display_name on public.profiles
  for each row when (old.display_name is distinct from new.display_name)
  execute function private.on_profile_renamed();

-- A deleted account leaves an anonymous member behind, so balances still add up
create function private.on_member_changing() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.user_id is null and old.user_id is not null then
    new.name := 'Former member';
    new.left_at := coalesce(new.left_at, now());
  end if;
  if new.left_at is not null then new.role := 'member'; end if;
  return new;
end;
$$;
create trigger on_member_changing before update on public.trip_members
  for each row execute function private.on_member_changing();

-- When someone goes, their votes and free days go too. If the organizer goes, the
-- longest-standing member takes over, and a trip with nobody left is deleted.
create function private.on_member_left() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  heir uuid;
begin
  delete from public.free_days where member_id = new.id;
  delete from public.place_votes where member_id = new.id;
  if old.role = 'organizer' then
    select id into heir from public.trip_members
      where trip_id = new.trip_id and left_at is null order by joined_at, id limit 1;
    if heir is null then
      delete from public.trips where id = new.trip_id;
    else
      update public.trip_members set role = 'organizer' where id = heir;
    end if;
  end if;
  return null;
end;
$$;
create trigger on_member_left after update on public.trip_members
  for each row when (old.left_at is null and new.left_at is not null)
  execute function private.on_member_left();

-- ---------------------------------------------------------------------------
-- Security rules
-- ---------------------------------------------------------------------------

alter table public.profiles     enable row level security;
alter table public.trips        enable row level security;
alter table public.trip_members enable row level security;
alter table public.free_days    enable row level security;
alter table public.places       enable row level security;
alter table public.place_votes  enable row level security;
alter table public.costs        enable row level security;
alter table public.cost_shares  enable row level security;
alter table public.payments     enable row level security;
alter table public.devices      enable row level security;
alter table public.blocks       enable row level security;
alter table public.reports      enable row level security;

-- Nobody can do anything without signing in, and signed-in people only what is listed here
revoke all on all tables in schema public from anon, authenticated;
grant select on public.profiles, public.trips, public.trip_members, public.free_days, public.places,
  public.place_votes, public.costs, public.cost_shares, public.payments, public.devices, public.blocks to authenticated;
grant update (display_name) on public.profiles to authenticated;
grant update (name, cover, nights, start_date, place_id) on public.trips to authenticated;
grant delete on public.trips, public.free_days, public.places, public.place_votes, public.costs,
  public.payments, public.devices, public.blocks to authenticated;
grant insert (trip_id, member_id, day) on public.free_days to authenticated;
grant insert (trip_id, place_id, member_id) on public.place_votes to authenticated;
grant insert (trip_id, from_member, to_member, amount_cents, recorded_by) on public.payments to authenticated;
grant insert (blocked_id) on public.blocks to authenticated;
grant insert (reported_id, trip_id, reason) on public.reports to authenticated;

create policy profiles_read on public.profiles for select to authenticated
  using (id = (select auth.uid()) or private.shares_trip_with(id));
create policy profiles_edit on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Only the organizer can change a trip, which includes its final dates and place
create policy trips_read on public.trips for select to authenticated using (private.is_member(id));
create policy trips_edit on public.trips for update to authenticated
  using (private.is_organizer(id)) with check (private.is_organizer(id));
create policy trips_delete on public.trips for delete to authenticated using (private.is_organizer(id));

create policy members_read on public.trip_members for select to authenticated using (private.is_member(trip_id));

create policy free_days_read on public.free_days for select to authenticated using (private.is_member(trip_id));
create policy free_days_add on public.free_days for insert to authenticated
  with check (member_id = private.my_member(trip_id));
create policy free_days_remove on public.free_days for delete to authenticated
  using (member_id = private.my_member(trip_id));

create policy places_read on public.places for select to authenticated using (private.is_member(trip_id));
create policy places_remove on public.places for delete to authenticated
  using (suggested_by = private.my_member(trip_id) or private.is_organizer(trip_id));

create policy votes_read on public.place_votes for select to authenticated using (private.is_member(trip_id));
create policy votes_add on public.place_votes for insert to authenticated
  with check (member_id = private.my_member(trip_id));
create policy votes_remove on public.place_votes for delete to authenticated
  using (member_id = private.my_member(trip_id));

create policy costs_read on public.costs for select to authenticated using (private.is_member(trip_id));
create policy costs_remove on public.costs for delete to authenticated
  using (private.my_member(trip_id) in (added_by, paid_by) or private.is_organizer(trip_id));
create policy shares_read on public.cost_shares for select to authenticated using (private.is_member(trip_id));

create policy payments_read on public.payments for select to authenticated using (private.is_member(trip_id));
create policy payments_add on public.payments for insert to authenticated
  with check (recorded_by = private.my_member(trip_id));
create policy payments_remove on public.payments for delete to authenticated
  using (private.my_member(trip_id) in (recorded_by, from_member, to_member) or private.is_organizer(trip_id));

create policy devices_read on public.devices for select to authenticated using (user_id = (select auth.uid()));
create policy devices_remove on public.devices for delete to authenticated using (user_id = (select auth.uid()));

create policy blocks_read on public.blocks for select to authenticated using (user_id = (select auth.uid()));
create policy blocks_add on public.blocks for insert to authenticated with check (user_id = (select auth.uid()));
create policy blocks_remove on public.blocks for delete to authenticated using (user_id = (select auth.uid()));

-- Reports can be sent but not read back. We read them in the Supabase dashboard.
create policy reports_add on public.reports for insert to authenticated
  with check (reporter_id = (select auth.uid()) and private.shares_trip_with(reported_id));

-- ---------------------------------------------------------------------------
-- Functions the apps call
-- ---------------------------------------------------------------------------

create function public.create_trip(p_name text, p_cover text default 'beach', p_nights integer default 3)
returns public.trips
language plpgsql security definer set search_path = '' as $$
declare
  t public.trips;
begin
  if (select auth.uid()) is null then raise exception 'not_signed_in'; end if;
  insert into public.trips (name, cover, nights, invite_code)
    values (btrim(p_name), p_cover, p_nights, private.new_invite_code()) returning * into t;
  insert into public.trip_members (trip_id, user_id, name, role)
    select t.id, id, display_name, 'organizer' from public.profiles where id = (select auth.uid());
  return t;
end;
$$;

-- What someone sees after typing a code, before they join
create function public.preview_trip(p_code text)
returns table (name text, cover text, nights integer, member_names text[])
language sql stable security definer set search_path = '' as $$
  select t.name, t.cover, t.nights,
    (select array_agg(m.name order by m.joined_at, m.id) from public.trip_members m
      where m.trip_id = t.id and m.left_at is null)
  from public.trips t
  where t.invite_code = upper(btrim(p_code)) and (select auth.uid()) is not null;
$$;

create function public.join_trip(p_code text) returns public.trips
language plpgsql security definer set search_path = '' as $$
declare
  t public.trips;
  me uuid := (select auth.uid());
begin
  if me is null then raise exception 'not_signed_in'; end if;
  select * into t from public.trips where invite_code = upper(btrim(p_code)) for update;
  if not found
    or exists (select 1 from public.trip_members where trip_id = t.id and user_id = me and removed)
    or exists (select 1 from public.trip_members m join public.blocks b on b.user_id = m.user_id
               where m.trip_id = t.id and m.role = 'organizer' and b.blocked_id = me)
  then raise exception 'invalid_code'; end if;
  if exists (select 1 from public.trip_members where trip_id = t.id and user_id = me and left_at is null) then
    return t;
  end if;
  if (select count(*) from public.trip_members where trip_id = t.id and left_at is null) >= 50 then
    raise exception 'trip_full';
  end if;
  insert into public.trip_members (trip_id, user_id, name)
    select t.id, id, display_name from public.profiles where id = me
    on conflict (trip_id, user_id) do update set left_at = null, joined_at = now();
  return t;
end;
$$;

create function public.leave_trip(p_trip uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.trip_members set left_at = now() where id = private.my_member(p_trip);
  if not found then raise exception 'not_a_member'; end if;
end;
$$;

create function public.remove_member(p_member uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.trip_members set left_at = now(), removed = true
    where id = p_member and left_at is null and private.is_organizer(trip_id) and role <> 'organizer';
  if not found then raise exception 'not_allowed'; end if;
end;
$$;

create function public.reset_invite_code(p_trip uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  code text;
begin
  if not private.is_organizer(p_trip) then raise exception 'not_allowed'; end if;
  update public.trips set invite_code = private.new_invite_code() where id = p_trip returning invite_code into code;
  return code;
end;
$$;

-- Suggest a place. The person who suggests it votes for it too.
create function public.add_place(p_trip uuid, p_name text) returns public.places
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.my_member(p_trip);
  p public.places;
begin
  if me is null then raise exception 'not_a_member'; end if;
  if (select count(*) from public.places where trip_id = p_trip) >= 50 then raise exception 'too_many_places'; end if;
  insert into public.places (trip_id, name, suggested_by) values (p_trip, btrim(p_name), me) returning * into p;
  insert into public.place_votes (trip_id, place_id, member_id) values (p_trip, p.id, me);
  return p;
end;
$$;

-- Add a cost split evenly. Leftover cents go to the first people in the list, one each.
create function public.add_cost(p_trip uuid, p_what text, p_amount_cents bigint, p_paid_by uuid, p_split uuid[])
returns public.costs
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.my_member(p_trip);
  people uuid[];
  n integer;
  c public.costs;
begin
  if me is null then raise exception 'not_a_member'; end if;
  select array_agg(id order by first_at) into people
    from (select id, min(ord) as first_at from unnest(p_split) with ordinality as s (id, ord) group by id) d;
  n := coalesce(array_length(people, 1), 0);
  if n = 0 then raise exception 'nobody_to_split'; end if;
  if (select count(*) from public.trip_members
      where trip_id = p_trip and left_at is null and id = any (people)) <> n
    or not exists (select 1 from public.trip_members where trip_id = p_trip and left_at is null and id = p_paid_by)
  then raise exception 'not_in_trip'; end if;
  insert into public.costs (trip_id, what, amount_cents, paid_by, added_by)
    values (p_trip, btrim(p_what), p_amount_cents, p_paid_by, me) returning * into c;
  insert into public.cost_shares (trip_id, cost_id, member_id, share_cents)
    select p_trip, c.id, s.id, p_amount_cents / n + (case when s.ord <= p_amount_cents % n then 1 else 0 end)
    from unnest(people) with ordinality as s (id, ord);
  return c;
end;
$$;

-- What each person is owed (above zero) or owes (below zero). Always adds up to zero.
-- People who left stay in the list until they are square.
create function public.trip_balances(p_trip uuid)
returns table (member_id uuid, name text, net_cents bigint)
language sql stable security definer set search_path = '' as $$
  with net as (
    select m.id, m.name, m.left_at, m.joined_at,
        coalesce((select sum(amount_cents) from public.costs where paid_by = m.id), 0)
      - coalesce((select sum(share_cents) from public.cost_shares s where s.member_id = m.id), 0)
      + coalesce((select sum(amount_cents) from public.payments where from_member = m.id), 0)
      - coalesce((select sum(amount_cents) from public.payments where to_member = m.id), 0) as cents
    from public.trip_members m
    where m.trip_id = p_trip and private.is_member(p_trip)
  )
  select id, net.name, cents::bigint from net
  where left_at is null or cents <> 0 order by joined_at, id;
$$;

-- A short list of payments that makes everyone square
create function public.trip_settlements(p_trip uuid)
returns table (from_member uuid, to_member uuid, amount_cents bigint)
language plpgsql stable security definer set search_path = '' as $$
declare
  ids uuid[];
  net bigint[];
  lo integer;
  hi integer;
begin
  select array_agg(b.member_id order by b.member_id), array_agg(b.net_cents order by b.member_id)
    into ids, net from public.trip_balances(p_trip) b;
  loop
    select i into lo from generate_subscripts(net, 1) i order by net[i], i limit 1;
    select i into hi from generate_subscripts(net, 1) i order by net[i] desc, i limit 1;
    exit when lo is null or net[lo] >= 0 or net[hi] <= 0;
    from_member := ids[lo];
    to_member := ids[hi];
    amount_cents := least(-net[lo], net[hi]);
    net[lo] := net[lo] + amount_cents;
    net[hi] := net[hi] - amount_cents;
    return next;
  end loop;
end;
$$;

-- The date ranges that suit the most people for the whole stay, best first, then earliest
create function public.trip_best_dates(p_trip uuid)
returns table (start_date date, end_date date, free_members uuid[])
language sql stable security definer set search_path = '' as $$
  with t as (select id, nights from public.trips where id = p_trip and private.is_member(p_trip)),
  runs as (
    select f.member_id, f.day,
      count(*) over (partition by f.member_id order by f.day
        range between current row and (select make_interval(days => nights) from t) following) as days_free, t.nights
    from public.free_days f join t on t.id = f.trip_id
    where f.day >= current_date
  )
  select day, day + max(nights), array_agg(member_id order by member_id)
  from runs where days_free = nights + 1
  group by day order by count(*) desc, day limit 5;
$$;

create function public.register_device(p_token text, p_platform text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then raise exception 'not_signed_in'; end if;
  insert into public.devices (token, user_id, platform) values (p_token, (select auth.uid()), p_platform)
    on conflict (token) do update set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end;
$$;

revoke execute on all functions in schema public from public, anon, authenticated;
revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function private.my_member(uuid), private.is_member(uuid), private.is_organizer(uuid),
  private.shares_trip_with(uuid) to authenticated;
grant execute on function public.create_trip(text, text, integer), public.preview_trip(text), public.join_trip(text),
  public.leave_trip(uuid), public.remove_member(uuid), public.reset_invite_code(uuid), public.add_place(uuid, text),
  public.add_cost(uuid, text, bigint, uuid, uuid[]), public.trip_balances(uuid), public.trip_settlements(uuid),
  public.trip_best_dates(uuid), public.register_device(text, text) to authenticated;

-- Live updates while friends plan together. The security rules above still apply.
alter publication supabase_realtime add table public.trips, public.trip_members, public.free_days,
  public.places, public.place_votes, public.costs, public.payments;
