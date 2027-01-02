# Detaily

Installable, mobile-first web app for small mobile auto-detailing businesses (a few jobs here and there).
Core loop: quote -> send -> customer approves -> schedule -> do the job with photos -> get paid -> receipt.
Built to be lightweight and low-cost, and usable by a business with no help from us.

## Scope: vital features (the first release)
1. Sign-in and business setup: magic-link login; business name, phone, e-Transfer email; optional tax rate (off by default).
2. Editable price catalog: categories of packages and add-ons; packages have a price, duration and "What's included" list, priced by the business's own vehicle sizes; pre-loaded with a default menu.
3. Quote builder: client by phone, vehicle and size, package, add-ons, custom lines, editable price on every line, discount or extra charge at the end, live total.
4. Public quote link with Approve: itemized invoice-style view or a one-line "package for car" summary; customer approves (only the detailer changes add-ons), sees e-Transfer instructions.
5. Edit quote on site: a change creates a new quote version (old one kept); customer re-approves or the operator marks it approved verbally; can attach a Before photo.
6. Jobs and Today screen: schedule date and time from an approved quote; today and upcoming lists; status scheduled -> in progress -> done -> paid; Navigate and "On my way" text buttons.
7. Before and After photos: simple online upload with capture time recorded, retry on failure.
8. Mark paid and receipt link: cash or e-Transfer; itemized public receipt page with photos.
9. Client list: created from phone number; job history; repeat last job.
10. Installable and live: real URL, add to home screen, error tracking, basic backups.

## Scope: later (do not build until the vital features work end to end)
Follow-up reminders (3 or 6 months) - first thing after the vital features; offline photo queue (save locally, upload later, retry on foreground, "not uploaded" badge, persistent storage); paste-to-quote with an LLM plus an evaluation set (the LLM only fills the quote inputs, core sets all prices); calendar download or feed; customer picks a time slot on the quote; deposits and card payments; mileage log and expense receipts with OCR; weather reschedule text; client merge and fleet accounts; crew and multiple workers (an assigned worker column already exists); other trades via presets; Shopify integration; Web Push; generated API docs, changelog automation, property tests; scheduled photo cleanup (keep 1 year); move photo storage to Cloudflare R2 if cost grows.

## Stack
React + TypeScript + Vite + Tailwind, hosted on Cloudflare as a Worker with static files.
Supabase: magic-link Auth, Postgres with row rules per business, private Storage bucket, one small Hono API in an Edge Function.
Vitest, GitHub Actions CI, Sentry for errors.
Environments: local Supabase (daily work), dev (free test project in its own org), prod (own org, upgrade to Pro before real users).
Git: `main` = prod, `dev` = integration, task branches like `s1-3-pricing-module`. PRs go into `dev`, the other dev reviews each one, `dev` merges to `main` at the end of each stretch.

## Rules
- Money is integer cents everywhere.
- `src/core` is pure TypeScript (no React, no Supabase, no Node-only APIs). The same code previews totals on the phone and computes saved totals on the server.
- `src/data` is the only place that imports supabase-js (enforce with a lint rule).
- No business logic in SQL triggers or row rules; row rules only control access.
- Sent quotes are snapshots. Catalog changes never alter them.
- Pricing: package price by vehicle size (each business edits its own list, up to 100) + add-ons (fixed, starting at, or per unit). Heavy dirt and pet hair are add-ons; there are no condition tiers. A missing price is never $0. Every line is editable, plus one adjustment at the end: a discount or an extra charge. Tax is optional.
- Public quote and receipt pages use long random tokens (128 bits or more) and rate limits. The server recalculates totals before locking an approval.
- Photos: private bucket, path `business_id/job_id/photo-id.jpg` plus a thumbnail. Access is limited to the business through the memberships table. Expiring signed links only.
- Slow phones: initial JS under about 200 KB compressed, code-split screens, no UI kit or animation library, photos about 250 KB plus a thumbnail of about 20 KB, lists load 20 rows at a time.
- Never commit keys or passwords. Secrets live in Supabase and GitHub secret stores.
- Every task is one 2-3 hour session: tests for business logic, docs updated in the same PR, conventional commits (feat:, fix:, docs:).
- When a decision changes the stack, access, workflow or a task, update the "How We Build It" plan in the same PR.
- Tests first: the `test-writer` agent writes failing tests, then the `builder` agent makes them pass without changing them.

## Build order
Prep (P1-P5), then Stretch 1 (schema, pricing module, quote builder, public quote link), Stretch 2 (jobs, photos, paid, receipt, clients), Stretch 3 (install, polish, pilot, docs).
Task IDs P1-P5, S1-1 to S1-13, S2-1 to S2-11, S3-1 to S3-7 are in `docs/planning/How We Build It — Stack, Access and Task Plan/How We Build It — Stack, Access and Task Plan.md`. Product scope and cut order are in `docs/planning/Detailing App — Jan 6 Launch Roadmap.md`. Decisions are in `docs/decisions/`.
If time runs short, cut in this order: repeat-last-job, client history detail, customer re-approval on site (keep "approved verbally").

## Status
P1: accounts exist; confirm both developers can open Supabase and Cloudflare, and `CONTRIBUTING.md` isn't written.
P2 done. P3: deployed; local Supabase still to be checked on the second laptop.
P4: sign-in works online on one phone; the second developer still has to try it. P5 done.
S1-1 and S1-2 built, waiting for review. Next: S1-3 (pricing module), then S1-6 (data layer). S1-5 (app shell) can start any time.
