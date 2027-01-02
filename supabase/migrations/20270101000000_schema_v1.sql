-- S1-1: businesses, menu, clients, vehicles and quotes.
--
-- Rows that belong to a business carry its business_id, and foreign keys
-- include it, so a row can never point at another business's data.
-- Access is closed to everyone until S1-2 adds the row rules.

-- Supabase lets the app's keys empty new tables, and row rules don't stop that.
alter default privileges in schema public revoke truncate on tables from anon, authenticated;

create type public.member_role as enum ('owner', 'worker');
create type public.add_on_price_type as enum ('fixed', 'starting_at', 'per_unit');
create type public.line_kind as enum ('package', 'add_on', 'custom');
create type public.approval_method as enum ('link', 'verbal');

create domain public.phone_number as text
  check (value ~ '^\+[1-9][0-9]{7,14}$');

-- Businesses and their users

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null check (btrim(name) <> ''),
  phone public.phone_number,
  etransfer_email text,
  tax_rate_millipercent integer not null default 0
    check (tax_rate_millipercent between 0 and 100000),
  created_at timestamptz not null default now()
);

create table public.memberships (
  user_id uuid primary key references auth.users (id) on delete cascade,
  business_id uuid not null references public.businesses (id) on delete cascade,
  role public.member_role not null default 'owner',
  created_at timestamptz not null default now()
);
create index on public.memberships (business_id);

-- The menu: what a business sells. Editable at any time.

create table public.vehicle_sizes (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  name text not null check (btrim(name) <> ''),
  position integer not null check (position between 1 and 100),
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  unique (business_id, id),
  -- Deferrable so that sizes can swap places in one save.
  unique (business_id, position) deferrable
);
create unique index on public.vehicle_sizes (business_id, lower(btrim(name)))
  where archived_at is null;

create table public.menu_categories (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  name text not null check (btrim(name) <> ''),
  sort_order integer not null default 0,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  unique (business_id, id)
);

create table public.packages (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  category_id uuid not null,
  name text not null check (btrim(name) <> ''),
  description text,
  included_lines text[] not null default '{}'
    check (array_position(included_lines, null) is null),
  sort_order integer not null default 0,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  unique (business_id, id),
  foreign key (business_id, category_id)
    references public.menu_categories (business_id, id)
);
create index on public.packages (business_id, category_id);

create table public.package_prices (
  business_id uuid not null references public.businesses (id) on delete cascade,
  package_id uuid not null,
  vehicle_size_id uuid not null,
  price_cents integer not null check (price_cents > 0),
  duration_minutes integer not null check (duration_minutes > 0),
  primary key (business_id, package_id, vehicle_size_id),
  foreign key (business_id, package_id)
    references public.packages (business_id, id) on delete cascade,
  foreign key (business_id, vehicle_size_id)
    references public.vehicle_sizes (business_id, id) on delete cascade
);
create index on public.package_prices (business_id, vehicle_size_id);

create table public.add_ons (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  category_id uuid not null,
  name text not null check (btrim(name) <> ''),
  description text,
  price_type public.add_on_price_type not null default 'fixed',
  price_cents integer not null check (price_cents > 0),
  unit_name text check (btrim(unit_name) <> ''),
  duration_minutes integer check (duration_minutes > 0),
  sort_order integer not null default 0,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  unique (business_id, id),
  foreign key (business_id, category_id)
    references public.menu_categories (business_id, id),
  constraint add_ons_unit_name_only_when_per_unit
    check ((price_type = 'per_unit') = (unit_name is not null))
);
create index on public.add_ons (business_id, category_id);

-- Clients and their vehicles

create table public.clients (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  phone public.phone_number not null,
  name text,
  created_at timestamptz not null default now(),
  unique (business_id, id),
  unique (business_id, phone)
);

create table public.vehicles (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  client_id uuid not null,
  description text not null check (btrim(description) <> ''),
  vehicle_size_id uuid not null,
  created_at timestamptz not null default now(),
  unique (business_id, client_id, id),
  foreign key (business_id, client_id) references public.clients (business_id, id),
  foreign key (business_id, vehicle_size_id)
    references public.vehicle_sizes (business_id, id)
);
create index on public.vehicles (business_id, vehicle_size_id);

-- Quotes: copies of the menu, so later menu edits never reach them

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  client_id uuid not null,
  vehicle_id uuid not null,
  created_at timestamptz not null default now(),
  unique (business_id, id),
  foreign key (business_id, client_id, vehicle_id)
    references public.vehicles (business_id, client_id, id)
);
create index on public.quotes (business_id, created_at desc);
create index on public.quotes (business_id, client_id, vehicle_id);

create table public.quote_versions (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  quote_id uuid not null,
  version_number integer not null default 1 check (version_number >= 1),
  vehicle_description text not null check (btrim(vehicle_description) <> ''),
  vehicle_size_id uuid not null,
  vehicle_size_name text not null check (btrim(vehicle_size_name) <> ''),
  subtotal_cents integer not null default 0 check (subtotal_cents >= 0),
  adjustment_cents integer not null default 0,
  adjustment_note text,
  tax_rate_millipercent integer not null default 0
    check (tax_rate_millipercent between 0 and 100000),
  tax_cents integer not null default 0 check (tax_cents >= 0),
  total_cents integer not null default 0,
  duration_minutes integer not null default 0 check (duration_minutes >= 0),
  sent_at timestamptz,
  approved_at timestamptz,
  approval_method public.approval_method,
  created_at timestamptz not null default now(),
  unique (business_id, id),
  unique (business_id, quote_id, version_number),
  foreign key (business_id, quote_id)
    references public.quotes (business_id, id) on delete cascade,
  foreign key (business_id, vehicle_size_id)
    references public.vehicle_sizes (business_id, id),
  constraint quote_versions_discount_within_subtotal
    check (subtotal_cents + adjustment_cents >= 0),
  constraint quote_versions_total_adds_up
    check (total_cents = subtotal_cents + adjustment_cents + tax_cents),
  constraint quote_versions_no_tax_when_off
    check (tax_rate_millipercent > 0 or tax_cents = 0),
  constraint quote_versions_approval_is_complete
    check ((approved_at is null) = (approval_method is null)),
  constraint quote_versions_link_approval_was_sent
    check (approval_method is distinct from 'link' or sent_at is not null)
);
create index on public.quote_versions (business_id, vehicle_size_id);

create table public.quote_lines (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  quote_version_id uuid not null,
  kind public.line_kind not null,
  package_id uuid,
  add_on_id uuid,
  name text not null check (btrim(name) <> ''),
  description text,
  included_lines text[] not null default '{}'
    check (array_position(included_lines, null) is null),
  menu_price_cents integer check (menu_price_cents > 0),
  unit_price_cents integer not null check (unit_price_cents >= 0),
  quantity integer not null default 1 check (quantity >= 1),
  unit_name text check (btrim(unit_name) <> ''),
  line_total_cents integer not null,
  duration_minutes integer check (duration_minutes > 0),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  foreign key (business_id, quote_version_id)
    references public.quote_versions (business_id, id) on delete cascade,
  foreign key (business_id, package_id) references public.packages (business_id, id),
  foreign key (business_id, add_on_id) references public.add_ons (business_id, id),
  constraint quote_lines_source_matches_kind
    check ((kind = 'package') = (package_id is not null)
      and (kind = 'add_on') = (add_on_id is not null)),
  constraint quote_lines_menu_price_matches_kind
    check ((kind = 'custom') = (menu_price_cents is null)),
  constraint quote_lines_package_has_price_and_duration
    check (kind <> 'package' or (unit_price_cents > 0 and duration_minutes is not null)),
  constraint quote_lines_total_adds_up
    check (line_total_cents = unit_price_cents * quantity)
);
create index on public.quote_lines (business_id, quote_version_id);
create index on public.quote_lines (business_id, package_id);
create index on public.quote_lines (business_id, add_on_id);

-- No policies yet, so the app's keys can read and write nothing.
alter table public.businesses enable row level security;
alter table public.memberships enable row level security;
alter table public.vehicle_sizes enable row level security;
alter table public.menu_categories enable row level security;
alter table public.packages enable row level security;
alter table public.package_prices enable row level security;
alter table public.add_ons enable row level security;
alter table public.clients enable row level security;
alter table public.vehicles enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_versions enable row level security;
alter table public.quote_lines enable row level security;

-- The default menu. Sample prices that each business edits.
-- Runs as the caller, so the row rules apply to it too.
create function public.load_default_menu(target_business_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  interior uuid;
  exterior uuid;
  both_sides uuid;
  add_ons_category uuid;
begin
  insert into public.vehicle_sizes (business_id, name, position) values
    (target_business_id, 'Car', 1),
    (target_business_id, 'SUV / Small Truck', 2),
    (target_business_id, '7-Seater SUV / Large Truck / Minivan', 3);

  insert into public.menu_categories (business_id, name, sort_order)
    values (target_business_id, 'Interior', 1) returning id into interior;
  insert into public.menu_categories (business_id, name, sort_order)
    values (target_business_id, 'Exterior', 2) returning id into exterior;
  insert into public.menu_categories (business_id, name, sort_order)
    values (target_business_id, 'Interior & Exterior', 3) returning id into both_sides;
  insert into public.menu_categories (business_id, name, sort_order)
    values (target_business_id, 'Add-ons', 4) returning id into add_ons_category;

  insert into public.packages (business_id, category_id, name, included_lines) values
    (target_business_id, interior, 'Interior Deep Clean', array[
      'Thorough vacuum, floor mats, seats and interior surfaces',
      'Dash, console, door panels and interior glass',
      'Full steam cleaning',
      'Detailed cracks, crevices and high-touch areas',
      'Deeper mat cleaning and spot treatment of minor stains'
    ]),
    (target_business_id, exterior, 'Wash & Clay Bar Treatment', array[
      'Foam pre-soak and hand wash; wheels, tires and wheel wells',
      'Bug, road grime, iron and fallout removal',
      'Clay bar paint decontamination',
      'Exterior glass, trim and tire dressing',
      'Premium paint sealant and final inspection'
    ]),
    (target_business_id, both_sides, 'Interior & Exterior Detail', array[
      'Thorough interior vacuum, seats, mats and trunk',
      'Dash, console, panels, vents, cracks and crevices',
      'Interior trim protected; interior glass cleaned',
      'Foam wash, detailed wheels, tires and wheel wells',
      'Bug and grime removal, premium paint sealant and tire dressing',
      'Steam cleaning, extraction, heavy stains and excessive pet hair cost extra'
    ]);

  insert into public.package_prices
    (business_id, package_id, vehicle_size_id, price_cents, duration_minutes)
  select target_business_id, p.id, s.id, v.price_cents, v.duration_minutes
  from (values
    (interior, 1, 25900, 150),
    (interior, 2, 29900, 180),
    (interior, 3, 32900, 210),
    (exterior, 1, 22900, 120),
    (exterior, 2, 27900, 150),
    (exterior, 3, 32900, 180),
    (both_sides, 1, 32900, 180),
    (both_sides, 2, 37900, 210),
    (both_sides, 3, 41900, 260)
  ) as v (category_id, size_position, price_cents, duration_minutes)
  join public.packages p on p.category_id = v.category_id
  join public.vehicle_sizes s
    on s.business_id = target_business_id and s.position = v.size_position;

  insert into public.add_ons
    (business_id, category_id, name, price_type, price_cents, unit_name, sort_order)
  select target_business_id, add_ons_category,
    v.name, v.price_type::public.add_on_price_type, v.price_cents, v.unit_name, v.sort_order
  from (values
    (1, 'Child car seat cleaning', 'fixed', 2500, null),
    (2, 'Steam cleaning', 'fixed', 5000, null),
    (3, 'Engine bay detail', 'fixed', 7500, null),
    (4, 'Excessive dirt / heavy soil', 'starting_at', 5000, null),
    (5, 'Excessive pet hair removal', 'starting_at', 10000, null),
    (6, 'Light pet hair removal', 'fixed', 5000, null),
    (7, 'Exterior glass ceramic coating', 'fixed', 9900, null),
    (8, 'Exterior trim restoration', 'fixed', 5000, null),
    (9, 'Headliner cleaning', 'fixed', 5000, null),
    (10, 'Leather ceramic coating', 'per_unit', 5000, 'seat'),
    (11, 'Leather cleaning and conditioning', 'fixed', 5000, null),
    (12, 'Wheel face ceramic coating', 'fixed', 9900, null),
    (13, 'Windshield ceramic coating', 'fixed', 9900, null)
  ) as v (sort_order, name, price_type, price_cents, unit_name);
end;
$$;
revoke execute on function public.load_default_menu (uuid) from public, anon;

comment on function public.load_default_menu is 'Copies the default menu into a new business. Run once per business; a second run fails and changes nothing.';

comment on domain public.phone_number is 'International format with no spaces, for example +16045550123.';

comment on table public.businesses is 'One detailing business.';
comment on column public.businesses.etransfer_email is 'Where customers send e-Transfers. Shown on approved quotes.';
comment on column public.businesses.tax_rate_millipercent is 'Thousandths of a percent: 5000 is 5%, 9975 is 9.975%. 0 means no tax.';

comment on table public.memberships is 'Ties a signed-in user to a business. Every access rule goes through this.';
comment on column public.memberships.user_id is 'Primary key, so a user belongs to one business only.';
comment on column public.memberships.role is 'worker is for crew members later. Every user is an owner at launch.';

comment on table public.vehicle_sizes is 'The sizes a business prices by. Each business has its own list.';
comment on column public.vehicle_sizes.position is 'Order in the list. Limited to 1 to 100 and unique, so a business has at most 100 sizes, hidden ones included.';
comment on column public.vehicle_sizes.archived_at is 'Set when the business hides the size. Hidden sizes are left out of new quotes.';

comment on table public.menu_categories is 'Groups packages and add-ons on the menu.';
comment on column public.menu_categories.archived_at is 'Set when the business hides the category. Everything in it is then left out of new quotes.';

comment on table public.packages is 'A service priced by vehicle size. Its prices are in package_prices.';
comment on column public.packages.included_lines is 'The "What''s included" list, in order.';
comment on column public.packages.archived_at is 'Set when the business hides the package. Hidden packages are left out of new quotes.';

comment on table public.package_prices is 'Price and duration of a package for one vehicle size. No row means not priced yet, so it can''t be quoted.';
comment on column public.package_prices.price_cents is 'Whole cents.';

comment on table public.add_ons is 'Extras the detailer can add to a quote, including heavy dirt and pet hair.';
comment on column public.add_ons.price_type is 'fixed: the price as is. starting_at: the usual lowest price. The detailer sets the final price, and can type a lower one. per_unit: the price for one unit.';
comment on column public.add_ons.price_cents is 'Whole cents. For per_unit, the price of one unit.';
comment on column public.add_ons.unit_name is 'What is counted, for example "seat". Only for per_unit.';
comment on column public.add_ons.duration_minutes is 'Optional. For per_unit, the time for one unit.';
comment on column public.add_ons.archived_at is 'Set when the business hides the add-on. Hidden add-ons are left out of new quotes.';

comment on table public.clients is 'A customer of one business, found by phone number.';
comment on column public.clients.phone is 'Unique within a business, so typing it again finds the same client.';

comment on table public.vehicles is 'A client''s vehicle.';
comment on column public.vehicles.description is 'What the detailer calls it, for example "2019 Honda CR-V, grey".';
comment on column public.vehicles.vehicle_size_id is 'Suggested on the next quote, where the detailer confirms it.';

comment on table public.quotes is 'A quote for one vehicle. Its contents are in quote_versions.';

comment on table public.quote_versions is 'One version of a quote. The highest version_number is the current one.';
comment on column public.quote_versions.vehicle_description is 'Copied from the vehicle, so later edits don''t change this version.';
comment on column public.quote_versions.vehicle_size_id is 'The size the detailer confirmed. Used to look up prices while editing.';
comment on column public.quote_versions.vehicle_size_name is 'Copied, so renaming the size doesn''t change this version.';
comment on column public.quote_versions.subtotal_cents is 'Whole cents. The lines added up, before the adjustment and tax.';
comment on column public.quote_versions.adjustment_cents is 'Whole cents. The detailer''s change at the end: negative is a discount, positive is an extra charge. Applied before tax.';
comment on column public.quote_versions.adjustment_note is 'Optional reason the customer sees, for example "Repeat customer".';
comment on column public.quote_versions.tax_rate_millipercent is 'Copied from the business, in the same unit.';
comment on column public.quote_versions.tax_cents is 'Whole cents. Worked out by the pricing module.';
comment on column public.quote_versions.total_cents is 'Whole cents: subtotal plus adjustment plus tax.';
comment on column public.quote_versions.duration_minutes is 'The lines'' durations added up by the pricing module. Used to schedule the job.';
comment on column public.quote_versions.sent_at is 'Empty while it is a draft. Once set, only the approval may change.';
comment on column public.quote_versions.approval_method is 'link: the customer tapped Approve. verbal: the detailer recorded it.';

comment on table public.quote_lines is 'The lines of one quote version. Everything shown to the customer is copied from the menu.';
comment on column public.quote_lines.package_id is 'Which package this was copied from. Only for package lines.';
comment on column public.quote_lines.add_on_id is 'Which add-on this was copied from. Only for add-on lines.';
comment on column public.quote_lines.menu_price_cents is 'Whole cents. The menu price when the line was added. Empty for custom lines.';
comment on column public.quote_lines.unit_price_cents is 'Whole cents. The price charged for one unit, which the detailer can edit.';
comment on column public.quote_lines.quantity is '1 unless the line is counted, for example 4 seats.';
comment on column public.quote_lines.line_total_cents is 'Whole cents: unit price times quantity.';
comment on column public.quote_lines.duration_minutes is 'For the whole line, not one unit. Empty if the add-on has no duration.';
