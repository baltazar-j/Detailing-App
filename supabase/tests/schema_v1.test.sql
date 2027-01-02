begin;
create extension if not exists pgtap with schema extensions;
select plan(37);

insert into public.businesses (id, name) values
  ('a0000000-0000-0000-0000-000000000000', 'Business A'),
  ('b0000000-0000-0000-0000-000000000000', 'Business B');
insert into public.clients (id, business_id, phone) values
  ('a1000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', '+16045550101'),
  ('b1000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', '+16045550101');
insert into public.vehicle_sizes (id, business_id, name, position) values
  ('a7000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'SUV', 1),
  ('a8000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Truck or van', 2),
  ('b7000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'SUV', 1);
insert into public.vehicles (id, business_id, client_id, description, vehicle_size_id) values
  ('a2000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a1000000-0000-0000-0000-000000000000', 'Honda CR-V', 'a7000000-0000-0000-0000-000000000000');
insert into public.catalog_items (id, business_id, kind, name, price_cents) values
  ('a3000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'add_on', 'Pet hair removal', 4000),
  ('b3000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'add_on', 'Pet hair removal', 9000);
insert into public.catalog_items (id, business_id, kind, name) values
  ('a9000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'package', 'Full detail');
insert into public.package_prices (business_id, catalog_item_id, vehicle_size_id, price_cents) values
  ('a0000000-0000-0000-0000-000000000000', 'a9000000-0000-0000-0000-000000000000', 'a7000000-0000-0000-0000-000000000000', 25000);
insert into public.quotes (id, business_id, client_id, vehicle_id) values
  ('a4000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a1000000-0000-0000-0000-000000000000', 'a2000000-0000-0000-0000-000000000000');
insert into public.quote_versions (id, business_id, quote_id, vehicle_description, vehicle_size_name, subtotal_cents, adjustment_cents, tax_rate_millipercent, tax_cents, total_cents) values
  ('a5000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a4000000-0000-0000-0000-000000000000', 'Honda CR-V', 'SUV', 29000, -1000, 5000, 1400, 29400);
insert into public.quote_lines (id, business_id, quote_version_id, catalog_item_id, kind, name, catalog_price_cents, price_cents) values
  ('a6000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'a5000000-0000-0000-0000-000000000000', 'a3000000-0000-0000-0000-000000000000', 'add_on', 'Pet hair removal', 4000, 4500);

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

-- Catalog prices
select throws_ok($$insert into public.catalog_items (business_id, kind, name, price_cents) values ('a0000000-0000-0000-0000-000000000000', 'package', 'One price', 20000)$$, '23514', null, 'a package can''t have a single price for all sizes');
select throws_ok($$insert into public.catalog_items (business_id, kind, name) values ('a0000000-0000-0000-0000-000000000000', 'add_on', 'No price')$$, '23514', null, 'an add-on with no price is rejected');
select throws_ok($$insert into public.catalog_items (business_id, kind, name, price_cents) values ('a0000000-0000-0000-0000-000000000000', 'add_on', 'Negative', -1)$$, '23514', null, 'a negative price is rejected');

-- Vehicle sizes
select lives_ok($$insert into public.vehicle_sizes (business_id, name, position) values ('a0000000-0000-0000-0000-000000000000', 'Cargo van', 3)$$, 'a business can add its own size');
select throws_ok($$insert into public.vehicle_sizes (business_id, name, position) values ('a0000000-0000-0000-0000-000000000000', 'suv ', 4)$$, '23505', null, 'the same size name twice is rejected, whatever the capitals');
select lives_ok($$insert into public.vehicle_sizes (business_id, name, position) select 'a0000000-0000-0000-0000-000000000000', 'Size ' || n, n from generate_series(4, 100) n$$, 'a business can have 100 sizes');
select throws_ok($$insert into public.vehicle_sizes (business_id, name, position) values ('a0000000-0000-0000-0000-000000000000', 'One more', 101)$$, '23514', null, 'a 101st size is rejected');
select lives_ok($$update public.vehicle_sizes set position = 3 - position where business_id = 'a0000000-0000-0000-0000-000000000000' and position in (1, 2)$$, 'two sizes can swap places');
select throws_ok($$insert into public.package_prices (business_id, catalog_item_id, vehicle_size_id, price_cents) values ('a0000000-0000-0000-0000-000000000000', 'a9000000-0000-0000-0000-000000000000', 'b7000000-0000-0000-0000-000000000000', 1)$$, '23503', null, 'a price can''t use another business''s size');
select throws_ok($$insert into public.package_prices (business_id, catalog_item_id, vehicle_size_id, price_cents) values ('a0000000-0000-0000-0000-000000000000', 'a9000000-0000-0000-0000-000000000000', 'a7000000-0000-0000-0000-000000000000', 1)$$, '23505', null, 'a package has one price for each size');

-- Nothing can point at another business's rows
select throws_ok($$insert into public.vehicles (business_id, client_id, description) values ('a0000000-0000-0000-0000-000000000000', 'b1000000-0000-0000-0000-000000000000', 'Car')$$, '23503', null, 'a vehicle can''t belong to another business''s client');
select throws_ok($$insert into public.quotes (business_id, client_id, vehicle_id) values ('b0000000-0000-0000-0000-000000000000', 'b1000000-0000-0000-0000-000000000000', 'a2000000-0000-0000-0000-000000000000')$$, '23503', null, 'a quote can''t use another business''s vehicle');
select throws_ok($$insert into public.quote_versions (business_id, quote_id, version_number, vehicle_description, vehicle_size_name) values ('b0000000-0000-0000-0000-000000000000', 'a4000000-0000-0000-0000-000000000000', 2, 'Car', 'SUV')$$, '23503', null, 'a version can''t be added to another business''s quote');
select throws_ok($$insert into public.quote_lines (business_id, quote_version_id, catalog_item_id, kind, name, price_cents) values ('a0000000-0000-0000-0000-000000000000', 'a5000000-0000-0000-0000-000000000000', 'b3000000-0000-0000-0000-000000000000', 'add_on', 'Theirs', 100)$$, '23503', null, 'a line can''t use another business''s catalog item');

-- Quote totals and versions
select throws_ok($$update public.quote_versions set total_cents = 1$$, '23514', null, 'a total that doesn''t add up is rejected');
select throws_ok($$update public.quote_versions set adjustment_cents = -30000, total_cents = 400$$, '23514', null, 'a discount bigger than the subtotal is rejected');
select throws_ok($$insert into public.quote_versions (business_id, quote_id, version_number, vehicle_description, vehicle_size_name) values ('a0000000-0000-0000-0000-000000000000', 'a4000000-0000-0000-0000-000000000000', 1, 'Honda CR-V', 'SUV')$$, '23505', null, 'a quote can''t have the same version number twice');
select throws_ok($$update public.quote_versions set approved_at = now()$$, '23514', null, 'an approval must say how it was given');
select throws_ok($$update public.quote_versions set approved_at = now(), approval_method = 'link'$$, '23514', null, 'a draft can''t be approved by link');
select lives_ok($$update public.quote_versions set approved_at = now(), approval_method = 'verbal'$$, 'a draft can be approved verbally');
select throws_ok($$insert into public.quote_lines (business_id, quote_version_id, kind, name, price_cents, is_selected) values ('a0000000-0000-0000-0000-000000000000', 'a5000000-0000-0000-0000-000000000000', 'package', 'Full detail', 25000, false)$$, '23514', null, 'only add-ons can be switched off');

-- The operator's change at the end
select lives_ok($$update public.quote_versions set adjustment_cents = 2000, adjustment_note = 'Very muddy', total_cents = 32400$$, 'an extra charge at the end is accepted');
select lives_ok($$update public.quote_versions set adjustment_cents = -2000, adjustment_note = 'Repeat customer', total_cents = 28400$$, 'a discount at the end is accepted');

-- Later changes leave the quote alone
update public.catalog_items set name = 'Renamed', price_cents = 1 where id = 'a3000000-0000-0000-0000-000000000000';
select results_eq($$select name, price_cents from public.quote_lines where id = 'a6000000-0000-0000-0000-000000000000'$$, $$values ('Pet hair removal', 4500)$$, 'editing the catalog doesn''t change a quote line');
delete from public.catalog_items where id = 'a3000000-0000-0000-0000-000000000000';
select results_eq($$select catalog_item_id, business_id, price_cents from public.quote_lines where id = 'a6000000-0000-0000-0000-000000000000'$$, $$values (null::uuid, 'a0000000-0000-0000-0000-000000000000'::uuid, 4500)$$, 'deleting a catalog item keeps the quote line');

update public.vehicle_sizes set name = 'Crossover' where id = 'a7000000-0000-0000-0000-000000000000';
select is((select vehicle_size_name from public.quote_versions), 'SUV', 'renaming a size doesn''t change a quote');
select lives_ok($$delete from public.vehicle_sizes where id = 'a7000000-0000-0000-0000-000000000000'$$, 'a size in use can be deleted');
select is((select count(*) from public.package_prices), 0::bigint, 'deleting a size removes its prices');
select results_eq($$select v.description, v.vehicle_size_id, q.vehicle_size_name from public.vehicles v, public.quote_versions q$$, $$values ('Honda CR-V', null::uuid, 'SUV')$$, 'deleting a size keeps its vehicles and quotes');

-- Deleting
select throws_ok($$delete from public.clients where id = 'a1000000-0000-0000-0000-000000000000'$$, '23503', null, 'a client with vehicles can''t be deleted');
delete from public.businesses where id = 'a0000000-0000-0000-0000-000000000000';
select is((select count(*) from public.quote_lines), 0::bigint, 'deleting a business removes its quotes too');

select * from finish();
rollback;
