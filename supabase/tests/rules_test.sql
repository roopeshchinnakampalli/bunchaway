-- Checks the trip rules as five real sign-ins would meet them. Everything is rolled back.
-- Each check raises an error if it fails.
begin;
create function pg_temp.act(who int) returns void language sql as $$
  select set_config('request.jwt.claims', case when who = 0 then '' else
    json_build_object('sub', '00000000-0000-4000-8000-00000000000' || who, 'role', 'authenticated')::text end, true) $$;
create function pg_temp.ok(good boolean, what text) returns void language plpgsql as $$
  begin if good is not true then raise exception 'FAILED: %', what; end if; raise notice 'ok  %', what; end $$;
-- Passes when the statement is refused, or touches no rows
create function pg_temp.refused(q text, what text) returns void language plpgsql as $$
  declare n int;
  begin
    begin execute q; get diagnostics n = row_count;
    exception when others then raise notice 'ok  % (%)', what, sqlerrm; return; end;
    perform pg_temp.ok(n = 0, what);
  end $$;
create temp table ids (k text primary key, v uuid);
grant all on ids to authenticated;
create function pg_temp.id(key text) returns uuid language sql as $$ select v from ids where k = key $$;

insert into auth.users (id, raw_user_meta_data) select ('00000000-0000-4000-8000-00000000000' || i)::uuid,
  json_build_object('full_name', (array['Ana','Maya','Dev','Mia','Stranger'])[i])::jsonb from generate_series(1, 5) i;
set local role authenticated;

select pg_temp.act(1);
insert into ids select 'trip', id from public.create_trip('Spring getaway', 'countryside', 3);
select pg_temp.ok((select invite_code ~ '^[A-HJ-KM-NP-Z2-9]{6}$' from public.trips), 'invite code is 6 clear characters');
create temp table code as select invite_code c from public.trips;
grant select on code to authenticated;
insert into ids select 'ana', id from public.trip_members;

select pg_temp.act(5);
select pg_temp.ok((select count(*) = 0 from public.trips), 'a stranger cannot see the trip');
select pg_temp.ok((select member_names = array['Ana'] from public.preview_trip((select lower(c) from code))), 'a code previews the trip, in any case');
select pg_temp.refused($q$ select public.join_trip('ZZZZZZ') $q$, 'a wrong code is refused');
select pg_temp.act(2); select public.join_trip((select c from code));
select public.join_trip((select c from code));
select pg_temp.act(3); select public.join_trip((select c from code));
select pg_temp.act(4); select public.join_trip((select c from code));
select pg_temp.ok((select count(*) = 4 from public.trip_members), 'joining twice adds one person');
insert into ids select lower(name), id from public.trip_members on conflict do nothing;

-- Only the organizer decides
select pg_temp.act(2);
insert into ids select 'acadia', id from public.add_place(pg_temp.id('trip'), 'Acadia');
select pg_temp.refused($q$ update public.trips set start_date = '2030-04-15' $q$, 'a member cannot set the dates');
select pg_temp.refused($q$ update public.trips set place_id = pg_temp.id('acadia') $q$, 'a member cannot set the place');
select pg_temp.refused($q$ delete from public.trips $q$, 'a member cannot delete the trip');
select pg_temp.refused($q$ update public.trip_members set role = 'organizer' where id = pg_temp.id('maya') $q$, 'a member cannot make themselves organizer');
select pg_temp.refused($q$ select public.remove_member(pg_temp.id('dev')) $q$, 'a member cannot remove people');
select pg_temp.act(1);
update public.trips set start_date = '2030-04-15', place_id = pg_temp.id('acadia');
select pg_temp.ok((select start_date = '2030-04-15' and place_id is not null from public.trips), 'the organizer sets dates and place');
select pg_temp.refused($q$ update public.trips set invite_code = 'AAAAAA' $q$, 'nobody can choose their own invite code');

-- Votes and free days belong to the person
insert into public.place_votes values (pg_temp.id('trip'), pg_temp.id('acadia'), pg_temp.id('ana'));
select pg_temp.refused($q$ insert into public.place_votes values (pg_temp.id('trip'), pg_temp.id('acadia'), pg_temp.id('dev')) $q$, 'you cannot vote for someone else');
select pg_temp.refused($q$ insert into public.free_days values (pg_temp.id('trip'), pg_temp.id('dev'), '2030-04-15') $q$, 'you cannot mark days for someone else');
insert into public.free_days select pg_temp.id('trip'), pg_temp.id('ana'), d::date from generate_series('2030-04-16'::date, '2030-04-19', '1 day') d;
select pg_temp.act(2);
insert into public.free_days select pg_temp.id('trip'), pg_temp.id('maya'), d::date from generate_series('2030-04-15'::date, '2030-04-20', '1 day') d;
select pg_temp.act(3);
insert into public.free_days select pg_temp.id('trip'), pg_temp.id('dev'), d::date from generate_series('2030-04-15'::date, '2030-04-18', '1 day') d;
select pg_temp.ok((select start_date = '2030-04-15' and end_date = '2030-04-18' and array_length(free_members, 1) = 2
  from public.trip_best_dates(pg_temp.id('trip')) limit 1), 'best dates: most people for the whole stay, earliest first');
select pg_temp.ok((select count(*) = 3 from public.trip_best_dates(pg_temp.id('trip'))), 'best dates lists only full stays');

-- Costs
select public.add_cost(pg_temp.id('trip'), 'Dinner', 10000, pg_temp.id('dev'), array[pg_temp.id('ana'), pg_temp.id('maya'), pg_temp.id('dev')]);
select pg_temp.ok((select array_agg(share_cents order by share_cents desc) = array[3334, 3333, 3333]::bigint[] from public.cost_shares), 'uneven cents are shared out, none lost');
select public.add_cost(pg_temp.id('trip'), 'Van', 25001, pg_temp.id('maya'), array[pg_temp.id('ana'), pg_temp.id('maya'), pg_temp.id('dev'), pg_temp.id('mia')]);
select pg_temp.ok((select sum(net_cents) = 0 from public.trip_balances(pg_temp.id('trip'))), 'balances add up to zero');
select pg_temp.refused($q$ insert into public.costs (trip_id, what, amount_cents, paid_by, added_by) values (pg_temp.id('trip'), 'x', 5, pg_temp.id('dev'), pg_temp.id('dev')) $q$, 'costs cannot skip the split');
select pg_temp.refused($q$ select public.add_cost(pg_temp.id('trip'), 'x', 0, pg_temp.id('dev'), array[pg_temp.id('dev')]) $q$, 'a cost of zero is refused');
select pg_temp.act(5);
select pg_temp.ok((select count(*) = 0 from public.costs) and (select count(*) = 0 from public.trip_balances(pg_temp.id('trip')))
  and (select count(*) = 0 from public.trip_settlements(pg_temp.id('trip'))) and (select count(*) = 1 from public.profiles), 'a stranger sees no costs, balances or people');
select pg_temp.refused($q$ select public.add_cost(pg_temp.id('trip'), 'x', 5, pg_temp.id('dev'), array[pg_temp.id('dev')]) $q$, 'a stranger cannot add a cost');

-- Leaving keeps the money right
select pg_temp.act(4);
select public.leave_trip(pg_temp.id('trip'));
select pg_temp.ok((select count(*) = 0 from public.trips), 'you lose access once you leave');
select pg_temp.act(1);
select pg_temp.ok((select net_cents = -6250 from public.trip_balances(pg_temp.id('trip')) where name = 'Mia'), 'someone who left still owes their share');
insert into public.payments (trip_id, from_member, to_member, amount_cents, recorded_by)
  select pg_temp.id('trip'), from_member, to_member, amount_cents, pg_temp.id('ana') from public.trip_settlements(pg_temp.id('trip'));
select pg_temp.ok((select bool_and(net_cents = 0) from public.trip_balances(pg_temp.id('trip')))
  and (select count(*) = 0 from public.trip_settlements(pg_temp.id('trip'))), 'the suggested payments make everyone square');

-- Remove, block, report
insert into public.reports (reported_id, trip_id, reason) values ('00000000-0000-4000-8000-000000000003', pg_temp.id('trip'), 'test');
select pg_temp.refused($q$ select * from public.reports $q$, 'reports cannot be read back');
select public.remove_member(pg_temp.id('dev'));
insert into public.blocks (blocked_id) values ('00000000-0000-4000-8000-000000000004');
select pg_temp.act(3); select pg_temp.refused(format($q$ select public.join_trip(%L) $q$, (select c from code)), 'a removed person cannot rejoin');
select pg_temp.act(4); select pg_temp.refused(format($q$ select public.join_trip(%L) $q$, (select c from code)), 'a blocked person cannot rejoin');

-- Deleting an account
reset role;
set local role authenticated; select pg_temp.act(1); select public.delete_my_account(); reset role;
select pg_temp.ok((select count(*) = 4 from auth.users) and (select count(*) = 4 from public.profiles), 'deleting an account removes only your own');
select pg_temp.ok((select name = 'Former member' and left_at is not null and role = 'member' from public.trip_members where id = pg_temp.id('ana')), 'a deleted account becomes an anonymous former member');
select pg_temp.ok((select role = 'organizer' from public.trip_members where id = pg_temp.id('maya')), 'the longest-standing member becomes organizer');
set local role authenticated; select pg_temp.act(2); select public.delete_my_account(); reset role;
select pg_temp.ok((select count(*) = 0 from public.trips) and (select count(*) = 0 from public.costs), 'a trip with nobody left is deleted');

-- Signed out
select pg_temp.act(0); set local role anon;
select pg_temp.refused($q$ select * from public.trips $q$, 'signed out: no trips');
select pg_temp.refused($q$ select * from public.preview_trip('AAAAAA') $q$, 'signed out: no previews');
select pg_temp.refused($q$ select public.delete_my_account() $q$, 'signed out: no account deletion');
rollback;
