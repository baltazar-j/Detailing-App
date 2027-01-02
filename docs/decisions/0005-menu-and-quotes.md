# 0005: How the menu and quotes are stored

Status: accepted, January 2027

## Decision

- **Packages and add-ons are separate tables**, grouped by categories the business edits.
- **There are no condition levels.** Heavy dirt and pet hair are add-ons, mostly with a "starting at" price.
- **Only the detailer changes add-ons.** The customer views the quote and approves it.
- **Quotes copy the menu** instead of pointing at it for names and prices.
- **A missing price is a missing row.** The database rejects a package price of $0.

## Why

- A package needs a price for every size and an included list. An add-on has one price and a price type. In one table, half the columns would be empty and the database could check less.
- One fewer step when quoting: the detailer picks a package, then adds what the car needs.
- If customers could change add-ons, the total and the job length could change after the detailer planned the day.

## What we give up

- **A combined menu takes two reads**, one for packages and one for add-ons. Each has its own order within a category.
- **Quotes repeat data** that is also in the menu. That is what keeps old quotes unchanged.
- **Customers can't add extras themselves.** They have to ask the detailer, who sends a new version.
- **Add-ons cost the same for every size.** The detailer can still change the price on the quote.

## Alternatives

- **One table for all menu items** makes a mixed order easy, but needs many "only if it's a package" rules.
- **A table for "What's included" lines** would let us track each line. We only show them, so a list on the package is enough.
