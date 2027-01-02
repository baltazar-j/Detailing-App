-- S1-1: businesses, catalog, clients, vehicles and quotes.
--
-- Rows that belong to a business carry its business_id, and foreign keys
-- include it, so a row can never point at another business's data.
-- Access is closed to everyone until S1-2 adds the row rules.

create type public.member_role as enum ('owner', 'worker');
create type public.catalog_kind as enum ('package', 'condition_tier', 'add_on');
create type public.line_kind as enum ('package', 'condition_tier', 'add_on', 'custom');
create type public.approval_method as enum ('link', 'verbal');

create domain public.phone_number as text
  check (value ~ '^\+[1-9][0-9]{7,14}$');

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

create table public.vehicle_sizes (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  name text not null check (btrim(name) <> ''),
  position integer not null check (position between 1 and 100),
  created_at timestamptz not null default now(),
  unique (business_id, id),
  -- Deferrable so that sizes can swap places in one save.
  unique (business_id, position) deferrable
);
create unique index on public.vehicle_sizes (business_id, lower(btrim(name)));

create table public.catalog_items (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  kind public.catalog_kind not null,
  name text not null check (btrim(name) <> ''),
  price_cents integer check (price_cents >= 0),
  sort_order integer not null default 0,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  unique (business_id, id),
  constraint catalog_items_price_matches_kind
    check ((kind = 'package') = (price_cents is null))
);

create table public.package_prices (
  business_id uuid not null references public.businesses (id) on delete cascade,
  catalog_item_id uuid not null,
  vehicle_size_id uuid not null,
  price_cents integer not null check (price_cents >= 0),
  primary key (business_id, catalog_item_id, vehicle_size_id),
  foreign key (business_id, catalog_item_id)
    references public.catalog_items (business_id, id) on delete cascade,
  foreign key (business_id, vehicle_size_id)
    references public.vehicle_sizes (business_id, id) on delete cascade
);
create index on public.package_prices (business_id, vehicle_size_id);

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
  vehicle_size_id uuid,
  created_at timestamptz not null default now(),
  unique (business_id, client_id, id),
  foreign key (business_id, client_id) references public.clients (business_id, id),
  foreign key (business_id, vehicle_size_id)
    references public.vehicle_sizes (business_id, id)
    on delete set null (vehicle_size_id)
);
create index on public.vehicles (business_id, vehicle_size_id);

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
  vehicle_description text not null,
  vehicle_size_name text not null check (btrim(vehicle_size_name) <> ''),
  subtotal_cents integer not null default 0 check (subtotal_cents >= 0),
  adjustment_cents integer not null default 0,
  adjustment_note text,
  tax_rate_millipercent integer not null default 0
    check (tax_rate_millipercent between 0 and 100000),
  tax_cents integer not null default 0 check (tax_cents >= 0),
  total_cents integer not null default 0,
  sent_at timestamptz,
  approved_at timestamptz,
  approval_method public.approval_method,
  created_at timestamptz not null default now(),
  unique (business_id, id),
  unique (business_id, quote_id, version_number),
  foreign key (business_id, quote_id)
    references public.quotes (business_id, id) on delete cascade,
  constraint quote_versions_discount_within_subtotal
    check (subtotal_cents + adjustment_cents >= 0),
  constraint quote_versions_total_adds_up
    check (total_cents = subtotal_cents + adjustment_cents + tax_cents),
  constraint quote_versions_approval_is_complete
    check ((approved_at is null) = (approval_method is null)),
  constraint quote_versions_link_approval_was_sent
    check (approval_method is distinct from 'link' or sent_at is not null)
);

create table public.quote_lines (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  quote_version_id uuid not null,
  catalog_item_id uuid,
  kind public.line_kind not null,
  name text not null check (btrim(name) <> ''),
  catalog_price_cents integer check (catalog_price_cents >= 0),
  price_cents integer not null check (price_cents >= 0),
  is_selected boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  foreign key (business_id, quote_version_id)
    references public.quote_versions (business_id, id) on delete cascade,
  foreign key (business_id, catalog_item_id)
    references public.catalog_items (business_id, id)
    on delete set null (catalog_item_id),
  constraint quote_lines_only_add_ons_can_be_off
    check (is_selected or kind = 'add_on')
);
create index on public.quote_lines (business_id, quote_version_id);
create index on public.quote_lines (business_id, catalog_item_id);

-- No policies yet, so the app's keys can read and write nothing.
alter table public.businesses enable row level security;
alter table public.memberships enable row level security;
alter table public.vehicle_sizes enable row level security;
alter table public.catalog_items enable row level security;
alter table public.package_prices enable row level security;
alter table public.clients enable row level security;
alter table public.vehicles enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_versions enable row level security;
alter table public.quote_lines enable row level security;

comment on domain public.phone_number is 'International format with no spaces, for example +16045550123.';

comment on table public.businesses is 'One detailing business.';
comment on column public.businesses.etransfer_email is 'Where customers send e-Transfers. Shown on approved quotes.';
comment on column public.businesses.tax_rate_millipercent is 'Thousandths of a percent: 5000 is 5%, 9975 is 9.975%. 0 means no tax.';

comment on table public.memberships is 'Ties a signed-in user to a business. Every access rule goes through this.';
comment on column public.memberships.user_id is 'Primary key, so a user belongs to one business only.';
comment on column public.memberships.role is 'worker is for crew members later. Every user is an owner at launch.';

comment on table public.vehicle_sizes is 'The sizes a business prices by, such as Sedan or Cargo van. Each business has its own list.';
comment on column public.vehicle_sizes.position is 'Order in the list. Limited to 1 to 100 and unique, so a business has at most 100 sizes.';

comment on table public.catalog_items is 'The price list a business can edit.';
comment on column public.catalog_items.price_cents is 'Whole cents. For condition tiers and add-ons. Empty for packages, which use package_prices.';
comment on column public.catalog_items.archived_at is 'Set when the business removes the item. Archived items are left out of new quotes.';

comment on table public.package_prices is 'What a package costs for one vehicle size. No row means the business hasn''t set that price yet.';
comment on column public.package_prices.price_cents is 'Whole cents.';

comment on table public.clients is 'A customer of one business, found by phone number.';
comment on column public.clients.phone is 'Unique within a business, so typing it again finds the same client.';

comment on table public.vehicles is 'A client''s vehicle.';
comment on column public.vehicles.description is 'What the operator calls it, for example "2019 Honda CR-V, grey".';

comment on column public.vehicles.vehicle_size_id is 'Empty if the business deleted the size. The operator picks another on the next quote.';

comment on table public.quotes is 'A quote for one vehicle. Its contents are in quote_versions.';

comment on table public.quote_versions is 'One version of a quote. The highest version_number is the current one.';
comment on column public.quote_versions.vehicle_description is 'Copied from the vehicle, so later edits don''t change this version.';
comment on column public.quote_versions.vehicle_size_name is 'The size''s name, copied so that renaming or deleting the size doesn''t change this version.';
comment on column public.quote_versions.subtotal_cents is 'Whole cents. Selected lines added up, before the adjustment and tax.';
comment on column public.quote_versions.adjustment_cents is 'Whole cents. The operator''s change at the end: negative is a discount, positive is an extra charge. Applied before tax.';
comment on column public.quote_versions.adjustment_note is 'Optional reason the customer sees, for example "Repeat customer".';
comment on column public.quote_versions.tax_rate_millipercent is 'Copied from the business, in the same unit.';
comment on column public.quote_versions.tax_cents is 'Whole cents. Worked out by the pricing module.';
comment on column public.quote_versions.total_cents is 'Whole cents: subtotal plus adjustment plus tax.';
comment on column public.quote_versions.sent_at is 'Empty while it is a draft. Once set, this version and its lines must not change, except for the customer''s add-on choices and approval.';
comment on column public.quote_versions.approval_method is 'link: the customer tapped Approve. verbal: the operator recorded it.';

comment on table public.quote_lines is 'The lines of one quote version.';
comment on column public.quote_lines.catalog_item_id is 'Where the line came from. Empty for custom lines or deleted items.';
comment on column public.quote_lines.name is 'Copied from the catalog, so later catalog edits don''t change it.';
comment on column public.quote_lines.catalog_price_cents is 'Whole cents. The catalog price when the line was added. Empty for custom lines.';
comment on column public.quote_lines.price_cents is 'Whole cents. The price charged, which the operator can edit.';
comment on column public.quote_lines.is_selected is 'False for an add-on that is offered but not chosen. It isn''t in the subtotal.';
