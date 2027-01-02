# Detailing App — Roadmap

Dec 3, 2026 · @J J

## Goal

A detailer can run a real job from the app, but only if the first release is a small slice of the earlier 10-phase plan. The ten vital features below are what has to work end to end; everything else waits.

"Usable" means one detailer, on their own phone, can quote, send, get approval, schedule, photograph, get paid and send a receipt without us in the room.

## Vital for launch vs later

Ten features are vital because without any one of them a detailer can't finish a job in the app. Everything else waits.

### Vital for the first release

| # | Feature | What it means at launch | Why vital |
| --- | --- | --- | --- |
| 1 | Sign-in and business setup | Magic-link login; business name, phone, e-Transfer email, tax rate (0% allowed) | No users without it |
| 2 | Editable price catalog | Packages, add-ons and condition levels, pre-loaded with a detailing starter set | Operators change prices constantly |
| 3 | Quote builder | Client by phone, vehicle, package, condition level, add-ons, editable price on every line, discount or extra charge, live total | The core task; must be fast on a phone |
| 4 | Public quote link with Approve | Customer opens a link, sees the itemized quote, taps Approve, sees e-Transfer instructions | Replaces approvals buried in text threads |
| 5 | Edit quote on site | Change the quote when the car is worse than described; old version kept; customer re-approves or operator marks "approved verbally" | Condition rarely matches the text description |
| 6 | Jobs and Today screen | Pick date and time, today and upcoming lists, status from scheduled to paid, Navigate and "On my way" text buttons | Runs the working day |
| 7 | Before and After photos | Simple online upload with capture time recorded | Proof in a damage dispute |
| 8 | Mark paid and receipt link | Cash or e-Transfer, itemized receipt page the customer can open | Closes the loop |
| 9 | Client list | Created from the phone number, job history, "repeat last job" | Repeat customers are the business |
| 10 | Installable and live | Real URL, add to home screen, error tracking, basic backups | Usable without an app store |

### Later

| Feature | Why it waits |
| --- | --- |
| Follow-up reminders (3 or 6 months) | Small; first thing to add after launch, or sooner if we are ahead |
| Offline photo queue | Large build; covered below |
| Paste-to-quote with an LLM and evaluation set | Needs a working loop and real quotes first |
| Calendar download or feed | Convenience only; Today screen is the source of truth |
| Customer picks a time slot on the quote | Nice for booking, not needed to finish a job |
| Deposits and card payments | e-Transfer and cash cover launch |
| Mileage log and expense receipts | Valuable, but a separate feature set |
| Weather reschedule text | Operators can text manually |
| Client merge and fleet accounts | Only matters once duplicates appear |
| Crew and multiple workers | Launch is one operator; the database column is already planned |
| Other trades, Shopify, Web Push | Different customers or heavy setup |
| Generated API docs, changelog automation, property tests | Portfolio polish; add after real users |

## Build order

Feature work runs in three stretches after prep, and each one ends with something you can demo.

1. **Prep done.** Both of you can sign in on a deployed empty app, the repo and accounts are set up, the open questions below are answered, and the real price list is in hand.
2. **Stretch 1.** Shared setup, database, price catalog, quote builder and public quote link. Gate: send a quote from one phone, approve it on another, and the totals match.
3. **Stretch 2.** On-site quote edits, jobs and Today screen, Before and After photos, mark paid, receipt, client list. Gate: run three fake jobs start to finish.
4. **Stretch 3.** Onboarding, install prompt, error tracking, polish, and a pilot with 1-3 real detailers. Gate: a new user goes from sign-up to a sent quote in under 2 minutes.
5. **Release.**

At the midpoint we compare hours spent with this plan and cut from the list in the risks section if we are behind.

## Pricing: a starting point the operator can overwrite

The app builds a starting quote from the catalog, and the operator can change any price on it. Operators judge how deep a clean will be, so the condition level is a pick, not a calculation.

1. **Package.** The base service, priced by vehicle size.
2. **Condition level.** The operator's call on how deep the clean is (for example light, standard, heavy). Each level adds a set amount or a percentage from the catalog.
3. **Add-ons.** Optional lines the customer can switch on or off on the quote link.
4. **Manual changes.** Every line price is editable, and one adjustment at the end can be a discount or an extra charge.

Three rules keep it trustworthy. Money is stored in whole cents. A sent quote keeps the prices it was sent with, so changing the catalog later never rewrites old quotes. An on-site change creates a new quote version and leaves the old one in the history.

What we still need: a real price list from your friend and how they decide on depth. That sets the starter catalog (see open questions).

## Later: what the offline photo queue involves

An offline queue saves each photo on the phone first and uploads it later, so nothing is lost in a parkade with no signal. My estimate is about a week of focused work for the two of you, most of it testing.

1. **Capture.** Compress the photo to about 250 KB, record the capture time (and location if allowed), and print the timestamp onto the image.
2. **Save locally first.** Store it in the browser's IndexedDB with a "waiting" status.
3. **Upload when possible.** Send it with a signed upload link, mark it done on success, retry on failure.
4. **Retry triggers.** When the app opens, returns to the foreground or the network comes back. iPhone Safari has no background sync, so nothing uploads while the app is closed.
5. **Show it.** A visible "3 photos not uploaded" badge and a queue screen.
6. **Protect it.** Ask the browser for persistent storage so queued photos are less likely to be cleared.

The risk is iPhone behaviour, so the test is on a real iPhone: airplane mode, take 6 photos, force-close the app, reopen online, and all 6 upload with their original times.

At launch, photos upload immediately. If the upload fails the app shows an error and a retry button, and the photo stays on screen until it succeeds.

## Risks and what we cut first

The main risk is time: build hours are limited, so each risk below has a plan that protects the core loop.

| Risk | What we do |
| --- | --- |
| Prep slips and build time goes to setup instead of building | Finish the prep checklist first; the deployed empty shell is the gate |
| Hours fall short over the holidays | Check progress at the midpoint; cut in this order: repeat-last-job, client history detail, customer re-approval on site (keep "approved verbally") |
| Starter prices don't match how real detailers quote | Get your friend's real price list early and re-quote 3 past jobs in the app |
| iPhone quirks in the installed app | Test on a real iPhone by the end of Stretch 1, not just a desktop browser |
| Free Supabase projects pause after a week of no activity | Upgrade to Pro ($25/mo) before the pilot starts |
| Public quote and receipt links get guessed or abused | Long random tokens, rate limits, show only what the page needs |
| Tax rules unclear for detailing in BC | Tax rate is editable per business; confirm with an accountant before wide release |
| Two people editing the same code | Agree on shared data types and API routes before splitting work |

## Open questions

These decide scope or pricing; the plan above assumes the answer marked first where one is given.

- [ ] **Quote sharing.** Is a public link with an Approve button right for launch, or do your detailers just want to text a quote summary? (Plan assumes the link.)
- [ ] **Condition levels.** Does your friend use set tiers (light, standard, heavy) with set prices, or type a price each time? (Plan assumes tiers the operator can overwrite.)
- [x] **Vehicle size.** Decided: yes, and each business edits its own list of sizes. See `docs/decisions/0004-vehicle-sizes.md`.
- [ ] **Architecture.** Keep a small shared pricing module with tests and one small API for the public quote page, and skip the full monorepo, generated docs and changelog until after launch? (Plan assumes yes.)
- [ ] **Price list.** Can your friend share a real price list and 3 past quotes by Dec 12?
- [ ] **Pilot.** Which 1-3 detailers will try it during the pilot?
- [ ] **Roles.** Who owns the database and API, and who owns the phone screens? Pair on setup first.
- [ ] **App name.** Needed for the sign-in email and home-screen icon.
- [ ] **Tax.** What rate should the starter business use? BC PST on detailing needs an accountant's answer.
