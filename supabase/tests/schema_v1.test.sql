begin;
create extension if not exists pgtap with schema extensions;
select no_plan();

insert into public.businesses (id, name) values
  ('a0000000-0000-0000-0000-000000000000', 'Business A'),
  ('b0000000-0000-0000-0000-000000000000', 'Business B');

-- The default menu
select lives_ok($$select public.load_default_menu(id) from public.businesses$$, 'two businesses can each load the default menu');
select results_eq(
  $$select c.name, p.name, array_agg(pp.price_cents order by s.position), array_agg(pp.duration_minutes order by s.position)
    from public.menu_categories c
    left join public.packages p on p.category_id = c.id
    left join public.package_prices pp on pp.package_id = p.id
    left join public.vehicle_sizes s on s.id = pp.vehicle_size_id
    where c.business_id = 'a0000000-0000-0000-0000-000000000000'
    group by c.id, p.id order by c.sort_order$$,
  $$values ('Interior', 'Interior Deep Clean', array[null::integer], array[null::integer]),
           ('Exterior', 'Wash & Clay Bar Treatment', array[22900, 27900, 32900], array[120, 150, 180]),
           ('Interior & Exterior', 'Interior & Exterior Detail', array[32900, 37900, 41900], array[180, 210, 260]),
           ('Add-ons', null, array[null::integer], array[null::integer])$$,
  'each default category has the right package, and Interior Deep Clean is not priced yet');
select results_eq(
  $$select price_type::text, count(*), sum(price_cents) from public.add_ons where business_id = 'a0000000-0000-0000-0000-000000000000' group by price_type order by price_type$$,
  $$values ('fixed', 10::bigint, 64700::bigint), ('per_unit', 1::bigint, 5000::bigint), ('starting_at', 2::bigint, 15000::bigint)$$,
  'the default add-ons have the right prices and price types');
select results_eq(
  $$select name, included_lines from public.packages where business_id = 'a0000000-0000-0000-0000-000000000000' order by name collate "C"$$,
  $$values
    ('Interior & Exterior Detail', array['Thorough interior vacuum, seats, mats and trunk', 'Dash, console, panels, vents, cracks and crevices', 'Interior trim protected; interior glass cleaned', 'Foam wash, detailed wheels, tires and wheel wells', 'Bug and grime removal, premium paint sealant and tire dressing', 'Steam cleaning, extraction, heavy stains and excessive pet hair cost extra']),
    ('Interior Deep Clean', array['Thorough vacuum, floor mats, seats and interior surfaces', 'Dash, console, door panels and interior glass', 'Full steam cleaning', 'Detailed cracks, crevices and high-touch areas', 'Deeper mat cleaning and spot treatment of minor stains']),
    ('Wash & Clay Bar Treatment', array['Foam pre-soak and hand wash; wheels, tires and wheel wells', 'Bug, road grime, iron and fallout removal', 'Clay bar paint decontamination', 'Exterior glass, trim and tire dressing', 'Premium paint sealant and final inspection'])$$,
  'the default packages say what''s included');
select throws_ok($$select public.load_default_menu('a0000000-0000-0000-0000-000000000000')$$, '23505', null, 'the default menu can''t be loaded twice');
select ok(not has_function_privilege('anon', 'public.load_default_menu(uuid)', 'execute'), 'signed-out visitors can''t load a menu');

-- Fixed ids for the tests below
insert into public.vehicle_sizes (id, business_id, name, position) values
  ('a7000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'SUV', 11),
  ('a8000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Cargo van', 12),
  ('b7000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'SUV', 11);
insert into public.menu_categories (id, business_id, name) values
  ('ac000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Interior'),
  ('bc000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'Interior');
insert into public.packages (id, business_id, category_id, name, included_lines) values
  ('a9000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'ac000000-0000-0000-0000-000000000000', 'Interior only', '{Vacuum,Windows}'),
  ('b9000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'bc000000-0000-0000-0000-000000000000', 'Interior only', '{}');
insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes) values
  ('a0000000-0000-0000-0000-000000000000', 'a9000000-0000-0000-0000-000000000000', 'a7000000-0000-0000-0000-000000000000', 20000, 120);
insert into public.add_ons (id, business_id, category_id, name, price_type, price_cents, unit_name, duration_minutes) values
  ('a3000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'ac000000-0000-0000-0000-000000000000', 'Seat coating', 'per_unit', 5000, 'seat', 15),
  ('b3000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'bc000000-0000-0000-0000-000000000000', 'Seat coating', 'per_unit', 9000, 'seat', 15);
insert into public.clients (id, business_id, phone) values
  ('a1000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', '+16045550101'),
  ('b1000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', '+16045550101');
insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id) values
  ('a2000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a1000000-0000-0000-0000-000000000000', 'Honda CR-V', 'a7000000-0000-0000-0000-000000000000');
insert into public.quotes (id, business_id, client_id, vehicle_id) values
  ('a4000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a1000000-0000-0000-0000-000000000000', 'a2000000-0000-0000-0000-000000000000');
insert into public.quote_versions (id, business_id, quote_id, vehicle_description, vehicle_size_id, vehicle_size_name, subtotal_cents, adjustment_cents, tax_rate_millipercent, tax_cents, total_cents, duration_minutes) values
  ('a5000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a4000000-0000-0000-0000-000000000000', 'Honda CR-V', 'a7000000-0000-0000-0000-000000000000', 'SUV', 40000, -2000, 5000, 1900, 39900, 180);
insert into public.quote_lines (id, business_id, quote_version_id, kind, package_id, add_on_id, name, included_lines, menu_price_cents, unit_price_cents, quantity, unit_name, line_total_cents, duration_minutes) values
  ('a6000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a5000000-0000-0000-0000-000000000000', 'package', 'a9000000-0000-0000-0000-000000000000', null, 'Interior only', '{Vacuum,Windows}', 20000, 20000, 1, null, 20000, 120),
  ('a6100000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a5000000-0000-0000-0000-000000000000', 'add_on', null, 'a3000000-0000-0000-0000-000000000000', 'Seat coating', '{}', 5000, 5000, 4, 'seat', 20000, 60);

select pass('the same phone number can be a client of two businesses');

-- Safe defaults
select is_empty(
  $$select relname from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity$$,
  'every table has row level security on');
select is_empty(
  $$select table_name, column_name from information_schema.columns where table_schema = 'public' and column_name like '%\_cents' and data_type <> 'integer'$$,
  'all money columns are whole numbers');
select is((select tax_rate_millipercent from public.businesses where name = 'Business A'), 0, 'tax is off by default');

-- Phone numbers
select throws_ok($$insert into public.clients (business_id, phone) values ('a0000000-0000-0000-0000-000000000000', '604-555-0199')$$, '23514', null, 'a phone number in another format is rejected');
select throws_ok($$insert into public.clients (business_id, phone) values ('a0000000-0000-0000-0000-000000000000', '+16045550101')$$, '23505', null, 'a business can''t have the same phone number twice');

-- Vehicle sizes
select throws_ok($$insert into public.vehicle_sizes (business_id, name, position) values ('a0000000-0000-0000-0000-000000000000', 'suv ', 13)$$, '23505', null, 'the same size name twice is rejected, whatever the capitals');
select throws_ok($$insert into public.vehicle_sizes (business_id, name, position) values ('a0000000-0000-0000-0000-000000000000', 'One more', 101)$$, '23514', null, 'a size past the 100th place is rejected');
select lives_ok($$update public.vehicle_sizes set position = 23 - position where business_id = 'a0000000-0000-0000-0000-000000000000' and position in (11, 12)$$, 'two sizes can swap places');
select lives_ok($$update public.vehicle_sizes set archived_at = now() where id = 'a8000000-0000-0000-0000-000000000000'$$, 'a size can be hidden');
select lives_ok($$insert into public.vehicle_sizes (business_id, name, position) values ('a0000000-0000-0000-0000-000000000000', 'Cargo van', 13)$$, 'a hidden size''s name can be used again');
select throws_ok($$delete from public.vehicle_sizes where id = 'a7000000-0000-0000-0000-000000000000'$$, '23503', null, 'a size in use can''t be deleted');

-- A missing price can't become $0
select throws_ok($$insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes) values ('a0000000-0000-0000-0000-000000000000', 'a9000000-0000-0000-0000-000000000000', 'a8000000-0000-0000-0000-000000000000', 0, 60)$$, '23514', null, 'a package price of $0 is rejected');
select throws_ok($$insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents) values ('a0000000-0000-0000-0000-000000000000', 'a9000000-0000-0000-0000-000000000000', 'a8000000-0000-0000-0000-000000000000', 100)$$, '23502', null, 'a package price needs a duration');
select throws_ok($$insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes) values ('a0000000-0000-0000-0000-000000000000', 'a9000000-0000-0000-0000-000000000000', 'a7000000-0000-0000-0000-000000000000', 1, 60)$$, '23505', null, 'a package has one price for each size');
select throws_ok($$update public.quote_lines set unit_price_cents = 0, line_total_cents = 0 where kind = 'package'$$, '23514', null, 'a package can''t be quoted at $0');
select throws_ok($$update public.quote_lines set duration_minutes = null where kind = 'package'$$, '23514', null, 'a package can''t be quoted without a duration');

-- Add-ons
select throws_ok($$update public.add_ons set unit_name = null where id = 'a3000000-0000-0000-0000-000000000000'$$, '23514', null, 'a per-unit add-on must say what the unit is');
select throws_ok($$update public.add_ons set price_type = 'fixed' where id = 'a3000000-0000-0000-0000-000000000000'$$, '23514', null, 'a fixed add-on can''t have a unit');
select throws_ok($$update public.add_ons set price_cents = 0 where id = 'a3000000-0000-0000-0000-000000000000'$$, '23514', null, 'an add-on price of $0 is rejected');

-- Nothing can point at another business's rows
select throws_ok($$insert into public.packages (business_id, category_id, name) values ('a0000000-0000-0000-0000-000000000000', 'bc000000-0000-0000-0000-000000000000', 'X')$$, '23503', null, 'a package can''t use another business''s category');
select throws_ok($$insert into public.add_ons (business_id, category_id, name, price_cents) values ('a0000000-0000-0000-0000-000000000000', 'bc000000-0000-0000-0000-000000000000', 'X', 100)$$, '23503', null, 'an add-on can''t use another business''s category');
select throws_ok($$insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes) values ('a0000000-0000-0000-0000-000000000000', 'a9000000-0000-0000-0000-000000000000', 'b7000000-0000-0000-0000-000000000000', 1, 60)$$, '23503', null, 'a price can''t use another business''s size');
select throws_ok($$insert into public.package_prices (business_id, package_id, vehicle_size_id, price_cents, duration_minutes) values ('a0000000-0000-0000-0000-000000000000', 'b9000000-0000-0000-0000-000000000000', 'a7000000-0000-0000-0000-000000000000', 1, 60)$$, '23503', null, 'a price can''t use another business''s package');
select throws_ok($$insert into public.vehicles (business_id, client_id, description, vehicle_size_id) values ('a0000000-0000-0000-0000-000000000000', 'b1000000-0000-0000-0000-000000000000', 'Car', 'a7000000-0000-0000-0000-000000000000')$$, '23503', null, 'a vehicle can''t belong to another business''s client');
select throws_ok($$insert into public.quotes (business_id, client_id, vehicle_id) values ('b0000000-0000-0000-0000-000000000000', 'b1000000-0000-0000-0000-000000000000', 'a2000000-0000-0000-0000-000000000000')$$, '23503', null, 'a quote can''t use another business''s vehicle');
select throws_ok($$insert into public.quote_versions (business_id, quote_id, version_number, vehicle_description, vehicle_size_id, vehicle_size_name) values ('b0000000-0000-0000-0000-000000000000', 'a4000000-0000-0000-0000-000000000000', 2, 'Car', 'b7000000-0000-0000-0000-000000000000', 'SUV')$$, '23503', null, 'a version can''t be added to another business''s quote');
select throws_ok($$update public.quote_versions set vehicle_size_id = 'b7000000-0000-0000-0000-000000000000'$$, '23503', null, 'a quote can''t use another business''s size');
select throws_ok($$update public.quote_lines set package_id = 'b9000000-0000-0000-0000-000000000000' where kind = 'package'$$, '23503', null, 'a line can''t use another business''s package');
select throws_ok($$update public.quote_lines set add_on_id = 'b3000000-0000-0000-0000-000000000000' where kind = 'add_on'$$, '23503', null, 'a line can''t use another business''s add-on');

-- Quote lines
select throws_ok($$update public.quote_lines set quantity = 5 where kind = 'add_on'$$, '23514', null, 'a line total that doesn''t add up is rejected');
select lives_ok($$update public.quote_lines set unit_price_cents = 4500, line_total_cents = 18000 where kind = 'add_on'$$, 'the detailer can change a line''s price');
select lives_ok($$insert into public.quote_lines (business_id, quote_version_id, kind, name, unit_price_cents, line_total_cents) values ('a0000000-0000-0000-0000-000000000000', 'a5000000-0000-0000-0000-000000000000', 'custom', 'Sap removal', 3000, 3000)$$, 'the detailer can add a custom line');
select throws_ok($$insert into public.quote_lines (business_id, quote_version_id, kind, name, menu_price_cents, unit_price_cents, line_total_cents, duration_minutes) values ('a0000000-0000-0000-0000-000000000000', 'a5000000-0000-0000-0000-000000000000', 'package', 'No source', 100, 100, 100, 60)$$, '23514', null, 'a package line must say which package it came from');

-- Quote totals and versions
select throws_ok($$update public.quote_versions set total_cents = 1$$, '23514', null, 'a total that doesn''t add up is rejected');
select throws_ok($$update public.quote_versions set adjustment_cents = -41000, total_cents = 900$$, '23514', null, 'a discount bigger than the subtotal is rejected');
select lives_ok($$update public.quote_versions set adjustment_cents = 2000, adjustment_note = 'Long drive', total_cents = 43900$$, 'an extra charge at the end is accepted');
select throws_ok($$insert into public.quote_versions (business_id, quote_id, version_number, vehicle_description, vehicle_size_id, vehicle_size_name) values ('a0000000-0000-0000-0000-000000000000', 'a4000000-0000-0000-0000-000000000000', 1, 'Honda CR-V', 'a7000000-0000-0000-0000-000000000000', 'SUV')$$, '23505', null, 'a quote can''t have the same version number twice');
select lives_ok($$insert into public.quote_versions (business_id, quote_id, version_number, vehicle_description, vehicle_size_id, vehicle_size_name) values ('a0000000-0000-0000-0000-000000000000', 'a4000000-0000-0000-0000-000000000000', 2, 'Honda CR-V', 'a7000000-0000-0000-0000-000000000000', 'SUV')$$, 'an on-site change can add a second version');
select is((select total_cents from public.quote_versions where version_number = 1), 43900, 'the first version stays as it was');
select throws_ok($$update public.quote_versions set approved_at = now()$$, '23514', null, 'an approval must say how it was given');
select throws_ok($$update public.quote_versions set approved_at = now(), approval_method = 'link'$$, '23514', null, 'a draft can''t be approved by link');
select lives_ok($$update public.quote_versions set approved_at = now(), approval_method = 'verbal'$$, 'a draft can be approved verbally');

-- Names, lists and amounts that make no sense
select throws_ok($$update public.vehicle_sizes set name = '  ' where id = (select id from public.vehicle_sizes where business_id = 'a0000000-0000-0000-0000-000000000000' limit 1)$$, '23514', null, 'a blank vehicle size name is rejected');
select throws_ok($$update public.menu_categories set name = '  ' where id = (select id from public.menu_categories where business_id = 'a0000000-0000-0000-0000-000000000000' limit 1)$$, '23514', null, 'a blank category name is rejected');
select throws_ok($$update public.packages set name = '  ' where id = (select id from public.packages where business_id = 'a0000000-0000-0000-0000-000000000000' limit 1)$$, '23514', null, 'a blank package name is rejected');
select throws_ok($$update public.add_ons set name = '  ' where id = (select id from public.add_ons where business_id = 'a0000000-0000-0000-0000-000000000000' limit 1)$$, '23514', null, 'a blank add-on name is rejected');
select throws_ok($$update public.quote_lines set name = '  ' where id = (select id from public.quote_lines where business_id = 'a0000000-0000-0000-0000-000000000000' limit 1)$$, '23514', null, 'a blank quote line name is rejected');
select throws_ok($$update public.packages set included_lines = array['Vacuum', null] where id = 'a9000000-0000-0000-0000-000000000000'$$, '23514', null, 'an empty "What''s included" line is rejected');
select throws_ok($$update public.quote_versions set duration_minutes = -1$$, '23514', null, 'a negative job length is rejected');
select throws_ok($$update public.quote_lines set unit_price_cents = -3000, line_total_cents = -3000 where kind = 'custom'$$, '23514', null, 'a negative line price is rejected, so a discount goes in the adjustment');
select lives_ok($$update public.quote_lines set unit_price_cents = 0, line_total_cents = 0 where kind = 'custom'$$, 'a custom line can be free');

-- Menu changes leave the quote alone
update public.packages set name = 'Renamed', included_lines = '{}', archived_at = now() where id = 'a9000000-0000-0000-0000-000000000000';
update public.package_prices set price_cents = 1, duration_minutes = 1 where package_id = 'a9000000-0000-0000-0000-000000000000';
update public.vehicle_sizes set name = 'Crossover' where id = 'a7000000-0000-0000-0000-000000000000';
select results_eq(
  $$select name, included_lines, line_total_cents, duration_minutes from public.quote_lines where kind = 'package'$$,
  $$values ('Interior only', '{Vacuum,Windows}'::text[], 20000, 120)$$,
  'editing and hiding a package doesn''t change a quote');
select is((select vehicle_size_name from public.quote_versions where version_number = 1), 'SUV', 'renaming a size doesn''t change a quote');
select throws_ok($$delete from public.packages where id = 'a9000000-0000-0000-0000-000000000000'$$, '23503', null, 'a quoted package can''t be deleted');

-- Deleting
select throws_ok($$delete from public.clients where id = 'a1000000-0000-0000-0000-000000000000'$$, '23503', null, 'a client with vehicles can''t be deleted');
select lives_ok($$delete from public.businesses where id = 'a0000000-0000-0000-0000-000000000000'$$, 'a whole business can be deleted');
select is((select count(*) from public.quote_lines), 0::bigint, 'deleting a business removes its quotes too');

select * from finish();
rollback;
