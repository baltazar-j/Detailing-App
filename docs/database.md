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

- `load_default_menu(business_id)` copies the default sizes, categories, packages and add-ons into a new business. After that the copy belongs to the business, and changing the default doesn't affect it.
- `package_prices` holds the price and duration for each package and size. **No row means not priced yet**, so the app must ask for a price before quoting. The database rejects $0.
- An add-on's `price_type` is one of:
  - `fixed`: the price as is.
  - `starting_at`: the usual lowest price. The app must ask the detailer for the final price. They can go lower by typing a price, never by tapping.
  - `per_unit`: the price for one unit, such as a seat. Its duration is also for one unit.
- Hide sizes, categories, packages and add-ons by setting `archived_at`. Hiding a category hides everything in it. The database refuses to delete a package, add-on or size that a quote uses.

## Quotes

- A quote is for one vehicle. Its contents live in `quote_versions`, and the highest `version_number` is the current one.
- A version with no `sent_at` is a draft. After it's sent, any change needs a new version, and the old one stays. The database doesn't enforce this yet; S1-2 and S1-11 need to.
- Names, descriptions, included lines, prices, durations, the tax rate and vehicle details are copied into the quote. Changing the menu or a vehicle never changes an existing quote.
- `quote_lines` keeps both the menu price and the price charged, so an edited price is easy to spot.
- If the quote's tax rate is 0, its tax must be 0 too.
- `adjustment_cents` is the detailer's change at the end: negative for a discount, positive for an extra charge. It applies before tax.
- `quote_versions.duration_minutes` is the length of the whole job, used to schedule it. Add-ons with no duration count as 0.

## Access

Row level security is on for every table, with no rules yet, so the app can't read or write anything. S1-2 adds the rules, based on `memberships`.

## Changing the database

1. `supabase migration new short_name` creates a file. Write the change there. Once a migration is merged, never edit it; add another.
2. `supabase migration up` applies it to your local database and keeps your data.
3. `supabase test db` runs the tests in `supabase/tests`. CI doesn't run these yet, so run them before you push.
4. `supabase db reset` rebuilds everything from the migrations. **It deletes all local data.**

These commands only affect your local copy. The hosted projects change only with `supabase db push`.
