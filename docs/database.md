# Database

The tables are defined in `supabase/migrations`. Each column that needs explaining has a comment there, which also shows in Studio.

```mermaid
erDiagram
  businesses ||--o{ memberships : "has users"
  businesses ||--o{ vehicle_sizes : "prices by"
  businesses ||--o{ menu_categories : "groups its menu in"
  menu_categories ||--o{ packages : "hold"
  menu_categories ||--o{ add_ons : "hold"
  packages ||--o{ package_prices : "cost"
  vehicle_sizes ||--o{ package_prices : "set"
  businesses ||--o{ clients : "serves"
  clients ||--o{ vehicles : "own"
  vehicles ||--o{ quotes : "get"
  quotes ||--o{ quote_versions : "have"
  quote_versions ||--o{ quote_lines : "list"
  packages |o--o{ quote_lines : "copied into"
  add_ons |o--o{ quote_lines : "copied into"
```

## Rules

- **Money** is whole cents, in columns ending in `_cents`.
- **Durations** are whole minutes, in columns named `duration_minutes`.
- **Tax rates** are thousandths of a percent: 5000 is 5%. This fits rates like 9.975% exactly.
- **Phone numbers** look like `+16045550123`. The database rejects anything else, so the app converts what people type before saving.
- **Every row has a `business_id`**, and foreign keys include it. A quote can't use another business's client, even if the app has a bug.
- **The database checks totals but doesn't work them out.** The pricing module in `src/core` does that.

## Menu

Why it's built this way: [vehicle sizes](decisions/0004-vehicle-sizes.md), [menu and quotes](decisions/0005-menu-and-quotes.md).

- `load_default_menu(business_id)` copies the default sizes, categories, packages and add-ons into a new business. `create_business` calls it at sign-up; users can't call it themselves. After that the copy belongs to the business, and changing the default doesn't affect it.
- `package_prices` holds the price and duration for each package and size. **No row means not priced yet**, so the app must ask for a price before quoting. The database rejects $0.
- An add-on's `price_type` is one of:
  - `fixed`: the price as is.
  - `starting_at`: the usual lowest price. The app must ask the detailer for the final price. They can go lower by typing a price, never by tapping.
  - `per_unit`: the price for one unit, such as a seat. Its duration is also for one unit.
- Hide sizes, categories, packages and add-ons by setting `archived_at`. Hiding a category hides everything in it. The database refuses to delete a package, add-on or size that a quote uses.

## Quotes

- A quote is for one vehicle. Its contents live in `quote_versions`, and the highest `version_number` is the current one.
- A version that was never sent or approved is a draft. After it's sent or approved, any change needs a new version, and the old one stays. The [row rules](#access) enforce this for the app. The server skips them, so its routes must follow the same rule.
- Names, descriptions, included lines, prices, durations, the tax rate and vehicle details are copied into the quote. Changing the menu or a vehicle never changes an existing quote.
- `quote_lines` keeps both the menu price and the price charged, so an edited price is easy to spot.
- If the quote's tax rate is 0, its tax must be 0 too.
- `adjustment_cents` is the detailer's change at the end: negative for a discount, positive for an extra charge. It applies before tax.
- `quote_versions.duration_minutes` is the length of the whole job, used to schedule it. Add-ons with no duration count as 0.

## Access

Row level security is on for every table. The rules are in `supabase/migrations/20270102000000_row_rules.sql` and go through `memberships`. If no rule allows something, it's refused.

**Who can do what**

- **Members** are signed-in users with a `memberships` row. They reach only their own business's rows, and can't move a row to another business. Owners and workers have the same access for now.
- **Signed-in users with no business** can only call `create_business`.
- **Signed-out visitors** can't read or write anything. Customers will open quotes through the server.
- **The server** uses the `service_role` key, which skips these rules. Its code must check access itself.

**What members can do in their own business**

| Table                                                     | Read          | Add                       | Edit        | Delete                           |
| --------------------------------------------------------- | ------------- | ------------------------- | ----------- | -------------------------------- |
| `businesses`                                              | Yes           | Through `create_business` | Yes         | No                               |
| `memberships`                                             | Their own row | Through `create_business` | No          | No                               |
| `vehicle_sizes`, `menu_categories`, `packages`, `add_ons` | Yes           | Yes                       | Yes         | No, hide them                    |
| `package_prices`                                          | Yes           | Yes                       | Yes         | Yes, the size is then not priced |
| `clients`, `vehicles`                                     | Yes           | Yes                       | Yes         | No                               |
| `quotes`                                                  | Yes           | Yes                       | No          | No                               |
| `quote_versions`, `quote_lines`                           | Yes           | Drafts only               | Drafts only | Drafts only                      |

**Drafts and locked quotes**

- A draft has never been sent or approved: `sent_at`, `approved_at` and `approval_method` are all empty.
- Once a version is sent or approved, members can still read it, but can't change it or its lines. To change the quote, add a new draft version.
- Only the server can mark a version sent or approved, including verbal approval. It works out the totals again first.

**Sign-up**

`create_business(business_name, business_phone, business_etransfer_email, business_tax_rate_millipercent)` adds the business, makes the caller its owner, loads the default menu and returns the new id. Only the name is required. If any step fails, nothing is saved. A user who already belongs to a business gets error `23505`.

**When an edit is refused**

Adding a row that breaks a rule gives error `42501`. Editing or deleting a row you can't touch usually gives no error and changes 0 rows, so the app should check that a row came back.

**Adding a table**

1. Give it a `business_id`, and turn on row level security in the same migration.
2. Add one policy for each action members need, `to authenticated`, using `business_id = (select public.my_business_id())`. Edits need it in both `using` and `with check`.
3. Leave out a delete policy unless deleting is really needed.
4. For a new function, `revoke execute` from `public` and `anon`, and from `authenticated` if users shouldn't call it. Supabase lets everyone call new functions by default.
5. Add the table to `cases` in `supabase/tests/row_rules.test.sql`. The tests fail until you do.

## Changing the database

1. `supabase migration new short_name` creates a file. Write the change there. Once a migration is merged, never edit it; add another.
2. `supabase migration up` applies it to your local database and keeps your data.
3. `supabase test db` runs the tests in `supabase/tests`. CI runs them on every pull request.
4. `supabase db reset` rebuilds everything from the migrations. **It deletes all local data.**

These commands only affect your local copy. The hosted projects change only with `supabase db push`.
