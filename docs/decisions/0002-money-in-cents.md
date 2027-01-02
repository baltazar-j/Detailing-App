# 0002: Money is whole cents

Status: accepted, January 2027

## Decision

Every amount is a whole number of cents, in the database, the API and the app. $12.50 is `1250`. We turn it into dollars only to show it, with `formatCents` in `src/core/money.ts`.

## Why

Decimal numbers in JavaScript can't hold every amount exactly: `0.1 + 0.2` gives `0.30000000000000004`. The phone and the server must reach the same total, to the cent, or a customer could approve a different price from the one we save.

## What follows from it

- Percentages, such as tax, can give part of a cent. The pricing module rounds them in one place (task S1-4).
- `formatCents` throws an error if it's given part of a cent, so mistakes show up early.
