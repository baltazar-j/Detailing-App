-- S1-2: who can read and change what.
--
-- Members reach only their own business's rows. Owners and workers have the
-- same access for now. Anything without a policy here is refused, and
-- signed-out visitors have no policies at all.
-- The server's service_role key skips these rules.

-- The policies call this as (select ...), so it runs once per query, not once per row.
create function public.my_business_id()
returns uuid
language sql
stable
security invoker
set search_path = ''
as $$
  select business_id from public.memberships where user_id = (select auth.uid());
$$;
revoke execute on function public.my_business_id () from public, anon;
grant execute on function public.my_business_id () to authenticated;
comment on function public.my_business_id is 'The signed-in user''s business, or null if they have none. The row rules use it.';

create function public.is_draft_version(version_id uuid)
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select exists (
    select 1 from public.quote_versions
    where id = version_id
      and sent_at is null and approved_at is null and approval_method is null
  );
$$;
revoke execute on function public.is_draft_version (uuid) from public, anon;
grant execute on function public.is_draft_version (uuid) to authenticated;
comment on function public.is_draft_version is 'True if the caller can see this quote version and it was never sent or approved. The row rules for quote lines use it.';

-- Businesses and their users. Both are added only by create_business.

create policy "Members read their business" on public.businesses
  for select to authenticated using (id = (select public.my_business_id()));
create policy "Members edit their business" on public.businesses
  for update to authenticated
  using (id = (select public.my_business_id()))
  with check (id = (select public.my_business_id()));

-- Can't use my_business_id, which reads this table.
create policy "Users read their own membership" on public.memberships
  for select to authenticated using (user_id = (select auth.uid()));

-- The menu, clients and vehicles. Hidden rather than deleted, so no delete
-- policies, except that deleting a price makes that size not priced.

create policy "Members read vehicle sizes" on public.vehicle_sizes
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add vehicle sizes" on public.vehicle_sizes
  for insert to authenticated with check (business_id = (select public.my_business_id()));
create policy "Members edit vehicle sizes" on public.vehicle_sizes
  for update to authenticated
  using (business_id = (select public.my_business_id()))
  with check (business_id = (select public.my_business_id()));

create policy "Members read menu categories" on public.menu_categories
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add menu categories" on public.menu_categories
  for insert to authenticated with check (business_id = (select public.my_business_id()));
create policy "Members edit menu categories" on public.menu_categories
  for update to authenticated
  using (business_id = (select public.my_business_id()))
  with check (business_id = (select public.my_business_id()));

create policy "Members read packages" on public.packages
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add packages" on public.packages
  for insert to authenticated with check (business_id = (select public.my_business_id()));
create policy "Members edit packages" on public.packages
  for update to authenticated
  using (business_id = (select public.my_business_id()))
  with check (business_id = (select public.my_business_id()));

create policy "Members read package prices" on public.package_prices
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add package prices" on public.package_prices
  for insert to authenticated with check (business_id = (select public.my_business_id()));
create policy "Members edit package prices" on public.package_prices
  for update to authenticated
  using (business_id = (select public.my_business_id()))
  with check (business_id = (select public.my_business_id()));
create policy "Members delete package prices" on public.package_prices
  for delete to authenticated using (business_id = (select public.my_business_id()));

create policy "Members read add-ons" on public.add_ons
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add add-ons" on public.add_ons
  for insert to authenticated with check (business_id = (select public.my_business_id()));
create policy "Members edit add-ons" on public.add_ons
  for update to authenticated
  using (business_id = (select public.my_business_id()))
  with check (business_id = (select public.my_business_id()));

create policy "Members read clients" on public.clients
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add clients" on public.clients
  for insert to authenticated with check (business_id = (select public.my_business_id()));
create policy "Members edit clients" on public.clients
  for update to authenticated
  using (business_id = (select public.my_business_id()))
  with check (business_id = (select public.my_business_id()));

create policy "Members read vehicles" on public.vehicles
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add vehicles" on public.vehicles
  for insert to authenticated with check (business_id = (select public.my_business_id()));
create policy "Members edit vehicles" on public.vehicles
  for update to authenticated
  using (business_id = (select public.my_business_id()))
  with check (business_id = (select public.my_business_id()));

-- Quotes. A quote can be added but not edited or deleted.

create policy "Members read quotes" on public.quotes
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add quotes" on public.quotes
  for insert to authenticated with check (business_id = (select public.my_business_id()));

-- Members change only drafts, and can't mark one sent or approved: the server
-- does that after working out the totals again.

create policy "Members read quote versions" on public.quote_versions
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add draft quote versions" on public.quote_versions
  for insert to authenticated with check (business_id = (select public.my_business_id())
    and sent_at is null and approved_at is null and approval_method is null);
create policy "Members edit draft quote versions" on public.quote_versions
  for update to authenticated
  using (business_id = (select public.my_business_id())
    and sent_at is null and approved_at is null and approval_method is null)
  with check (business_id = (select public.my_business_id())
    and sent_at is null and approved_at is null and approval_method is null);
create policy "Members delete draft quote versions" on public.quote_versions
  for delete to authenticated using (business_id = (select public.my_business_id())
    and sent_at is null and approved_at is null and approval_method is null);

create policy "Members read quote lines" on public.quote_lines
  for select to authenticated using (business_id = (select public.my_business_id()));
create policy "Members add draft quote lines" on public.quote_lines
  for insert to authenticated with check (business_id = (select public.my_business_id())
    and public.is_draft_version(quote_version_id));
create policy "Members edit draft quote lines" on public.quote_lines
  for update to authenticated
  using (business_id = (select public.my_business_id())
    and public.is_draft_version(quote_version_id))
  with check (business_id = (select public.my_business_id())
    and public.is_draft_version(quote_version_id));
create policy "Members delete draft quote lines" on public.quote_lines
  for delete to authenticated using (business_id = (select public.my_business_id())
    and public.is_draft_version(quote_version_id));

-- Sign-up. Runs with full access because the caller has no business yet.
create function public.create_business(
  business_name text,
  business_phone text default null,
  business_etransfer_email text default null,
  business_tax_rate_millipercent integer default 0
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  new_business_id uuid;
begin
  if caller is null then
    raise exception 'Sign in to create a business' using errcode = '42501';
  end if;

  insert into public.businesses (name, phone, etransfer_email, tax_rate_millipercent)
  values (business_name, business_phone, business_etransfer_email, business_tax_rate_millipercent)
  returning id into new_business_id;

  -- Fails if the caller already has a business, which undoes the insert above.
  insert into public.memberships (user_id, business_id, role)
  values (caller, new_business_id, 'owner');

  perform public.load_default_menu(new_business_id);
  return new_business_id;
end;
$$;
revoke execute on function public.create_business (text, text, text, integer) from public, anon;
grant execute on function public.create_business (text, text, text, integer) to authenticated;
comment on function public.create_business is 'Creates a business with the default menu and makes the caller its owner. Fails if they already belong to one.';

-- create_business is now the only way for a user to load the default menu.
revoke execute on function public.load_default_menu (uuid) from authenticated;
