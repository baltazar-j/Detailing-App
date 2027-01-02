-- Menu and quotes: independent checks for S1-1, written from the brief rather than from the migration.
-- Every "is rejected" test has a near-identical accepted case beside it, so it can't pass for the wrong reason.
-- Error codes: 23502 missing value, 23503 broken link, 23505 duplicate, 23514 rule broken, 42501 no permission.
-- Ids read as <business>-<kind>-...-<number>: a = Ann's, b = Bob's, c = Coastal, and so on.

begin;
create extension if not exists pgtap with schema extensions;
select plan(121);
set constraints all immediate;

-- --------------------------------------------------------------------------
-- Businesses, members and clients
-- --------------------------------------------------------------------------

insert into auth.users (id, email) values
  ('aaaaaaaa-0001-4000-8000-000000000001', 'ann@example.test'), ('bbbbbbbb-0001-4000-8000-000000000001', 'bob@example.test'),
  ('aaaaaaaa-0001-4000-8000-000000000002', 'walt@example.test'), ('aaaaaaaa-0001-4000-8000-000000000003', 'zoe@example.test');

insert into public.businesses (id, name, phone, etransfer_email) values
  ('aaaaaaaa-0000-4000-8000-000000000000', 'Ann''s Detailing', '+16045550101', 'ann@example.test'),
  ('bbbbbbbb-0000-4000-8000-000000000000', 'Bob''s Detailing', '+16045550102', 'bob@example.test'),
  ('cccccccc-0000-4000-8000-000000000000', 'Coastal Detailing', '+16045550103', 'coastal@example.test'),
  ('dddddddd-0000-4000-8000-000000000000', 'Delta Detailing', '+16045550104', 'delta@example.test'),
  ('eeeeeeee-0000-4000-8000-000000000000', 'Evergreen Detailing', '+16045550105', 'evergreen@example.test'),
  ('ffffffff-0000-4000-8000-000000000000', 'Fleet Detailing', '+16045550106', 'fleet@example.test'),
  ('99999999-0000-4000-8000-000000000000', 'Grove Detailing', '+16045550107', 'grove@example.test');

insert into public.memberships (user_id, business_id, role) values
  ('aaaaaaaa-0001-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'owner'), ('bbbbbbbb-0001-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'owner');

select is(
  (select coalesce(tax_rate_millipercent, 0) from public.businesses where id = 'aaaaaaaa-0000-4000-8000-000000000000'),
  0,
  'A new business does not charge tax until it turns tax on');

select throws_ok($$
  update public.businesses set tax_rate_millipercent = -5000 where id = 'dddddddd-0000-4000-8000-000000000000'
$$, '23514', null,
  'A negative tax rate is rejected');

select lives_ok($$
  update public.businesses set tax_rate_millipercent = 5000 where id = 'dddddddd-0000-4000-8000-000000000000'
$$,
  'A business can turn on 5% tax');

select throws_ok($$
  insert into public.memberships (user_id, business_id, role) values ('aaaaaaaa-0001-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'worker')
$$, '23505', null,
  'A user who already belongs to one business cannot join a second');

select lives_ok($$
  insert into public.memberships (user_id, business_id, role) values ('aaaaaaaa-0001-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'worker')
$$,
  'A user with no business can join one that already has an owner');

select throws_ok($$
  insert into public.clients (id, business_id, phone, name)
  values ('aaaaaaaa-0006-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', '604-555-0123', 'Client 1');
$$, '23514', null,
  'A client phone typed with dashes is rejected');

select throws_ok($$
  insert into public.clients (id, business_id, phone, name)
  values ('aaaaaaaa-0006-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', '6045550123', 'Client 1');
$$, '23514', null,
  'A client phone without the country code is rejected');

select lives_ok($$
  insert into public.clients (id, business_id, phone, name)
  values ('aaaaaaaa-0006-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', '+16045550123', 'Client 1');
$$,
  'A client phone like +16045550123 is accepted');

select throws_ok($$
  insert into public.clients (id, business_id, phone, name)
  values ('aaaaaaaa-0006-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', '+16045550123', 'Client 2');
$$, '23505', null,
  'The same phone number cannot create a second client in one business');

select lives_ok($$
  insert into public.clients (id, business_id, phone, name)
  values ('bbbbbbbb-0006-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', '+16045550123', 'Client 1');
$$,
  'Another business can have a client with that same phone number');

insert into public.clients (id, business_id, phone, name)
values ('aaaaaaaa-0006-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', '+16045550124', 'Client 2');

-- --------------------------------------------------------------------------
-- Building a menu
-- --------------------------------------------------------------------------

select lives_ok($$
  insert into public.vehicle_sizes (id, business_id, name, position)
  values ('aaaaaaaa-0002-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'Car', 1);
  insert into public.vehicle_sizes (id, business_id, name, position)
  values ('aaaaaaaa-0002-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'SUV', 2);
$$,
  'A business can add its own vehicle sizes');

select lives_ok($$
  insert into public.vehicle_sizes (id, business_id, name, position)
  values ('bbbbbbbb-0002-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'Car', 1);
$$,
  'Another business can use the same size name and position');

select lives_ok($$
  insert into public.menu_categories (id, business_id, name, sort_order)
  values ('aaaaaaaa-0003-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'Details', 1);
  insert into public.menu_categories (id, business_id, name, sort_order)
  values ('aaaaaaaa-0003-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'Extras', 2);
$$,
  'A business can add its own categories');

insert into public.menu_categories (id, business_id, name, sort_order)
values ('bbbbbbbb-0003-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'Details', 1);

select throws_ok($$
  insert into public.packages (id, business_id, category_id, name, description, included_lines, sort_order)
  values ('aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'bbbbbbbb-0003-4000-8000-000000000001', 'Wash', 'Inside and out', array['Hand wash', 'Vacuum'], 1);
$$, '23503', null,
  'A package cannot go in another business''s category');

select lives_ok($$
  insert into public.packages (id, business_id, category_id, name, description, included_lines, sort_order)
  values ('aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Wash', 'Inside and out', array['Hand wash', 'Vacuum'], 1);
$$,
  'A package can go in its own business''s category');

insert into public.packages (id, business_id, category_id, name, description, included_lines, sort_order)
values ('aaaaaaaa-0004-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Polish', 'Inside and out', array['Hand wash', 'Vacuum'], 2);
insert into public.packages (id, business_id, category_id, name, description, included_lines, sort_order)
values ('bbbbbbbb-0004-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'bbbbbbbb-0003-4000-8000-000000000001', 'Wash', 'Inside and out', array['Hand wash', 'Vacuum'], 1);

select throws_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'bbbbbbbb-0003-4000-8000-000000000001', 'Extra 1', 'fixed', 2500, null, null, 1);
$$, '23503', null,
  'An add-on cannot go in another business''s category');

select lives_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Extra 1', 'fixed', 2500, null, null, 1);
$$,
  'An add-on with no duration can go in its own business''s category');

insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
values ('bbbbbbbb-0005-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'bbbbbbbb-0003-4000-8000-000000000001', 'Extra 1', 'fixed', 2500, null, null, 1);

select lives_ok($$
  update public.packages set included_lines = array['Foam wash', 'Vacuum', 'Windows'] where id = 'aaaaaaaa-0004-4000-8000-000000000001'
$$,
  'The "What''s included" lines of a package can be edited');

select is(
  (select included_lines from public.packages where id = 'aaaaaaaa-0004-4000-8000-000000000001'),
  array['Foam wash', 'Vacuum', 'Windows'],
  'Edited "What''s included" lines keep their wording and order');

select throws_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000001', 150)
$$, '23502', null,
  'A package price left out is rejected instead of becoming $0');

select throws_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000001', 0, 150);
$$, '23514', null,
  'A package price of $0 is rejected');

select throws_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000001', -27900, 150);
$$, '23514', null,
  'A negative package price is rejected');

select throws_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000001', 27900)
$$, '23502', null,
  'A package price with no duration is rejected');

select throws_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000001', 27900, 0);
$$, '23514', null,
  'A package duration of 0 minutes is rejected');

select throws_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'bbbbbbbb-0002-4000-8000-000000000001', 27900, 150);
$$, '23503', null,
  'A package cannot be priced for another business''s vehicle size');

select throws_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'bbbbbbbb-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000001', 27900, 150);
$$, '23503', null,
  'A business cannot set a price on another business''s package');

select lives_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000001', 27900, 150);
$$,
  'A package can have a price and duration for its own vehicle size');

select throws_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000001', 29900, 150);
$$, '23505', null,
  'A package cannot have two prices for the same size');

select lives_ok($$
  insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000001', 'aaaaaaaa-0002-4000-8000-000000000002', 29900, 150);
$$,
  'The same package can have a different price for another size');

select throws_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Heavy dirt', 'starting_at', 2)
$$, '23502', null,
  'An add-on with no price is rejected, even when the detailer sets the final price');

select lives_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Extra 2', 'starting_at', 2500, null, null, 2);
$$,
  'A "starting at" add-on with a price is accepted');

select throws_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Extra 3', 'fixed', -2500, null, null, 3);
$$, '23514', null,
  'A negative add-on price is rejected');

select lives_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Extra 3', 'fixed', 2500, null, null, 3);
$$,
  'The same add-on with a positive price is accepted');

select throws_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000004', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Extra 4', 'per_unit', 2500, null, null, 4);
$$, '23514', null,
  'A per-unit add-on that does not say what the unit is is rejected');

select lives_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000004', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Extra 4', 'per_unit', 2500, 'seat', null, 4);
$$,
  'A per-unit add-on priced per seat is accepted');

select throws_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000005', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Extra 5', 'fixed', 2500, null, -30, 5);
$$, '23514', null,
  'An add-on with a negative duration is rejected');

select lives_ok($$
  insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
  values ('aaaaaaaa-0005-4000-8000-000000000005', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000001', 'Extra 5', 'fixed', 2500, null, 30, 5);
$$,
  'An add-on with a 30 minute duration is accepted');

select throws_ok($$
  insert into public.vehicle_sizes (id, business_id, name, position)
  values ('aaaaaaaa-0002-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'Van', 2);
$$, '23505', null,
  'Two vehicle sizes cannot share a position in one business');

select lives_ok($$
  insert into public.vehicle_sizes (id, business_id, name, position)
  values ('aaaaaaaa-0002-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'Van', 3);
$$,
  'The next free position is accepted');

select lives_ok($$
  update public.vehicle_sizes set position = case position when 2 then 3 else 2 end
  where id in ('aaaaaaaa-0002-4000-8000-000000000002', 'aaaaaaaa-0002-4000-8000-000000000003')
$$,
  'Two vehicle sizes can swap places in one save');

select results_eq($$
  select name::text from public.vehicle_sizes where business_id = 'aaaaaaaa-0000-4000-8000-000000000000' order by position
$$, $$
  values ('Car'), ('Van'), ('SUV')
$$,
  'After the swap the sizes come back in the new order');

select throws_ok($$
  insert into public.vehicle_sizes (id, business_id, name, position)
  values ('ffffffff-0002-4000-8000-000000000001', 'ffffffff-0000-4000-8000-000000000000', 'First', 0);
$$, '23514', null,
  'Position 0 is rejected');

select lives_ok($$
  insert into public.vehicle_sizes (business_id, name, position)
  select 'ffffffff-0000-4000-8000-000000000000', 'Size ' || n, n from generate_series(1, 100) n
$$,
  'A business can have 100 vehicle sizes');

select throws_ok($$
  insert into public.vehicle_sizes (id, business_id, name, position)
  values ('ffffffff-0002-4000-8000-000000000001', 'ffffffff-0000-4000-8000-000000000000', 'Size 101', 101);
$$, '23514', null,
  'A 101st vehicle size is rejected');

select throws_ok($$
  delete from public.menu_categories where id = 'aaaaaaaa-0003-4000-8000-000000000001'
$$, '23503', null,
  'Deleting a category that still holds entries is rejected');

select lives_ok($$
  update public.menu_categories set archived_at = now() where id = 'aaaaaaaa-0003-4000-8000-000000000001'
$$,
  'Hiding that same category is accepted');

select is(
  (select count(*)::integer from public.packages where category_id = 'aaaaaaaa-0003-4000-8000-000000000001'),
  2,
  'Hiding a category keeps the packages in it');

-- --------------------------------------------------------------------------
-- Clients, vehicles and quotes stay inside one business
-- --------------------------------------------------------------------------

select throws_ok($$
  insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id)
  values ('aaaaaaaa-0007-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'bbbbbbbb-0006-4000-8000-000000000001', '2019 Honda Civic', 'aaaaaaaa-0002-4000-8000-000000000001');
$$, '23503', null,
  'A vehicle cannot belong to another business''s client');

select throws_ok($$
  insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id)
  values ('aaaaaaaa-0007-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0006-4000-8000-000000000001', '2019 Honda Civic', 'bbbbbbbb-0002-4000-8000-000000000001');
$$, '23503', null,
  'A vehicle cannot use another business''s size');

select lives_ok($$
  insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id)
  values ('aaaaaaaa-0007-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0006-4000-8000-000000000001', '2019 Honda Civic', 'aaaaaaaa-0002-4000-8000-000000000001');
$$,
  'A vehicle with its own business''s client and size is accepted');

insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id)
values ('aaaaaaaa-0007-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0006-4000-8000-000000000002', '2019 Honda Civic', 'aaaaaaaa-0002-4000-8000-000000000001');
insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id)
values ('bbbbbbbb-0007-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'bbbbbbbb-0006-4000-8000-000000000001', '2019 Honda Civic', 'bbbbbbbb-0002-4000-8000-000000000001');

select throws_ok($$
  insert into public.quotes (id, business_id, client_id, vehicle_id)
  values ('aaaaaaaa-0008-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'bbbbbbbb-0006-4000-8000-000000000001', 'aaaaaaaa-0007-4000-8000-000000000001');
$$, '23503', null,
  'A quote cannot be made for another business''s client');

select throws_ok($$
  insert into public.quotes (id, business_id, client_id, vehicle_id)
  values ('aaaaaaaa-0008-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0006-4000-8000-000000000001', 'bbbbbbbb-0007-4000-8000-000000000001');
$$, '23503', null,
  'A quote cannot be made for another business''s vehicle');

select throws_ok($$
  insert into public.quotes (id, business_id, client_id, vehicle_id)
  values ('aaaaaaaa-0008-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0006-4000-8000-000000000001', 'aaaaaaaa-0007-4000-8000-000000000002');
$$, '23503', null,
  'A quote cannot pair a client with a different client''s vehicle');

select lives_ok($$
  insert into public.quotes (id, business_id, client_id, vehicle_id)
  values ('aaaaaaaa-0008-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0006-4000-8000-000000000001', 'aaaaaaaa-0007-4000-8000-000000000001');
$$,
  'A quote for a client and their own vehicle is accepted');

insert into public.quotes (id, business_id, client_id, vehicle_id)
values ('bbbbbbbb-0008-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'bbbbbbbb-0006-4000-8000-000000000001', 'bbbbbbbb-0007-4000-8000-000000000001');
insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
  vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
  tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
values ('bbbbbbbb-0009-4000-8000-000000000001', 'bbbbbbbb-0000-4000-8000-000000000000', 'bbbbbbbb-0008-4000-8000-000000000001', 1, '2019 Honda Civic',
  'bbbbbbbb-0002-4000-8000-000000000001', 'Car', 30000, 0, 'Adjustment',
  5000, 1500, 31500, 120, null, null, null);

-- --------------------------------------------------------------------------
-- Quote totals, versions and approval
-- --------------------------------------------------------------------------

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'bbbbbbbb-0008-4000-8000-000000000001', 2, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, -5000, 'Adjustment',
    5000, 1250, 26250, 120, null, null, null);
$$, '23503', null,
  'A quote version cannot be added to another business''s quote');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 1, '2019 Honda Civic',
    'bbbbbbbb-0002-4000-8000-000000000001', 'Car', 30000, -5000, 'Adjustment',
    5000, 1250, 26250, 120, null, null, null);
$$, '23503', null,
  'A quote version cannot use another business''s vehicle size');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 1, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, -5000, 'Adjustment',
    5000, 1250, 31250, 120, null, null, null);
$$, '23514', null,
  'A total that ignores the discount is rejected');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 1, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, -5000, 'Adjustment',
    5000, 1250, 26251, 120, null, null, null);
$$, '23514', null,
  'A total that is one cent off is rejected');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 1, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, -5000, 'Adjustment',
    5000, 1250, 26250, null, null, null, null);
$$, '23502', null,
  'A quote version with no duration is rejected, because the job is scheduled from it');

select lives_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 1, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, -5000, 'Adjustment',
    5000, 1250, 26250, 120, null, null, null);
$$,
  '$300 less a $50 discount plus 5% tax totals $262.50');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 1, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, 5000, 'Adjustment',
    5000, 1750, 36750, 120, null, null, null);
$$, '23505', null,
  'Two versions of a quote cannot share a version number');

select lives_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 2, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, 5000, 'Adjustment',
    5000, 1750, 36750, 120, null, null, null);
$$,
  'Version 2 with a $50 extra charge plus 5% tax totals $367.50');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 3, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, -30001, 'Adjustment',
    5000, 0, -1, 120, null, null, null);
$$, '23514', null,
  'A discount bigger than the quote is rejected');

select lives_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 3, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, -30000, 'Adjustment',
    5000, 0, 0, 120, null, null, null);
$$,
  'A discount that makes the quote free is accepted');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000004', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 4, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, 0, 'Adjustment',
    (select tax_rate_millipercent from public.businesses where id = 'aaaaaaaa-0000-4000-8000-000000000000'), 1500, 31500, 120, null, null, null);
$$, '23514', null,
  'Charging tax while tax is off is rejected');

select lives_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000004', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 4, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, 0, 'Adjustment',
    (select tax_rate_millipercent from public.businesses where id = 'aaaaaaaa-0000-4000-8000-000000000000'), 0, 30000, 120, null, null, null);
$$,
  'A quote with tax off and no tax is accepted');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000005', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 5, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, 0, 'Adjustment',
    5000, 1500, 31500, 120, null, '2027-01-04 10:00+00', null);
$$, '23514', null,
  'An approval that does not say how it was given is rejected');

select throws_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000005', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 5, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, 0, 'Adjustment',
    5000, 1500, 31500, 120, null, null, 'verbal');
$$, '23514', null,
  'An approval method with no approval time is rejected');

select lives_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  values ('aaaaaaaa-0009-4000-8000-000000000005', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 5, '2019 Honda Civic',
    'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, 0, 'Adjustment',
    5000, 1500, 31500, 120, null, '2027-01-04 10:00+00', 'verbal');
$$,
  'The detailer can mark a version approved verbally without sending it');

-- --------------------------------------------------------------------------
-- Quote lines
-- --------------------------------------------------------------------------

select throws_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'bbbbbbbb-0009-4000-8000-000000000001', 'package', 'aaaaaaaa-0004-4000-8000-000000000001', null, 'Wash',
    '{}', 27900, 27900, 1, null, 27900, 30, 1);
$$, '23503', null,
  'A quote line cannot be added to another business''s quote');

select throws_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'package', 'bbbbbbbb-0004-4000-8000-000000000001', null, 'Wash',
    '{}', 27900, 27900, 1, null, 27900, 30, 1);
$$, '23503', null,
  'A quote line cannot use another business''s package');

select throws_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'package', 'aaaaaaaa-0004-4000-8000-000000000001', null, 'Wash',
    '{}', null, 0, 1, null, 0, 30, 1);
$$, '23514', null,
  'A package with no menu price cannot be quoted, at $0 or any price');

select lives_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'package', 'aaaaaaaa-0004-4000-8000-000000000001', null, 'Wash',
    '{}', 27900, 27900, 1, null, 27900, 30, 1);
$$,
  'A package with its menu price copied onto the line is accepted');

select throws_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'add_on', null, 'bbbbbbbb-0005-4000-8000-000000000001', 'Seat coating',
    '{}', 5000, 5000, 4, 'seat', 20000, 30, 2);
$$, '23503', null,
  'A quote line cannot use another business''s add-on');

select throws_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'add_on', null, 'aaaaaaaa-0005-4000-8000-000000000004', 'Seat coating',
    '{}', null, 5000, 4, 'seat', 20000, 30, 2);
$$, '23514', null,
  'An add-on line with no menu price is rejected');

select throws_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'add_on', null, 'aaaaaaaa-0005-4000-8000-000000000004', 'Seat coating',
    '{}', 5000, 5000, 4, 'seat', 5000, 30, 2);
$$, '23514', null,
  'Four seats at $50 cannot be charged as $50');

select lives_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'add_on', null, 'aaaaaaaa-0005-4000-8000-000000000004', 'Seat coating',
    '{}', 5000, 5000, 4, 'seat', 20000, 30, 2);
$$,
  'Four seats at $50 are charged as $200');

select throws_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'custom', null, null, 'Remove sap',
    '{}', 4550, 4550, 1, null, 4550, 30, 3);
$$, '23514', null,
  'A custom line that claims a menu price is rejected');

select throws_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'custom', null, null, 'Remove sap',
    '{}', null, 4550, 0, null, 0, 30, 3);
$$, '23514', null,
  'A line with a quantity of 0 is rejected');

select lives_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  values ('aaaaaaaa-0010-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'custom', null, null, 'Remove sap',
    '{}', null, 4550, 1, null, 4550, 30, 3);
$$,
  'A custom line with its own price and a quantity of 1 is accepted');

-- --------------------------------------------------------------------------
-- The default menu
-- --------------------------------------------------------------------------

select lives_ok($$
  select public.load_default_menu('cccccccc-0000-4000-8000-000000000000');
  select public.load_default_menu('dddddddd-0000-4000-8000-000000000000');
$$,
  'Two businesses can each start from the default menu');

select results_eq($$
  select name::text from public.vehicle_sizes where business_id = 'cccccccc-0000-4000-8000-000000000000' and archived_at is null order by position
$$, $$
  values ('Car'), ('SUV / Small Truck'), ('7-Seater SUV / Large Truck / Minivan')
$$,
  'The default sizes are Car, SUV / Small Truck, then 7-Seater SUV / Large Truck / Minivan');

select results_eq($$
  select p.name::text, s.position, pp.price_cents, pp.duration_minutes
  from public.package_prices pp
  join public.packages p on p.id = pp.package_id
  join public.menu_categories c on c.id = p.category_id
  join public.vehicle_sizes s on s.id = pp.vehicle_size_id
  where pp.business_id = 'cccccccc-0000-4000-8000-000000000000' and p.archived_at is null and c.archived_at is null
  order by p.name collate "C", s.position
$$, $$
  values
    ('Interior & Exterior Detail', 1, 32900, 180), ('Interior & Exterior Detail', 2, 37900, 210), ('Interior & Exterior Detail', 3, 41900, 260),
    ('Interior Deep Clean', 1, 25900, 150), ('Interior Deep Clean', 2, 29900, 180), ('Interior Deep Clean', 3, 32900, 210),
    ('Wash & Clay Bar Treatment', 1, 22900, 120), ('Wash & Clay Bar Treatment', 2, 27900, 150), ('Wash & Clay Bar Treatment', 3, 32900, 180)
$$,
  'The default packages have the right price and duration for every size');

select results_eq($$
  select a.name::text, a.price_type::text, a.price_cents
  from public.add_ons a
  join public.menu_categories c on c.id = a.category_id
  where a.business_id = 'cccccccc-0000-4000-8000-000000000000' and a.archived_at is null and c.archived_at is null
  order by a.name collate "C"
$$, $$
  values
    ('Child car seat cleaning', 'fixed', 2500),
    ('Engine bay detail', 'fixed', 7500),
    ('Excessive dirt / heavy soil', 'starting_at', 5000),
    ('Excessive pet hair removal', 'starting_at', 10000),
    ('Exterior glass ceramic coating', 'fixed', 9900),
    ('Exterior trim restoration', 'fixed', 5000),
    ('Headliner cleaning', 'fixed', 5000),
    ('Leather ceramic coating', 'per_unit', 5000),
    ('Leather cleaning and conditioning', 'fixed', 5000),
    ('Light pet hair removal', 'fixed', 5000),
    ('Steam cleaning', 'fixed', 5000),
    ('Wheel face ceramic coating', 'fixed', 9900),
    ('Windshield ceramic coating', 'fixed', 9900)
$$,
  'The default add-ons have the right names, price types and prices');

select is(
  (select lower(unit_name) from public.add_ons where business_id = 'cccccccc-0000-4000-8000-000000000000' and name = 'Leather ceramic coating'),
  'seat',
  'Leather ceramic coating is priced per seat');

select lives_ok($$
  update public.package_prices set price_cents = 99900 where business_id = 'dddddddd-0000-4000-8000-000000000000';
  update public.packages set name = name || ' (new)', included_lines = array['Changed'] where business_id = 'dddddddd-0000-4000-8000-000000000000';
  update public.add_ons set archived_at = now() where business_id = 'dddddddd-0000-4000-8000-000000000000';
  update public.vehicle_sizes set name = name || ' (new)' where business_id = 'dddddddd-0000-4000-8000-000000000000';
$$,
  'A business can customize its copy of the default menu');

select results_eq($$
  select p.name::text, s.position, pp.price_cents, pp.duration_minutes
  from public.package_prices pp
  join public.packages p on p.id = pp.package_id
  join public.menu_categories c on c.id = p.category_id
  join public.vehicle_sizes s on s.id = pp.vehicle_size_id
  where pp.business_id = 'cccccccc-0000-4000-8000-000000000000' and p.archived_at is null and c.archived_at is null
  order by p.name collate "C", s.position
$$, $$
  values
    ('Interior & Exterior Detail', 1, 32900, 180), ('Interior & Exterior Detail', 2, 37900, 210), ('Interior & Exterior Detail', 3, 41900, 260),
    ('Interior Deep Clean', 1, 25900, 150), ('Interior Deep Clean', 2, 29900, 180), ('Interior Deep Clean', 3, 32900, 210),
    ('Wash & Clay Bar Treatment', 1, 22900, 120), ('Wash & Clay Bar Treatment', 2, 27900, 150), ('Wash & Clay Bar Treatment', 3, 32900, 180)
$$,
  'One business''s edits do not change another business''s packages');

select results_eq($$
  select a.name::text, a.price_type::text, a.price_cents
  from public.add_ons a
  join public.menu_categories c on c.id = a.category_id
  where a.business_id = 'cccccccc-0000-4000-8000-000000000000' and a.archived_at is null and c.archived_at is null
  order by a.name collate "C"
$$, $$
  values
    ('Child car seat cleaning', 'fixed', 2500),
    ('Engine bay detail', 'fixed', 7500),
    ('Excessive dirt / heavy soil', 'starting_at', 5000),
    ('Excessive pet hair removal', 'starting_at', 10000),
    ('Exterior glass ceramic coating', 'fixed', 9900),
    ('Exterior trim restoration', 'fixed', 5000),
    ('Headliner cleaning', 'fixed', 5000),
    ('Leather ceramic coating', 'per_unit', 5000),
    ('Leather cleaning and conditioning', 'fixed', 5000),
    ('Light pet hair removal', 'fixed', 5000),
    ('Steam cleaning', 'fixed', 5000),
    ('Wheel face ceramic coating', 'fixed', 9900),
    ('Windshield ceramic coating', 'fixed', 9900)
$$,
  'One business''s edits do not change another business''s add-ons');

select lives_ok($$
  select public.load_default_menu('eeeeeeee-0000-4000-8000-000000000000')
$$,
  'A business can join after others have edited their menus');

select results_eq($$
  select p.name::text, s.position, pp.price_cents, pp.duration_minutes
  from public.package_prices pp
  join public.packages p on p.id = pp.package_id
  join public.menu_categories c on c.id = p.category_id
  join public.vehicle_sizes s on s.id = pp.vehicle_size_id
  where pp.business_id = 'eeeeeeee-0000-4000-8000-000000000000' and p.archived_at is null and c.archived_at is null
  order by p.name collate "C", s.position
$$, $$
  values
    ('Interior & Exterior Detail', 1, 32900, 180), ('Interior & Exterior Detail', 2, 37900, 210), ('Interior & Exterior Detail', 3, 41900, 260),
    ('Interior Deep Clean', 1, 25900, 150), ('Interior Deep Clean', 2, 29900, 180), ('Interior Deep Clean', 3, 32900, 210),
    ('Wash & Clay Bar Treatment', 1, 22900, 120), ('Wash & Clay Bar Treatment', 2, 27900, 150), ('Wash & Clay Bar Treatment', 3, 32900, 180)
$$,
  'A business that joins later still gets the original default packages');

select results_eq($$
  select name::text from public.vehicle_sizes where business_id = 'eeeeeeee-0000-4000-8000-000000000000' and archived_at is null order by position
$$, $$
  values ('Car'), ('SUV / Small Truck'), ('7-Seater SUV / Large Truck / Minivan')
$$,
  'A business that joins later still gets the original default sizes');

-- A double tap may be refused or ignored, but must not duplicate the menu.
do $$
begin
  perform public.load_default_menu('eeeeeeee-0000-4000-8000-000000000000');
exception when others then null;
end $$;

select results_eq($$
  select (select count(*)::integer from public.vehicle_sizes where business_id = 'eeeeeeee-0000-4000-8000-000000000000'),
    (select count(*)::integer from public.packages where business_id = 'eeeeeeee-0000-4000-8000-000000000000'),
    (select count(*)::integer from public.add_ons where business_id = 'eeeeeeee-0000-4000-8000-000000000000')
$$, $$
  values (3, 3, 13)
$$,
  'Loading the default menu twice does not duplicate it');

select throws_ok($$
  select public.load_default_menu('00000000-0000-4000-8000-000000000000')
$$, '23503', null,
  'The default menu cannot be loaded into a business that does not exist');

-- --------------------------------------------------------------------------
-- A full quote, from the menu to an on-site change
-- --------------------------------------------------------------------------

-- Coastal charges 5% tax. Its client has a Highlander, size SUV / Small Truck.
update public.businesses set tax_rate_millipercent = 5000 where id = 'cccccccc-0000-4000-8000-000000000000';
update public.packages set description = 'Our most popular detail', included_lines = array['Hand wash', 'Interior vacuum', 'Windows']
where business_id = 'cccccccc-0000-4000-8000-000000000000' and name = 'Interior & Exterior Detail';
insert into public.clients (id, business_id, phone, name) values ('cccccccc-0006-4000-8000-000000000001', 'cccccccc-0000-4000-8000-000000000000', '+16045550199', 'Priya');
insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id)
select 'cccccccc-0007-4000-8000-000000000001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0006-4000-8000-000000000001', '2021 Toyota Highlander, grey', id
from public.vehicle_sizes where business_id = 'cccccccc-0000-4000-8000-000000000000' and position = 2;
insert into public.quotes (id, business_id, client_id, vehicle_id) values ('cccccccc-0008-4000-8000-000000000001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0006-4000-8000-000000000001', 'cccccccc-0007-4000-8000-000000000001');

-- By hand, version 1:
--   Interior & Exterior Detail, $379 on the menu, edited to $359    35900   210 min
--   Leather ceramic coating, 4 seats at $50               20000    60 min
--   Heavy dirt, starts at $50, final price $120           12000    30 min
--   Custom line: remove tree sap, $45.50                   4550    15 min
--   Subtotal                                              72450   315 min
--   Discount $19.95                                       -1995
--   5% tax on 70455 = 3522.75, rounded                     3523
--   Total                                                 73978

select lives_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  select 'cccccccc-0009-4000-8000-000000000001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0008-4000-8000-000000000001', 1, v.description, s.id, s.name,
    72450, -1995, 'Returning client', b.tax_rate_millipercent, 3523, 73978, 315, '2027-01-04 09:00+00', null, null
  from public.vehicles v
  join public.vehicle_sizes s on s.id = v.vehicle_size_id
  join public.businesses b on b.id = v.business_id
  where v.id = 'cccccccc-0007-4000-8000-000000000001'
$$,
  'The detailer can save and send a quote with a discount and tax');

select lives_ok($$
  insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, name, description, included_lines,
    menu_price_cents, unit_price_cents, quantity, line_total_cents, duration_minutes, sort_order)
  select 'cccccccc-0010-4000-8000-000000000001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0009-4000-8000-000000000001', 'package', p.id, p.name, p.description, p.included_lines,
    pp.price_cents, 35900, 1, 35900, pp.duration_minutes, 1
  from public.packages p
  join public.package_prices pp on pp.package_id = p.id
  join public.vehicle_sizes s on s.id = pp.vehicle_size_id
  where p.business_id = 'cccccccc-0000-4000-8000-000000000000' and p.name = 'Interior & Exterior Detail' and s.position = 2;
  insert into public.quote_lines (id, business_id, quote_version_id, kind, add_on_id, name, included_lines,
    menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  select 'cccccccc-0010-4000-8000-000000000002', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0009-4000-8000-000000000001', 'add_on', id, name, '{}', price_cents, 5000, 4, unit_name, 20000, 60, 2
  from public.add_ons where business_id = 'cccccccc-0000-4000-8000-000000000000' and name = 'Leather ceramic coating';
  insert into public.quote_lines (id, business_id, quote_version_id, kind, add_on_id, name, included_lines,
    menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  select 'cccccccc-0010-4000-8000-000000000003', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0009-4000-8000-000000000001', 'add_on', id, name, '{}', price_cents, 12000, 1, unit_name, 12000, 30, 3
  from public.add_ons where business_id = 'cccccccc-0000-4000-8000-000000000000' and name = 'Excessive dirt / heavy soil';
  insert into public.quote_lines (id, business_id, quote_version_id, kind, name, included_lines,
    unit_price_cents, quantity, line_total_cents, duration_minutes, sort_order)
  values ('cccccccc-0010-4000-8000-000000000004', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0009-4000-8000-000000000001', 'custom', 'Remove tree sap', '{}', 4550, 1, 4550, 15, 4);
$$,
  'The quote can hold an edited package, a per-seat add-on, a final heavy dirt price and a custom line');

select results_eq($$
  select name::text, menu_price_cents, unit_price_cents, quantity, line_total_cents
  from public.quote_lines where quote_version_id = 'cccccccc-0009-4000-8000-000000000001' order by sort_order
$$, $$
  values
    ('Interior & Exterior Detail', 37900, 35900, 1, 35900),
    ('Leather ceramic coating', 5000, 5000, 4, 20000),
    ('Excessive dirt / heavy soil', 5000, 12000, 1, 12000),
    ('Remove tree sap', null, 4550, 1, 4550)
$$,
  'The quote keeps both the menu price and the price the detailer charged');

select lives_ok($$
  update public.quote_versions set approved_at = '2027-01-04 11:00+00', approval_method = 'link'
  where id = 'cccccccc-0009-4000-8000-000000000001'
$$,
  'The customer can approve the sent quote from the link');

-- On site the detailer finds pet hair. By hand, version 2:
--   Version 1 lines                                       72450   315 min
--   Pet hair, starts at $100, final price $150            15000    45 min
--   Subtotal                                              87450   360 min
--   Discount $19.95                                       -1995
--   5% tax on 85455 = 4272.75, rounded                     4273
--   Total                                                 89728

select lives_ok($$
  insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
    vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
    tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
  select 'cccccccc-0009-4000-8000-000000000002', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0008-4000-8000-000000000001', 2, v.description, s.id, s.name,
    87450, -1995, 'Returning client', b.tax_rate_millipercent, 4273, 89728, 360, null, '2027-01-05 17:00+00', 'verbal'
  from public.vehicles v
  join public.vehicle_sizes s on s.id = v.vehicle_size_id
  join public.businesses b on b.id = v.business_id
  where v.id = 'cccccccc-0007-4000-8000-000000000001';
  insert into public.quote_lines (business_id, quote_version_id, kind, package_id, add_on_id, name, description,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  select business_id, 'cccccccc-0009-4000-8000-000000000002', kind, package_id, add_on_id, name, description,
    included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order
  from public.quote_lines where quote_version_id = 'cccccccc-0009-4000-8000-000000000001';
  insert into public.quote_lines (id, business_id, quote_version_id, kind, add_on_id, name, included_lines,
    menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
  select 'cccccccc-0010-4000-8000-000000000005', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0009-4000-8000-000000000002', 'add_on', id, name, '{}', price_cents, 15000, 1, unit_name, 15000, 45, 5
  from public.add_ons where business_id = 'cccccccc-0000-4000-8000-000000000000' and name = 'Excessive pet hair removal';
$$,
  'An on-site change can be saved as version 2 and approved verbally');

select results_eq($$
  select v.version_number, v.total_cents, v.duration_minutes, v.approval_method::text,
    count(l.id)::integer, sum(l.line_total_cents)::integer, sum(l.duration_minutes)::integer
  from public.quote_versions v
  join public.quote_lines l on l.quote_version_id = v.id
  where v.quote_id = 'cccccccc-0008-4000-8000-000000000001'
  group by v.id, v.version_number, v.total_cents, v.duration_minutes, v.approval_method
  order by v.version_number
$$, $$
  values (1, 73978, 315, 'link', 4, 72450, 315), (2, 89728, 360, 'verbal', 5, 87450, 360)
$$,
  'Both versions stay in history, each with its own lines, total, duration and approval');

-- --------------------------------------------------------------------------
-- Later menu edits leave the quote alone
-- --------------------------------------------------------------------------

create temporary table quote_before_edits as select (select jsonb_build_object(
    'versions', (select jsonb_agg(to_jsonb(v) order by v.id) from public.quote_versions v where v.quote_id = 'cccccccc-0008-4000-8000-000000000001'),
    'lines', (select jsonb_agg(to_jsonb(l) order by l.id) from public.quote_lines l
      join public.quote_versions v on v.id = l.quote_version_id where v.quote_id = 'cccccccc-0008-4000-8000-000000000001'))) as saved;

select lives_ok($$
  update public.packages set name = 'Gold Detail', description = 'New text', included_lines = array['Wash only'], archived_at = now()
  where business_id = 'cccccccc-0000-4000-8000-000000000000' and name = 'Interior & Exterior Detail';
  update public.package_prices set price_cents = price_cents + 5000, duration_minutes = duration_minutes + 60 where business_id = 'cccccccc-0000-4000-8000-000000000000';
  update public.add_ons set name = name || ' (old)', price_cents = price_cents + 1000, duration_minutes = 90, archived_at = now() where business_id = 'cccccccc-0000-4000-8000-000000000000';
  update public.add_ons set unit_name = 'row' where business_id = 'cccccccc-0000-4000-8000-000000000000' and price_type = 'per_unit';
  update public.vehicle_sizes set name = 'Midsize', archived_at = now() where business_id = 'cccccccc-0000-4000-8000-000000000000' and position = 2;
  update public.menu_categories set name = name || ' (old)', archived_at = now() where business_id = 'cccccccc-0000-4000-8000-000000000000';
  update public.businesses set tax_rate_millipercent = 12000 where id = 'cccccccc-0000-4000-8000-000000000000';
  update public.vehicles set description = 'Sold' where id = 'cccccccc-0007-4000-8000-000000000001';
$$,
  'After sending a quote the business can still rename, reprice and hide its menu items');

select is(
  (select jsonb_build_object(
      'versions', (select jsonb_agg(to_jsonb(v) order by v.id) from public.quote_versions v where v.quote_id = 'cccccccc-0008-4000-8000-000000000001'),
      'lines', (select jsonb_agg(to_jsonb(l) order by l.id) from public.quote_lines l
        join public.quote_versions v on v.id = l.quote_version_id where v.quote_id = 'cccccccc-0008-4000-8000-000000000001'))),
  (select saved from quote_before_edits),
  'Both quote versions and every line are exactly as they were before the menu edits');

select results_eq($$
  select l.name::text, l.description::text, l.included_lines, l.duration_minutes, v.vehicle_size_name::text, v.vehicle_description::text
  from public.quote_lines l
  join public.quote_versions v on v.id = l.quote_version_id
  where l.id = 'cccccccc-0010-4000-8000-000000000001'
$$, $$
  values ('Interior & Exterior Detail', 'Our most popular detail', array['Hand wash', 'Interior vacuum', 'Windows'], 210,
    'SUV / Small Truck', '2021 Toyota Highlander, grey')
$$,
  'The sent quote still shows the original package, description, included lines, time and size');

select throws_ok($$
  delete from public.packages where id = (select package_id from public.quote_lines where id = 'cccccccc-0010-4000-8000-000000000001')
$$, '23503', null,
  'Deleting a package that is on a quote is rejected, though hiding it was accepted');

select throws_ok($$
  delete from public.add_ons where id = (select add_on_id from public.quote_lines where id = 'cccccccc-0010-4000-8000-000000000002')
$$, '23503', null,
  'Deleting an add-on that is on a quote is rejected, though hiding it was accepted');

select throws_ok($$
  delete from public.vehicle_sizes where id = (select vehicle_size_id from public.quote_versions where id = 'cccccccc-0009-4000-8000-000000000001')
$$, '23503', null,
  'Deleting a vehicle size that is on a quote is rejected, though hiding it was accepted');

-- --------------------------------------------------------------------------
-- Until S1-2 adds access rules, app users can read and write nothing
-- --------------------------------------------------------------------------

-- S1-2 will replace the signed-in half of this section with per-business access tests.
-- Tries a statement as a role, undoes it, and says what happened: 'refused', or 'done' and the row count.
create function pg_temp.attempt(as_role text, statement text) returns text language plpgsql as $$
declare
  affected bigint;
  outcome text;
begin
  begin
    execute format('set local role %I', as_role);
    execute statement;
    get diagnostics affected = row_count;
    outcome := 'done ' || affected;
    raise exception using errcode = 'ZZ001', message = 'undo';
  exception
    when insufficient_privilege then outcome := 'refused';
    when foreign_key_violation then outcome := 'allowed, but a link blocked it';
    when sqlstate 'ZZ001' then null;
  end;
  return outcome;
end $$;

-- Ann is signed in, and owns the business whose rows are tried.
select set_config('request.jwt.claims', '{"sub": "' || 'aaaaaaaa-0001-4000-8000-000000000001' || '", "role": "authenticated"}', true);

create temporary table app_tables (name text, add_row text);
insert into app_tables values
  ('businesses', $$insert into public.businesses (name, phone, etransfer_email) values ('New', '+16045550177', 'new@example.test')$$),
  ('memberships', $$insert into public.memberships (user_id, business_id, role) values ('aaaaaaaa-0001-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000000', 'owner')$$),
  ('clients', $$insert into public.clients (id, business_id, phone, name)
values ('aaaaaaaa-0006-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', '+16045550178', 'Client 9')$$),
  ('menu_categories', $$insert into public.menu_categories (id, business_id, name, sort_order)
values ('aaaaaaaa-0003-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', 'New', 9)$$),
  ('vehicle_sizes', $$insert into public.vehicle_sizes (id, business_id, name, position)
values ('aaaaaaaa-0002-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', 'New', 60)$$),
  ('packages', $$insert into public.packages (id, business_id, category_id, name, description, included_lines, sort_order)
values ('aaaaaaaa-0004-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000002', 'Wash', 'Inside and out', array['Hand wash', 'Vacuum'], 9)$$),
  ('package_prices', $$insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0004-4000-8000-000000000002', 'aaaaaaaa-0002-4000-8000-000000000001', 27900, 150)$$),
  ('add_ons', $$insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes, sort_order)
values ('aaaaaaaa-0005-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0003-4000-8000-000000000002', 'Extra 9', 'fixed', 2500, null, null, 9)$$),
  ('vehicles', $$insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id)
values ('aaaaaaaa-0007-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0006-4000-8000-000000000001', '2019 Honda Civic', 'aaaaaaaa-0002-4000-8000-000000000001')$$),
  ('quotes', $$insert into public.quotes (id, business_id, client_id, vehicle_id)
values ('aaaaaaaa-0008-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0006-4000-8000-000000000001', 'aaaaaaaa-0007-4000-8000-000000000001')$$),
  ('quote_versions', $$insert into public.quote_versions (id, business_id, quote_id, version_number, vehicle_description,
  vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, adjustment_note,
  tax_rate_millipercent, tax_cents, total_cents, duration_minutes, sent_at, approved_at, approval_method)
values ('aaaaaaaa-0009-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0008-4000-8000-000000000001', 50, '2019 Honda Civic',
  'aaaaaaaa-0002-4000-8000-000000000001', 'Car', 30000, 0, 'Adjustment',
  5000, 1500, 31500, 120, null, null, null)$$),
  ('quote_lines', $$insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name,
  included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes, sort_order)
values ('aaaaaaaa-0010-4000-8000-000000000009', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0009-4000-8000-000000000001', 'custom', null, null, 'New',
  '{}', null, 1000, 1, null, 1000, 30, 9)$$);

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('postgres', 'select 1 from public.' || name || ' limit 1') <> 'done 1'),
  null,
  'Check of the checks: with full access every table has a row to read');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('postgres', add_row) <> 'done 1'),
  null,
  'Check of the checks: with full access a row can be added to every table');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('postgres', 'update public.' || name || case name when 'businesses' then ' set name = name' else ' set business_id = business_id' end) in ('refused', 'done 0')),
  null,
  'Check of the checks: with full access every table can be edited');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('authenticated', 'select 1 from public.' || name || ' limit 1') not in ('refused', 'done 0')),
  null,
  'A signed-in owner cannot read any table');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('authenticated', add_row) <> 'refused'),
  null,
  'A signed-in owner cannot add a row to any table');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('authenticated', 'update public.' || name || case name when 'businesses' then ' set name = name' else ' set business_id = business_id' end) not in ('refused', 'done 0')),
  null,
  'A signed-in owner cannot edit any table');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('authenticated', 'delete from public.' || name) not in ('refused', 'done 0')),
  null,
  'A signed-in owner cannot delete from any table');

select is(
  pg_temp.attempt('authenticated', 'truncate public.quote_lines'),
  'refused',
  'A signed-in owner cannot empty the quote lines table');

select is(
  pg_temp.attempt('authenticated', 'select public.load_default_menu(''' || '99999999-0000-4000-8000-000000000000' || ''')'),
  'refused',
  'A signed-in owner cannot load the default menu into a business');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('anon', 'select 1 from public.' || name || ' limit 1') not in ('refused', 'done 0')),
  null,
  'A signed-out visitor cannot read any table');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('anon', add_row) <> 'refused'),
  null,
  'A signed-out visitor cannot add a row to any table');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('anon', 'update public.' || name || case name when 'businesses' then ' set name = name' else ' set business_id = business_id' end) not in ('refused', 'done 0')),
  null,
  'A signed-out visitor cannot edit any table');

select is(
  (select string_agg(name, ', ') from app_tables where pg_temp.attempt('anon', 'delete from public.' || name) not in ('refused', 'done 0')),
  null,
  'A signed-out visitor cannot delete from any table');

select is(
  pg_temp.attempt('anon', 'truncate public.quote_lines'),
  'refused',
  'A signed-out visitor cannot empty the quote lines table');

select is(
  pg_temp.attempt('anon', 'select public.load_default_menu(''' || '99999999-0000-4000-8000-000000000000' || ''')'),
  'refused',
  'A signed-out visitor cannot load the default menu into a business');

select is(
  pg_temp.attempt('postgres', 'select public.load_default_menu(''' || '99999999-0000-4000-8000-000000000000' || ''')'),
  'done 1',
  'With full access the same default menu call works');

select * from finish();
rollback;
