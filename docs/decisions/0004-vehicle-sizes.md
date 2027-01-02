# 0004: Each business has its own vehicle sizes

Status: accepted, January 2027

## Decision

Vehicle sizes are rows a business can edit, not a fixed list in our code. A package, such as full detail or interior only, has one price for each size. New businesses start with Sedan, SUV and Truck, and can have up to 100.

## Why

Detailers group vehicles differently. One charges the same for trucks and cargo vans; another doesn't. With a fixed list, every new grouping would need a code and database change from us.

## What we give up

- **More setup for businesses.** Four packages and five sizes is 20 prices. The starter catalog fills in the first set.
- **Prices can be missing.** After adding a size, a package may have no price for it. The app must ask for one.
- **No comparing between businesses.** One business's "Truck" isn't the same as another's.
- **Two more tables** to read when building a quote.

## Alternatives

- **A fixed list for everyone** is simpler, but can't handle the truck and van example.
- **A fixed list with an "other" size** still can't price two extra sizes differently.
- **Prices in one JSON column** needs fewer tables, but the database couldn't check the prices or stop one from pointing at a deleted size.
