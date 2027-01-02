-- Who can read and change what: checks for S1-2, written from the brief before the rules existed.
--
-- People: Ann owns business A and Walt works there. Bob owns business B. Cara owns business C, which is empty.
-- Nora is signed in but has no business. A visitor is signed out. The server uses the service_role key.
--
-- Every statement is tried as a person and then undone, so no test depends on another.
-- Every refused statement is also tried with full access, where it must change something.
-- That way it can't pass because of a typo or because a constraint stopped it.
--
-- In statements, [a.client] stands for the id of business A's client. In templates, x is the
-- business that owns the row and y is the business it would move to.

begin;
create extension if not exists pgtap with schema extensions;
select plan(180);
set constraints all immediate;

-- --------------------------------------------------------------------------
-- Helpers
-- --------------------------------------------------------------------------

-- Swaps [a.client] and the like for ids.
create function pg_temp.fill(template text, x text default 'a', y text default 'b') returns text language plpgsql as $$
declare
  filled text := replace(replace(template, '[x.', '[' || x || '.'), '[y.', '[' || y || '.');
  token text;
begin
  for token in select distinct m[1] from regexp_matches(filled, '\[([a-z]\.[a-z_]+)\]', 'g') as m loop
    filled := replace(filled, '[' || token || ']', quote_literal(md5(token)::uuid));
  end loop;
  return filled;
end $$;

create function pg_temp.set_up(statement text) returns void language plpgsql as $$
begin
  execute pg_temp.fill(statement);
end $$;

create function pg_temp.become(person text) returns void language plpgsql as $$
declare
  user_token text := case person when 'Ann' then '[a.owner]' when 'Walt' then '[a.worker]' when 'Bob' then '[b.owner]'
    when 'Cara' then '[c.owner]' when 'Nora' then '[n.user]' end;
  role_name text := case when user_token is not null then 'authenticated' when person = 'visitor' then 'anon'
    when person = 'server' then 'service_role' end;
begin
  if person = 'full access' then return; end if;
  if role_name is null then raise exception 'Unknown person %', person; end if;
  perform set_config('request.jwt.claims', jsonb_strip_nulls(jsonb_build_object(
    'sub', trim(both '''' from pg_temp.fill(user_token)), 'role', role_name))::text, true);
  execute format('set local role %I', role_name);
end $$;

-- One entry per table. "pick" chooses a row that nothing else points at, so deleting or moving it is valid.
-- "edit" and "move" mention no existing column: PostgreSQL then skips the read rules, so the edit rules must hold alone.
create temporary table cases (
  name text primary key, one text not null, many text not null,
  add_row text not null, edit text not null, pick text not null, pick_delete text not null, move text,
  can_add boolean not null, can_edit boolean not null, can_delete boolean not null
);

-- All the data, or one part of it: a business ('a', 'b', 'c'), or 'locked' for sent and approved versions and their lines.
create function pg_temp.fingerprint(part text) returns text language plpgsql as $$
declare
  t record;
  piece text;
  result text := '';
  locked constant text := '(select id from public.quote_versions where sent_at is not null or approved_at is not null)';
begin
  for t in select c.relname::text as name from pg_class c
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
      and (part = 'everything' or c.relname in (select cases.name from cases))
    order by 1
  loop
    continue when part = 'locked' and t.name not in ('quote_versions', 'quote_lines');
    execute format('select md5(string_agg(r::text, ''|'' order by r::text)) from public.%I r where ', t.name)
      || case part when 'everything' then 'true'
        when 'locked' then case t.name when 'quote_lines' then 'quote_version_id' else 'id' end || ' in ' || locked
        else case t.name when 'businesses' then 'id' else 'business_id' end || ' = ' || pg_temp.fill('[x.business]', part) end
      into piece;
    result := result || t.name || ':' || coalesce(piece, 'empty') || ' ';
  end loop;
  return result;
end $$;

-- Tries a statement as a person, looks at the data with full access, then undoes it. Says one of:
-- 'refused' (42501), 'error <code>', 'changed nothing', 'changed <n>', or 'changed protected rows'.
create function pg_temp.attempt(person text, statement text, protected text default null) returns text language plpgsql as $$
declare
  before_all text := pg_temp.fingerprint('everything');
  before_protected text := case when protected is not null then pg_temp.fingerprint(protected) end;
  affected bigint;
  outcome text;
begin
  begin
    perform pg_temp.become(person);
    execute statement;
    get diagnostics affected = row_count;
    reset role;
    outcome := case
      when protected is not null and pg_temp.fingerprint(protected) is distinct from before_protected then 'changed protected rows'
      when pg_temp.fingerprint('everything') = before_all then 'changed nothing'
      else 'changed ' || affected end;
    raise exception using errcode = 'ZZ001', message = 'undo';
  exception
    when sqlstate 'ZZ001' then null;
    when insufficient_privilege then outcome := 'refused';
    when others then outcome := 'error ' || sqlstate || ' ' || sqlerrm;
  end;
  return outcome;
end $$;

-- Runs a statement as a person, then answers a question with full access (or as that person), then undoes it.
create function pg_temp.answer_after(person text, statement text, question text, asked_by text default 'full access')
returns text language plpgsql as $$
declare
  answer text;
begin
  begin
    perform pg_temp.become(person);
    execute statement;
    reset role;
    perform pg_temp.become(asked_by);
    execute question into answer;
    raise exception using errcode = 'ZZ001', message = 'undo';
  exception
    when sqlstate 'ZZ001' then null;
    when others then answer := 'error ' || sqlstate;
  end;
  return answer;
end $$;

-- What is wrong with a refusal, or null if it is right. Strict means it must raise 42501, not skip the row silently.
create function pg_temp.refusal_problem(person text, statement text, strict boolean) returns text language plpgsql as $$
declare
  outcome text := pg_temp.attempt(person, statement);
  control text := pg_temp.attempt('full access', statement);
begin
  if control !~ '^changed [1-9]' then return 'the statement fails even with full access: ' || control; end if;
  if outcome = 'refused' or (outcome = 'changed nothing' and not strict) then return null; end if;
  return person || ': ' || outcome;
end $$;

-- For adding a row, or an edit whose new row breaks a rule.
create function pg_temp.is_refused(person text, statement text, test_name text) returns text language sql as $$
  select is(pg_temp.refusal_problem(person, pg_temp.fill(statement), true), null, test_name);
$$;

-- For editing or deleting a row the person can't touch: an error and a silent skip are both fine.
create function pg_temp.is_left_alone(person text, statement text, test_name text) returns text language sql as $$
  select is(pg_temp.refusal_problem(person, pg_temp.fill(statement), false), null, test_name);
$$;

create function pg_temp.is_allowed(person text, statement text, test_name text) returns text language sql as $$
  select is(pg_temp.attempt(person, pg_temp.fill(statement)), 'changed 1', test_name);
$$;

-- The rows a person sees in a table.
create function pg_temp.seen_by(person text, table_name text) returns text language plpgsql as $$
declare
  seen text;
begin
  begin
    perform pg_temp.become(person);
    execute format('select coalesce(string_agg(r::text, chr(10) order by r::text), ''nothing'') from public.%I r', table_name) into seen;
    raise exception using errcode = 'ZZ001', message = 'undo';
  exception
    when sqlstate 'ZZ001' then null;
    when insufficient_privilege then seen := 'nothing';
    when others then seen := 'error ' || sqlstate;
  end;
  return seen;
end $$;

-- The rows a member should see: everything in their business, but only their own membership.
create function pg_temp.should_see(business text, user_token text, table_name text) returns text language plpgsql as $$
declare
  expected text;
begin
  execute format('select string_agg(r::text, chr(10) order by r::text) from public.%I r where ', table_name)
    || pg_temp.fill(case table_name when 'businesses' then 'id = [x.business]' when 'memberships' then 'user_id = ' || user_token
      else 'business_id = [x.business]' end, business) into expected;
  return coalesce(expected, 'the test data has no row here');
end $$;

-- --------------------------------------------------------------------------
-- Two full businesses, an empty one, and a user with none
-- --------------------------------------------------------------------------

select pg_temp.set_up($$
  insert into auth.users (id, email) values ([a.owner], 'ann@example.test'), ([a.worker], 'walt@example.test'),
    ([b.owner], 'bob@example.test'), ([c.owner], 'cara@example.test'), ([n.user], 'nora@example.test')
$$);

create function pg_temp.add_full_business(x text, business_name text) returns void language plpgsql as $$
declare
  kind text;
begin
  execute pg_temp.fill('insert into public.businesses (id, name, phone) values ([x.business], ', x) || quote_literal(business_name) || ', ''+16045550101'')';
  execute pg_temp.fill($q$
    insert into public.memberships (user_id, business_id, role) values ([x.owner], [x.business], 'owner');
    insert into public.vehicle_sizes (id, business_id, name, position) values
      ([x.size], [x.business], 'Car', 1), ([x.spare_size], [x.business], 'Van', 2);
    insert into public.menu_categories (id, business_id, name) values
      ([x.category], [x.business], 'Packages'), ([x.spare_category], [x.business], 'Seasonal');
    insert into public.packages (id, business_id, category_id, name) values
      ([x.package], [x.business], [x.category], 'Exterior Detail'), ([x.spare_package], [x.business], [x.category], 'Supreme Detail');
    insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes) values
      ([x.business], [x.package], [x.size], 22900, 120);
    insert into public.add_ons (id, business_id, category_id, name, price_cents) values
      ([x.add_on], [x.business], [x.category], 'Steam cleaning', 5000), ([x.spare_add_on], [x.business], [x.category], 'Engine bay detail', 7500);
    insert into public.clients (id, business_id, phone, name) values
      ([x.client], [x.business], '+16045550123', 'Client'), ([x.spare_client], [x.business], '+16045550124', 'Spare client');
    insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id) values
      ([x.vehicle], [x.business], [x.client], '2019 Honda Civic', [x.size]), ([x.spare_vehicle], [x.business], [x.client], '2021 Ford Transit', [x.size]);
    insert into public.quotes (id, business_id, client_id, vehicle_id) values
      ([x.draft_quote], [x.business], [x.client], [x.vehicle]), ([x.sent_quote], [x.business], [x.client], [x.vehicle]),
      ([x.link_quote], [x.business], [x.client], [x.vehicle]), ([x.verbal_quote], [x.business], [x.client], [x.vehicle]),
      ([x.spare_quote], [x.business], [x.client], [x.vehicle]);
  $q$, x);
  foreach kind in array array['draft', 'sent', 'link', 'verbal'] loop
    execute pg_temp.fill(replace($q$
      insert into public.quote_versions (id, business_id, quote_id, vehicle_description, vehicle_size_id, vehicle_size_name,
        subtotal_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
      values ([x.KIND_version], [x.business], [x.KIND_quote], '2019 Honda Civic', [x.size], 'Car', 23900, 23900, 120,
        case when 'KIND' in ('sent', 'link') then now() end, case when 'KIND' in ('link', 'verbal') then now() end,
        case when 'KIND' in ('link', 'verbal') then 'KIND' end::public.approval_method);
      insert into public.quote_lines (business_id, quote_version_id, kind, package_id, name, menu_price_cents, unit_price_cents, line_total_cents, duration_minutes)
      values ([x.business], [x.KIND_version], 'package', [x.package], 'Exterior Detail', 22900, 22900, 22900, 120);
      insert into public.quote_lines (id, business_id, quote_version_id, kind, name, unit_price_cents, line_total_cents)
      values ([x.KIND_line], [x.business], [x.KIND_version], 'custom', 'Travel', 1000, 1000);
    $q$, 'KIND', kind), x);
  end loop;
  -- A second draft with no lines, which can be moved or deleted on its own.
  execute pg_temp.fill($q$
    insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description, vehicle_size_id, vehicle_size_name)
    values ([x.spare_version], [x.business], [x.draft_quote], 2, '2019 Honda Civic', [x.size], 'Car')
  $q$, x);
end $$;

select pg_temp.add_full_business('a', 'Ann''s Detailing');
select pg_temp.add_full_business('b', 'Bob''s Detailing');

select pg_temp.set_up($$
  with worker as (insert into public.memberships (user_id, business_id, role) values ([a.worker], [a.business], 'worker')),
    empty_business as (insert into public.businesses (id, name) values ([c.business], 'Cara''s Detailing'))
  insert into public.memberships (user_id, business_id, role) values ([c.owner], [c.business], 'owner')
$$);

insert into cases values
  ('businesses', 'a business', 'businesses',
    $$insert into public.businesses (name) values ('New')$$,
    $$update public.businesses set name = 'Changed'$$, 'where id = [x.business]', 'where id = [c.business]', null,
    false, true, false),
  ('memberships', 'a membership', 'memberships',
    $$insert into public.memberships (user_id, business_id, role) values ([n.user], [x.business], 'owner')$$,
    $$update public.memberships set role = 'worker'$$, 'where user_id = [x.owner]', 'where user_id = [x.owner]',
    $$update public.memberships set business_id = [y.business]$$,
    false, false, false),
  ('vehicle_sizes', 'a vehicle size', 'vehicle sizes',
    $$insert into public.vehicle_sizes (business_id, name, position) values ([x.business], 'New', 60)$$,
    $$update public.vehicle_sizes set archived_at = '2030-01-01'$$, 'where id = [x.spare_size]', 'where id = [x.spare_size]',
    $$update public.vehicle_sizes set business_id = [y.business], name = 'Moved', position = 50$$,
    true, true, false),
  ('menu_categories', 'a category', 'categories',
    $$insert into public.menu_categories (business_id, name) values ([x.business], 'New')$$,
    $$update public.menu_categories set archived_at = '2030-01-01'$$, 'where id = [x.spare_category]', 'where id = [x.spare_category]',
    $$update public.menu_categories set business_id = [y.business]$$,
    true, true, false),
  ('packages', 'a package', 'packages',
    $$insert into public.packages (business_id, category_id, name) values ([x.business], [x.category], 'New')$$,
    $$update public.packages set archived_at = '2030-01-01'$$, 'where id = [x.spare_package]', 'where id = [x.spare_package]',
    $$update public.packages set business_id = [y.business], category_id = [y.category]$$,
    true, true, false),
  ('package_prices', 'a package price', 'package prices',
    $$insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
      values ([x.business], [x.package], [x.spare_size], 27900, 150)$$,
    $$update public.package_prices set price_cents = 12345$$, 'where package_id = [x.package]', 'where package_id = [x.package]',
    $$update public.package_prices set business_id = [y.business], package_id = [y.spare_package], vehicle_size_id = [y.spare_size]$$,
    true, true, true),
  ('add_ons', 'an add-on', 'add-ons',
    $$insert into public.add_ons (business_id, category_id, name, price_cents) values ([x.business], [x.category], 'New', 2500)$$,
    $$update public.add_ons set archived_at = '2030-01-01'$$, 'where id = [x.spare_add_on]', 'where id = [x.spare_add_on]',
    $$update public.add_ons set business_id = [y.business], category_id = [y.category]$$,
    true, true, false),
  ('clients', 'a client', 'clients',
    $$insert into public.clients (business_id, phone, name) values ([x.business], '+16045550199', 'New')$$,
    $$update public.clients set name = 'Changed'$$, 'where id = [x.spare_client]', 'where id = [x.spare_client]',
    $$update public.clients set business_id = [y.business], phone = '+16045550198'$$,
    true, true, false),
  ('vehicles', 'a vehicle', 'vehicles',
    $$insert into public.vehicles (business_id, client_id, description, vehicle_size_id) values ([x.business], [x.client], 'New', [x.size])$$,
    $$update public.vehicles set description = 'Changed'$$, 'where id = [x.spare_vehicle]', 'where id = [x.spare_vehicle]',
    $$update public.vehicles set business_id = [y.business], client_id = [y.client], vehicle_size_id = [y.size]$$,
    true, true, false),
  ('quotes', 'a quote', 'quotes',
    $$insert into public.quotes (business_id, client_id, vehicle_id) values ([x.business], [x.client], [x.vehicle])$$,
    $$update public.quotes set created_at = '2020-01-01'$$, 'where id = [x.spare_quote]', 'where id = [x.spare_quote]',
    $$update public.quotes set business_id = [y.business], client_id = [y.client], vehicle_id = [y.vehicle]$$,
    true, false, false),
  ('quote_versions', 'a draft version', 'quote versions',
    $$insert into public.quote_versions (business_id, quote_id, version_number, vehicle_description, vehicle_size_id, vehicle_size_name)
      values ([x.business], [x.draft_quote], 9, 'New', [x.size], 'Car')$$,
    $$update public.quote_versions set adjustment_note = 'Changed'$$, 'where id = [x.spare_version]', 'where id = [x.spare_version]',
    $$update public.quote_versions set business_id = [y.business], quote_id = [y.spare_quote], vehicle_size_id = [y.size]$$,
    true, true, true),
  ('quote_lines', 'a draft''s line', 'quote lines',
    $$insert into public.quote_lines (business_id, quote_version_id, kind, name, unit_price_cents, line_total_cents)
      values ([x.business], [x.draft_version], 'custom', 'New', 1500, 1500)$$,
    $$update public.quote_lines set name = 'Changed'$$, 'where id = [x.draft_line]', 'where id = [x.draft_line]',
    $$update public.quote_lines set business_id = [y.business], quote_version_id = [y.draft_version]$$,
    true, true, true);

-- --------------------------------------------------------------------------
-- No table is forgotten
-- --------------------------------------------------------------------------

select is(
  (select array_agg(relname::text order by relname) from pg_class
    where relnamespace = 'public'::regnamespace and relkind in ('r', 'p', 'v', 'm', 'f')),
  (select array_agg(name order by name) from cases),
  'Every table and view is covered by these tests (if you added one, add it to "cases" here)');

-- --------------------------------------------------------------------------
-- Reading
-- --------------------------------------------------------------------------

select is(pg_temp.seen_by('Ann', name), pg_temp.should_see('a', '[a.owner]', name),
  case name when 'memberships' then 'Ann sees her own membership, and not Walt''s or Bob''s'
    when 'businesses' then 'Ann sees her own business and not Bob''s or Cara''s'
    else 'Ann sees all ' || many || ' of her own business and none of Bob''s' end)
from cases order by name;

select is(
  (select string_agg(name, ', ' order by name) from cases where pg_temp.seen_by('Bob', name) <> pg_temp.should_see('b', '[b.owner]', name)),
  null, 'Bob sees everything in his own business and nothing of Ann''s');

select is(
  (select string_agg(name, ', ' order by name) from cases where pg_temp.seen_by('Walt', name) <> pg_temp.should_see('a', '[a.worker]', name)),
  null, 'Walt, a worker, sees everything Ann sees except her membership');

-- --------------------------------------------------------------------------
-- Another business's data can't be added to, edited, deleted or taken
-- --------------------------------------------------------------------------

select pg_temp.is_refused('Ann', pg_temp.fill(add_row, 'b'),
  case name when 'businesses' then 'Ann cannot add a second business directly' else 'Ann cannot add ' || one || ' to Bob''s business' end)
from cases order by name;

select pg_temp.is_left_alone('Ann', pg_temp.fill(edit || ' ' || pick, 'b'),
  case name when 'businesses' then 'Ann cannot edit Bob''s business' else 'Ann cannot edit ' || one || ' of Bob''s' end)
from cases order by name;

select pg_temp.is_left_alone('Ann', pg_temp.fill('delete from public.' || name || ' ' || pick_delete, 'b'),
  case name when 'businesses' then 'Ann cannot delete someone else''s business' else 'Ann cannot delete ' || one || ' of Bob''s' end)
from cases order by name;

select is(
  (select string_agg(name || ': ' || outcome, ', ' order by name)
    from (select *, pg_temp.attempt('Ann', edit, 'b') as outcome from cases) tried
    where case when can_edit then outcome !~ '^changed [1-9]' else outcome not in ('refused', 'changed nothing') end),
  null, 'When Ann edits every row of a table at once, only rows she may edit change and Bob''s stay as they were');

select is(
  (select string_agg(name || ': ' || outcome, ', ' order by name)
    from (select *, pg_temp.attempt('Ann', 'delete from public.' || name, 'b') as outcome from cases) tried
    where case when can_delete then outcome !~ '^changed [1-9]' else outcome not in ('refused', 'changed nothing') end),
  null, 'When Ann deletes every row of a table at once, only rows she may delete go and Bob''s stay as they were');

-- Editable rows must raise an error. The others may be skipped silently.
select case when can_edit
    then pg_temp.is_refused('Ann', move || ' ' || pick, 'Ann cannot move ' || one || ' into Bob''s business')
    else pg_temp.is_left_alone('Ann', move || ' ' || pick, 'Ann cannot move ' || one || ' into Bob''s business') end
from cases where move is not null order by name;

select is(
  (select string_agg(name || ': ' || outcome, ', ' order by name)
    from (select *, pg_temp.attempt('Ann', pg_temp.fill(move)) as outcome from cases where move is not null) tried
    where outcome <> 'refused' and (can_edit or outcome <> 'changed nothing')),
  null, 'Ann cannot move a whole table of rows into Bob''s business at once');

select is(
  (select string_agg(name || ': ' || problem, ', ' order by name)
    from (select name, pg_temp.refusal_problem('Ann', pg_temp.fill(move || ' ' || pick, 'b', 'a'), false) as problem
      from cases where move is not null) tried
    where problem is not null),
  null, 'Ann cannot take any of Bob''s rows into her own business');

-- --------------------------------------------------------------------------
-- People with no business
-- --------------------------------------------------------------------------

select is(
  (select string_agg(name, ', ' order by name) from cases where pg_temp.seen_by(person, name) <> 'nothing'),
  null, person_name || ' can read nothing')
from (values ('Nora', 'A signed-in user with no business'), ('visitor', 'A signed-out visitor')) as p (person, person_name);

select is(
  (select string_agg(name || ': ' || problem, ', ' order by name)
    from (select name, pg_temp.refusal_problem(person, pg_temp.fill(add_row), true) as problem from cases) tried
    where problem is not null),
  null, person_name || ' can add nothing')
from (values ('Nora', 'A signed-in user with no business'), ('visitor', 'A signed-out visitor')) as p (person, person_name);

select is(
  (select string_agg(name || ': ' || problem, ', ' order by name)
    from (select name, pg_temp.refusal_problem(person, pg_temp.fill(s), false) as problem
      from cases, lateral (values (edit), (edit || ' ' || pick)) as v (s)) tried
    where problem is not null),
  null, person_name || ' can edit nothing')
from (values ('Nora', 'A signed-in user with no business'), ('visitor', 'A signed-out visitor')) as p (person, person_name);

select is(
  (select string_agg(name || ': ' || problem, ', ' order by name)
    from (select name, pg_temp.refusal_problem(person, pg_temp.fill('delete from public.' || name || ' ' || pick_delete), false) as problem from cases) tried
    where problem is not null),
  null, person_name || ' can delete nothing')
from (values ('Nora', 'A signed-in user with no business'), ('visitor', 'A signed-out visitor')) as p (person, person_name);

-- --------------------------------------------------------------------------
-- Members run their own business
-- --------------------------------------------------------------------------

-- "returning *" because the app asks for the saved row back.
select pg_temp.is_allowed('Ann', add_row || ' returning *', 'Ann can add ' || one || ' to her own business and gets it back')
from cases where can_add order by name;

create temporary table full_edits (name text, statement text);
insert into full_edits values
  ('her business''s name, phone, e-Transfer email and tax rate', $$update public.businesses set name = 'Ann''s Auto', phone = '+16045550111',
    etransfer_email = 'pay@example.test', tax_rate_millipercent = 5000 where id = [a.business] returning *$$),
  ('a vehicle size''s name and position, and hide it', $$update public.vehicle_sizes set name = 'Truck', position = 7, archived_at = now()
    where id = [a.size] returning *$$),
  ('a category''s name and order, and hide it', $$update public.menu_categories set name = 'Extras', sort_order = 7, archived_at = now()
    where id = [a.category] returning *$$),
  ('everything about a package, and hide it', $$update public.packages set name = 'Wash', description = 'Quick', included_lines = array['Hand wash'],
    category_id = [a.spare_category], sort_order = 7, archived_at = now() where id = [a.package] returning *$$),
  ('a package''s price and duration', $$update public.package_prices set price_cents = 24900, duration_minutes = 135
    where package_id = [a.package] and vehicle_size_id = [a.size] returning *$$),
  ('everything about an add-on, and hide it', $$update public.add_ons set name = 'Leather coating', description = 'Per seat', price_type = 'per_unit',
    price_cents = 5500, unit_name = 'seat', duration_minutes = 15, category_id = [a.spare_category], sort_order = 7, archived_at = now()
    where id = [a.add_on] returning *$$),
  ('a client''s name and phone', $$update public.clients set name = 'Sam', phone = '+16045550155' where id = [a.client] returning *$$),
  ('a vehicle''s description and size', $$update public.vehicles set description = '2020 Mazda 3', vehicle_size_id = [a.spare_size]
    where id = [a.vehicle] returning *$$);

select pg_temp.is_allowed('Ann', statement, 'Ann can edit ' || name) from full_edits;

select is(
  (select string_agg(name || ': ' || outcome, ', ')
    from (select name, pg_temp.attempt('Walt', pg_temp.fill(add_row)) as outcome from cases where can_add
      union all select name, pg_temp.attempt('Walt', pg_temp.fill(statement)) from full_edits) tried
    where outcome <> 'changed 1'),
  null, 'Walt, a worker, can add and edit everything Ann can');

-- --------------------------------------------------------------------------
-- Hide, don't delete
-- --------------------------------------------------------------------------

select pg_temp.is_left_alone(case name when 'businesses' then 'Cara' else 'Ann' end, 'delete from public.' || name || ' ' || pick_delete,
  case name when 'businesses' then 'Cara cannot delete her own business, even though it is empty'
    else 'Ann cannot delete ' || one || ' of her own, even though nothing uses it' end)
from cases where not can_delete and name <> 'memberships' order by name;

select pg_temp.is_allowed('Ann', 'delete from public.package_prices where package_id = [a.package] and vehicle_size_id = [a.size]',
  'Ann can delete a package price, which makes that size not priced');

-- --------------------------------------------------------------------------
-- Nobody hands out memberships
-- --------------------------------------------------------------------------

select pg_temp.is_refused('Nora', $$insert into public.memberships (user_id, business_id, role) values ([n.user], [a.business], 'owner')$$,
  'Nora cannot make herself an owner of Ann''s business');
select pg_temp.is_refused('Nora', $$insert into public.memberships (user_id, business_id, role) values ([n.user], [a.business], 'worker')$$,
  'Nora cannot join Ann''s business as a worker');
select pg_temp.is_refused('Ann', $$insert into public.memberships (user_id, business_id, role) values ([n.user], [a.business], 'worker')$$,
  'Ann cannot add Nora to her own business directly');
select pg_temp.is_refused('Nora', $$insert into public.businesses (name) values ('Nora''s Detailing')$$,
  'Nora cannot add a business directly');
select pg_temp.is_left_alone('Walt', $$update public.memberships set role = 'owner' where user_id = [a.worker]$$,
  'Walt cannot make himself an owner');
select pg_temp.is_left_alone('Ann', $$update public.memberships set role = 'owner' where user_id = [a.worker]$$,
  'Ann cannot change Walt''s role');
select pg_temp.is_left_alone('Ann', $$delete from public.memberships where user_id = [a.worker]$$,
  'Ann cannot remove Walt');
select pg_temp.is_left_alone('Ann', $$delete from public.memberships where user_id = [a.owner]$$,
  'Ann cannot delete her own membership');

-- --------------------------------------------------------------------------
-- Quotes and drafts
-- --------------------------------------------------------------------------

select pg_temp.is_left_alone('Ann', $$update public.quotes set vehicle_id = [a.spare_vehicle] where id = [a.draft_quote]$$,
  'Ann cannot point an existing quote at another vehicle');
select pg_temp.is_left_alone('Ann', $$delete from public.quotes where id = [a.draft_quote]$$,
  'Ann cannot delete a quote that only has drafts');
select pg_temp.is_left_alone('Ann', $$delete from public.quotes where id = [a.sent_quote]$$,
  'Ann cannot delete a quote that was sent, which would take its history with it');

select pg_temp.is_allowed('Ann', $$update public.quote_versions set vehicle_description = '2020 Honda Civic', vehicle_size_id = [a.spare_size],
    vehicle_size_name = 'Van', subtotal_cents = 23900, adjustment_cents = -1900, adjustment_note = 'Repeat customer', tax_rate_millipercent = 5000,
    tax_cents = 1100, total_cents = 23100, duration_minutes = 150 where id = [a.draft_version] returning *$$,
  'Ann can edit everything on a draft except whether it was sent or approved');
select is(
  pg_temp.answer_after('Ann', pg_temp.fill('delete from public.quote_versions where id = [a.draft_version]'),
    pg_temp.fill($$select (select count(*) from public.quote_versions where id = [a.draft_version]) || ' versions, '
      || (select count(*) from public.quote_lines where quote_version_id = [a.draft_version]) || ' lines'$$)),
  '0 versions, 0 lines', 'Ann can delete a draft, and its lines go with it');

select pg_temp.is_allowed('Ann', $$insert into public.quote_lines (business_id, quote_version_id, kind, package_id, name, menu_price_cents, unit_price_cents, line_total_cents, duration_minutes)
    values ([a.business], [a.spare_version], 'package', [a.package], 'Exterior Detail', 22900, 21900, 21900, 120) returning *$$,
  'Ann can add a package to a draft at her own price');
select pg_temp.is_allowed('Ann', $$insert into public.quote_lines (business_id, quote_version_id, kind, add_on_id, name, menu_price_cents, unit_price_cents, quantity, line_total_cents)
    values ([a.business], [a.draft_version], 'add_on', [a.add_on], 'Steam cleaning', 5000, 5000, 2, 10000) returning *$$,
  'Ann can add an add-on to a draft');
select pg_temp.is_allowed('Ann', $$update public.quote_lines set name = 'Parking', description = 'Downtown', unit_price_cents = 1200, quantity = 2,
    line_total_cents = 2400, duration_minutes = 10, sort_order = 7 where id = [a.draft_line] returning *$$,
  'Ann can edit everything on a draft''s line');
select pg_temp.is_allowed('Ann', $$delete from public.quote_lines where id = [a.draft_line]$$,
  'Ann can delete a line from a draft');
select pg_temp.is_allowed('Ann', $$update public.quote_lines set quote_version_id = [a.spare_version] where id = [a.draft_line]$$,
  'Ann can move a line from one draft to another');

-- --------------------------------------------------------------------------
-- Only the server marks a quote sent or approved
-- --------------------------------------------------------------------------

create temporary table marks (mark text, sent text, approved text, method text);
insert into marks values
  ('sent', 'now()', 'null', 'null'),
  ('approved verbally', 'null', 'now()', $$'verbal'$$),
  ('sent and approved by link', 'now()', 'now()', $$'link'$$);

select pg_temp.is_refused('Ann', format($$insert into public.quote_versions (business_id, quote_id, version_number, vehicle_description, vehicle_size_id,
    vehicle_size_name, sent_at, approved_at, approval_method) values ([a.business], [a.draft_quote], 9, 'New', [a.size], 'Car', %s, %s, %s)$$, sent, approved, method),
  'Ann cannot add a version that is already ' || mark)
from marks;

select pg_temp.is_refused('Ann', format('update public.quote_versions set sent_at = %s, approved_at = %s, approval_method = %s where id = [a.draft_version]', sent, approved, method),
  'Ann cannot mark a draft as ' || mark)
from marks;

select pg_temp.is_allowed('server', format('update public.quote_versions set sent_at = %s, approved_at = %s, approval_method = %s where id = [a.draft_version]', sent, approved, method),
  'The server can mark the same draft as ' || mark)
from marks;

select is(pg_temp.attempt('Ann', 'update public.quote_versions set sent_at = now()'), 'refused',
  'Ann cannot mark all her drafts as sent at once');

select pg_temp.is_left_alone('Ann', $$update public.quote_versions set approved_at = now(), approval_method = 'link' where id = [a.sent_version]$$,
  'Ann cannot mark a sent version as approved by the customer');

-- --------------------------------------------------------------------------
-- Sent and approved versions are locked
-- --------------------------------------------------------------------------

-- The matching statements on a draft are allowed above. K is sent, link or verbal.
create temporary table locks (k text, state text);
insert into locks values ('sent', 'sent'), ('link', 'approved by link'), ('verbal', 'approved verbally');

select pg_temp.is_left_alone('Ann', replace($$update public.quote_versions set adjustment_note = 'Changed' where id = [a.K_version]$$, 'K', k),
  'Ann cannot edit a version that was ' || state) from locks;
select pg_temp.is_left_alone('Ann', replace($$update public.quote_versions set sent_at = null, approved_at = null, approval_method = null where id = [a.K_version]$$, 'K', k),
  'Ann cannot turn a version that was ' || state || ' back into a draft') from locks;
select pg_temp.is_left_alone('Ann', replace($$delete from public.quote_versions where id = [a.K_version]$$, 'K', k),
  'Ann cannot delete a version that was ' || state) from locks;
select pg_temp.is_refused('Ann', replace($$insert into public.quote_lines (business_id, quote_version_id, kind, name, unit_price_cents, line_total_cents)
    values ([a.business], [a.K_version], 'custom', 'New', 1500, 1500)$$, 'K', k),
  'Ann cannot add a line to a version that was ' || state) from locks;
select pg_temp.is_left_alone('Ann', replace($$update public.quote_lines set name = 'Changed' where id = [a.K_line]$$, 'K', k),
  'Ann cannot edit a line of a version that was ' || state) from locks;
select pg_temp.is_left_alone('Ann', replace($$delete from public.quote_lines where id = [a.K_line]$$, 'K', k),
  'Ann cannot delete a line of a version that was ' || state) from locks;
select pg_temp.is_refused('Ann', replace($$update public.quote_lines set quote_version_id = [a.K_version] where id = [a.draft_line]$$, 'K', k),
  'Ann cannot move a draft''s line into a version that was ' || state) from locks;
select pg_temp.is_left_alone('Ann', replace($$update public.quote_lines set quote_version_id = [a.draft_version] where id = [a.K_line]$$, 'K', k),
  'Ann cannot move a line out of a version that was ' || state) from locks;
select pg_temp.is_allowed('Ann', replace($$insert into public.quote_versions (business_id, quote_id, version_number, vehicle_description, vehicle_size_id, vehicle_size_name)
    values ([a.business], [a.K_quote], 2, 'New', [a.size], 'Car') returning *$$, 'K', k),
  'Ann can add a new draft to a quote whose last version was ' || state) from locks;

select is(pg_temp.attempt('Ann', pg_temp.fill('update public.quote_lines set quote_version_id = [a.sent_version]')), 'refused',
  'Ann cannot move all her draft lines into a sent version at once');

select is(
  (select string_agg(s || ': ' || outcome, ', ')
    from (select s, pg_temp.attempt('Ann', pg_temp.fill(s), 'locked') as outcome from (values
      ($$update public.quote_versions set adjustment_note = 'Changed'$$), ($$update public.quote_lines set name = 'Changed'$$),
      ('update public.quote_lines set quote_version_id = [a.spare_version]'),
      ('delete from public.quote_versions'), ('delete from public.quote_lines')) as v (s)) tried
    where outcome !~ '^changed [1-9]'),
  null, 'When Ann edits or deletes all her versions or lines at once, only drafts change');

-- --------------------------------------------------------------------------
-- Creating a business
-- --------------------------------------------------------------------------

-- "mine" is the business the caller now belongs to.
create temporary table nora (mine text);
insert into nora values (pg_temp.fill('(select business_id from public.memberships where user_id = [n.user])'));

select is(
  pg_temp.answer_after('Nora', $$select public.create_business('Nora''s Detailing')$$,
    'select concat_ws('' | '', name, coalesce(phone, ''no phone''), coalesce(etransfer_email, ''no email''), tax_rate_millipercent) from public.businesses where id = ' || mine),
  'Nora''s Detailing | no phone | no email | 0', 'Nora can create a business with just a name, and it charges no tax')
from nora;

select is(
  pg_temp.answer_after('Nora', $$select public.create_business(business_name => 'Nora''s Detailing', business_phone => '+16045550177',
      business_etransfer_email => 'nora@example.test', business_tax_rate_millipercent => 9975)$$,
    'select concat_ws('' | '', name, phone, etransfer_email, tax_rate_millipercent) from public.businesses where id = ' || mine),
  'Nora''s Detailing | +16045550177 | nora@example.test | 9975', 'Nora can create a business with a phone, e-Transfer email and tax rate')
from nora;

select is(
  pg_temp.answer_after('Nora', $$select public.create_business('Nora''s Detailing')$$,
    'select string_agg(user_id || '' '' || role, '', '') from public.memberships where business_id = ' || mine),
  md5('n.user')::uuid || ' owner', 'Nora becomes the owner and only member of the business she creates')
from nora;

select is(
  pg_temp.answer_after('Nora', $$select set_config('test.new_id', public.create_business('Nora''s Detailing')::text, true)$$,
    'select (' || mine || ' = current_setting(''test.new_id'')::uuid)::text'),
  'true', 'Creating a business returns its id')
from nora;

select is(
  pg_temp.answer_after('Nora', $$select public.create_business('Nora''s Detailing')$$,
    $$select concat_ws(', ', (select count(*) || ' sizes' from public.vehicle_sizes), (select count(*) || ' categories' from public.menu_categories),
      (select count(*) || ' packages' from public.packages), (select count(*) || ' prices' from public.package_prices),
      (select count(*) || ' add-ons' from public.add_ons))$$, 'Nora'),
  '3 sizes, 2 categories, 3 packages, 9 prices, 13 add-ons', 'Nora''s new business starts with the default menu, and she can read it');

select is(
  pg_temp.answer_after('Nora', $$select public.create_business('Nora''s Detailing');
      insert into public.clients (business_id, phone, name) select business_id, '+16045550123', 'First client' from public.memberships$$,
    'select string_agg(name, '', '') from public.clients where business_id = ' || mine),
  'First client', 'Nora can add a client to her new business straight away')
from nora;

select is(
  pg_temp.attempt('Nora', $$select public.create_business('Nora''s Detailing')$$, part), 'changed 1',
  'Creating a business leaves ' || owner || ' business as it was')
from (values ('a', 'Ann''s'), ('b', 'Bob''s')) as v (part, owner);

select is(
  left(pg_temp.attempt(person, $$select public.create_business('Second Business')$$), 11), 'error 23505',
  person || ' already belongs to a business, so cannot create another')
from (values ('Ann'), ('Walt')) as v (person);

select is(
  left(pg_temp.attempt('Nora', $$select public.create_business('First'); select public.create_business('Second')$$), 11), 'error 23505',
  'Nora cannot create two businesses');

-- The refusal is caught, as the app would, so anything the call left behind would show.
select is(
  pg_temp.answer_after('Ann', $q$do $$ begin perform public.create_business('Second Business'); exception when unique_violation then null; end $$$q$,
    $$select count(*)::text from public.businesses$$),
  '3', 'A refused second business leaves nothing behind');

select is(
  left(pg_temp.attempt('Nora', statement), 11), 'error 23514', 'A business cannot be created with ' || problem)
from (values
  ($$select public.create_business('  ')$$, 'a blank name'),
  ($$select public.create_business('Nora''s Detailing', '604-555-0177')$$, 'a phone that is not in international format'),
  ($$select public.create_business('Nora''s Detailing', null, null, -1)$$, 'a negative tax rate')) as v (statement, problem);

select is(pg_temp.attempt('visitor', $$select public.create_business('Visitor''s Detailing')$$), 'refused',
  'A signed-out visitor cannot create a business');

-- --------------------------------------------------------------------------
-- The default menu is only loaded by create_business
-- --------------------------------------------------------------------------

select pg_temp.is_refused(person, 'select public.load_default_menu([c.business])', test_name)
from (values
  ('Cara', 'Cara cannot load the default menu herself, even into her own empty business'),
  ('Ann', 'Ann cannot load the default menu into Cara''s business'),
  ('Nora', 'A signed-in user with no business cannot load a default menu'),
  ('visitor', 'A signed-out visitor cannot load a default menu')) as v (person, test_name);

select * from finish();
rollback;
