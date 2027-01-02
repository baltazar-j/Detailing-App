# Database

The tables are defined in `supabase/migrations`. Each column that needs explaining has a comment there, which also shows in Studio.

```mermaid
erDiagram
  businesses ||--o{ memberships : "has users"
  businesses ||--o{ vehicle_sizes : "prices by"
  businesses ||--o{ catalog_items : "sells"
  catalog_items ||--o{ package_prices : "cost"
  vehicle_sizes ||--o{ package_prices : "set"
  businesses ||--o{ clients : "serves"
  clients ||--o{ vehicles : "own"
  vehicles ||--o{ quotes : "get"
  quotes ||--o{ quote_versions : "have"
  quote_versions ||--o{ quote_lines : "list"
  catalog_items |o--o{ quote_lines : "copied into"
```

## Rules

- **Money** is whole cents, in columns ending in `_cents`.
- **Tax rates** are thousandths of a percent: 5000 is 5%. This fits rates like 9.975% exactly.
- **Phone numbers** look like `+16045550123`. The database rejects anything else, so the app converts what people type before saving.
- **Every row has a `business_id`**, and foreign keys include it. A quote can't use another business's client, even if the app has a bug.
- **The database checks totals but doesn't work them out.** The pricing module in `src/core` does that.

## Quotes

- A quote is for one vehicle. Its prices live in `quote_versions`, and the highest `version_number` is the current one.
- A version with no `sent_at` is a draft. After it's sent, a price change needs a new version, and the old one stays. The database doesn't enforce this yet; S1-2 and S1-11 need to.
- `adjustment_cents` is the operator's change at the end: negative for a discount, positive for an extra charge. It applies before tax.
- Names, prices, tax rate and vehicle details are copied into the quote. Changing the catalog or a vehicle never changes an existing quote.
- `quote_lines` keeps both the catalog price and the price charged, so an edited price is easy to spot.

## Catalog

- Each business has its own list of up to 100 vehicle sizes. New businesses start with Sedan, SUV and Truck. [Why](decisions/0004-vehicle-sizes.md).
- `package_prices` holds one price for each package and size. If a price is missing, the app asks the operator for one; it never treats it as $0.
- Deleting a size deletes its prices. Its vehicles stay, with no size, and existing quotes keep the size name.
- Condition tiers and add-ons add a set amount. Percentages aren't supported yet.
- Removing an item sets `archived_at` instead of deleting it.

## Access

Row level security is on for every table, with no rules yet, so the app can't read or write anything. S1-2 adds the rules, based on `memberships`.

## Changing the database

1. `supabase migration new short_name` creates a file. Write the change there. Once a migration is merged, never edit it; add another.
2. `supabase migration up` applies it to your local database and keeps your data.
3. `supabase test db` runs the tests in `supabase/tests`. CI doesn't run these yet, so run them before you push.
4. `supabase db reset` rebuilds everything from the migrations. **It deletes all local data.**

These commands only affect your local copy. The hosted projects change only with `supabase db push`.
