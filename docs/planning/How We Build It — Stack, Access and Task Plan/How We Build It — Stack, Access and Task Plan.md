# How We Build It — Stack, Access and Task Plan

Dec 3, 2026 · @J J · Kept up to date as decisions change; last updated Jan 2, 2027

## Stack and slow-phone rules

One React web app on Cloudflare plus Supabase keeps cost near $0 while building and about $25/mo once real businesses depend on it.

| Layer | Choice | Why | Cost |
| --- | --- | --- | --- |
| App | React, TypeScript, Vite, Tailwind, installable web app | You both know it; small builds | Free |
| Hosting | Cloudflare Worker with static files | Free static hosting, fast worldwide | Free |
| Login | Supabase Auth, email magic link | No passwords to store or reset | Free tier |
| Database | Supabase Postgres | Plain SQL with row rules per business | Free tier; Pro $25/mo before launch |
| Photos | Supabase Storage, private bucket | Same login and rules as the database | Free tier has 1 GB; more on Pro |
| Server code | One small Hono API in a Supabase Edge Function | Public quote and receipt routes, server-side price checks | Included |
| Pricing logic | One TypeScript module with Vitest tests | Same code previews on the phone and totals on the server | Free |
| Checks | GitHub Actions: lint, type check, app tests and database tests on every pull request | Catches mistakes before review | Free |
| Errors | Sentry free tier | See crashes from real phones | Free |

The pricing module avoids Node-only features, so it runs in the browser and in Supabase's Deno-based functions unchanged.

### Rules for slow phones

These are our own targets, checked in every PR.

- First screen loads in under 3 seconds with Chrome's "slow 4G" throttle on, and initial JavaScript stays under about 200 KB compressed. Read the build size report on each PR.
- Each screen's code loads only when that screen opens.
- No UI kit and no animation library. If React itself proves too heavy, Preact is a drop-in swap later.
- Photos are compressed on the phone to about 250 KB, with a thumbnail of about 20 KB. Lists show thumbnails only.
- Lists load 20 rows at a time.
- The app shell and menu are cached on the phone, so the app opens quickly on weak signal.
- Test on the oldest phone either of you, or the first business, owns.

### Starting with data

One command, `supabase db reset`, rebuilds your local database with a demo business, the default menu and 5 clients, so a fresh checkout is usable in minutes (task S1-6).

## Team access and secrets

Nobody shares a password. Each of you gets your own login to GitHub, Supabase and Cloudflare through an invitation, and secret keys live only in places the app can't leak them.

| Who or what | How access works | Rule |
| --- | --- | --- |
| Your partner | Invited by email to the GitHub repo, the Supabase organization and Cloudflare, each with their own login | Turn on two-factor sign-in on all three |
| Secret keys (service-role key, link-signing secret) | Stored only as Supabase function secrets and GitHub Actions secrets | Never in the repo, the app code or a chat; the browser only ever holds the public key |
| Local development | Each of you runs your own local Supabase (`supabase start`) with demo data | Nobody tests on the live database |
| Hosted projects | `detaily-dev` for testing and a separate one for real businesses; the account owner invites the other as admin | The real one stays untouched until launch, and moves to its own organization before the Pro upgrade |
| A business | Signs in with an email magic link; a memberships table ties their user to one business | Row rules let them reach only their own business's rows and photos. They can't change a sent or approved quote, and never see Supabase |
| A customer | No account; opens a link with a long random token | Sees only that one quote or receipt |
| Future crew members | Another memberships row with a worker role | Not at launch; the table is ready for it |

## Photos and business access

Every photo sits in one private bucket under its own business's folder, and the only ways to see it are a signed-in session for that business or a short-lived link the server hands out.

![Diagram: Each business reaches only its own rows and photos (access paths · operator and customer to Supabase)](images/chart-ac9fe7a85a928170.png)

+ Operator · signed in with email
+ Customer · opens a link, no login
+ App · Cloudflare
+ Edge function · checks the token
+ Supabase
  + Login · email magic link
  + Database · rows tied to a business
  + Private photos (highlighted) · a folder per business
+ Operator → App: login session
+ App → Supabase: own data
+ Customer → Edge function: token link
+ Edge function → Supabase: temp links

The operator's app uses the user's login, so the database checks the business on every request. A customer never touches Supabase: the edge function checks the link token and returns links for that one job.

- **Path.** `business_id/job_id/photo-id.jpg`, with a matching thumbnail file beside it.
- **Rule.** A storage policy lets a signed-in user read and write only paths that start with their own business id, found through the memberships table. A test proves business A can't read business B's photos (task S2-4).
- **Operator view.** The app asks for signed links that expire in about an hour: thumbnails in lists, the full image on tap.
- **Customer receipt.** The edge function checks the receipt token, then returns signed links for that job's photos that expire in minutes.
- **Upload.** The phone compresses first, then uploads straight to storage with the user's login. The capture time goes in the photos table.
- **Later.** Photos are kept for 1 year, with a scheduled cleanup added after launch, and a move to Cloudflare R2 if storage cost ever grows. The app calls one small photo helper (task S2-5), so that swap stays small.

## How we work

Each task fits one 2-3 hour session, and it isn't done until its tests and docs ship in the same pull request (PR).

1. **One task, one branch, one PR.** Name the branch after the task, such as `s1-3-pricing-module`.
2. **The other person reviews every PR** and checks the "Docs updated?" box. Approving means you could explain the change to someone else.
3. **Done means:** it works on a phone, CI checks pass, business logic has tests, the docs are updated, and you've read the build size report.
4. **Last 15 minutes of a session** go to docs and the PR description, not new code.
5. **Pair first, then split.** Prep and the first schema task are paired. After that, one of you (Dev A) takes data, pricing and API tasks, and the other (Dev B) takes screens. Swap for at least one task so you both know the whole system. You choose who is A and who is B.
6. **Agree contracts before splitting.** The pricing module's types and the API routes get merged first, so screens and server can be built in parallel.
7. **Tests come first.** The `test-writer` agent in `.claude/agents` writes failing tests from the task's "Done when" line, then the `builder` agent makes them pass without changing them.
8. **Plans stay true.** When a decision changes how we build, update this page in the same PR.
9. **Commit messages** start with `feat:`, `fix:` or `docs:`.

### Where each doc lives

| Doc | Where | Written in |
| --- | --- | --- |
| How to run it, in 5 commands | `README.md` | P2, refreshed in S3-5 |
| Access, branches, review rules | `CONTRIBUTING.md` | P1 |
| Decisions: stack, money in cents, photo storage | `docs/decisions/` | P5, then whenever we choose between real options |
| Database notes | `docs/database.md` and `COMMENT ON COLUMN` in migrations | S1-1 |
| Pricing rules | `docs/pricing.md`, TSDoc, plain-English test names | S1-3 |
| Screen conventions | `docs/ui.md` | S1-5 |
| API routes | `docs/api.md` | S1-11 |
| Photo access | `docs/photos.md` | S2-4 |
| Deploy, keys, backup restore | `docs/runbook.md` | P3, S3-2 |
| Weekly notes (15-minute sync) | `docs/dev-log.md` | Every week |
| One-page guide for businesses | `docs/user-guide.md` | S3-5 |

## Prep tasks

Four paired sessions get you to a deployed empty app both of you can sign into; a fifth is a good use of spare time. Tasks run in order, and "Who" is Pair, Dev A (data, pricing, API) or Dev B (screens).

| ID | Task | Who | Done when | Docs |
| --- | --- | --- | --- | --- |
| P1 | Accounts and invites: create the GitHub repo, Supabase project and Cloudflare project, invite each other, turn on two-factor sign-in, pick a password manager | Pair | You can both open all three dashboards with your own logins | Access section of `CONTRIBUTING.md` |
| P2 | Repo scaffold: Vite, React, TypeScript, Tailwind, ESLint, Prettier, Vitest, folders for app, pricing module and Supabase, GitHub Actions for lint, type check and tests | Pair | CI is green on a push to the main branch | `README.md` with the run commands |
| P3 | Deploy the empty app to Cloudflare and start Supabase locally with `.env.example` files | Pair | The deployed URL opens on both phones and local Supabase runs on both laptops | Deploy steps in `docs/runbook.md` |
| P4 | Magic-link sign-in and sign-out on the deployed URL, ending on a blank Today screen | Pair | Both of you sign in on a phone from the live URL | Auth note in `README.md` |
| P5 | First decision records (stack, money in cents, photos in a private Supabase bucket), PR template, branch rule requiring one review | Pair | A new PR shows the template and can't merge without a review | `docs/decisions/0001` to `0003`, `.github/pull_request_template.md` |

Not a coding task, but needed early: get the first business's real price list and 3 past quotes. P5 can slip into the start of Stretch 1 if prep runs long.

## Stretch 1 tasks

Thirteen sessions take you from an empty database to a quote sent from one phone and approved on another. S1-1 to S1-4 come first, because the screens depend on the schema and the pricing module.

| ID | Task | Who | Done when | Docs |
| --- | --- | --- | --- | --- |
| S1-1 | Database schema v1: businesses, memberships, menu (sizes, categories, packages, add-ons), clients, vehicles, quotes, quote versions, quote lines; money in whole cents; phone numbers in one format | Pair | Migration applies on a fresh local database | `COMMENT ON COLUMN` notes, `docs/database.md` |
| S1-2 | Row rules on every table through memberships, a lock on sent and approved quotes, a `create_business` function for sign-up, an automated cross-business test, and database tests in CI | Dev A | Tests prove business A can't read or change business B, and a sent quote can't be edited | Access section of `docs/database.md` |
| S1-3 | Pricing module v1: package price and duration by vehicle size, add-ons (fixed, starting at, per unit), custom lines, per-line price override, discount or extra charge at the end, all in cents | Dev A | At least 10 table-driven tests pass; a short script prints a quote for a dog-hair SUV | `docs/pricing.md`, TSDoc, plain-English test names |
| S1-4 | Pricing module v2: rounding rule choice, optional tax, a snapshot function for sent quotes | Dev A | A test shows a later menu change leaves a sent quote unchanged | Update `docs/pricing.md` |
| S1-5 | App shell: routes, bottom tabs, loading, empty and error states, code splitting per screen, build size report | Dev B | Tabs work on a phone and CI prints the bundle size | `docs/ui.md` |
| S1-6 | Data layer: the only place the app talks to Supabase (lint rule enforces it), plus a seed so `supabase db reset` loads a demo business, the default menu and 5 clients | Dev A | A fresh checkout shows demo data | Quick-start section of `README.md` |
| S1-7 | Onboarding screen: business name, phone, e-Transfer email, optional tax; calls `create_business`, which makes the business and membership and loads the default menu | Dev B | A new sign-up lands on Today with the default menu | Update `docs/ui.md` |
| S1-8 | Menu screen: the business's own vehicle sizes, categories, packages with a price, duration and "What's included" list, add-ons, all editable | Dev B | Editing a price shows up in the next new quote | Add screen notes to `docs/ui.md` |
| S1-9 | Quote builder, part 1: find or create a client by phone, vehicle and size, package, live total from the pricing module | Dev B | Picking a package updates the total on a phone | Update `docs/ui.md` |
| S1-10 | Quote builder, part 2: add-ons, custom lines, edit any line price (the only way below a "starting at" price), discount or extra charge, sticky total, save draft | Dev B | A quote with an overridden price saves and reloads with the same total | Update `docs/ui.md` |
| S1-11 | Send-quote route: the server recalculates with the same pricing module, saves a quote version, creates a long random link token and returns the link. A line saved at the same moment must not slip into the sent quote | Dev A | Calling it returns a link and a stored version whose total matches the phone's and its own lines | `docs/api.md` |
| S1-12 | Public quote page: itemized invoice-style view and one-line summary view | Dev B | The link opens on a second phone without logging in | Update `docs/ui.md` |
| S1-13 | Approve route: recalculate, lock that version, rate limit, reject bad tokens | Dev A | Approving on phone B shows Approved on phone A, with matching totals in cents | Update `docs/api.md` |

**Gate:** send a quote from one phone, approve it on another, and see Approved on the first. Write the result in `docs/dev-log.md`.

## Stretch 2 tasks

Eleven sessions turn an approved quote into a finished, paid job with photos and a receipt. Dev A's data and photo-storage tasks (S2-1, S2-4, S2-5) come before the screens that use them.

| ID | Task | Who | Done when | Docs |
| --- | --- | --- | --- | --- |
| S2-1 | Jobs table and status module: scheduled, in progress, done, paid; invalid moves rejected | Dev A | Tests prove a job can't skip from scheduled to paid | `docs/database.md`, TSDoc |
| S2-2 | On-site quote edit: a change creates a new quote version, keeps the old one, and supports "approved verbally" through a server route, since the app can't mark approvals itself | Dev A | A test shows the old version is unchanged after an edit | Update `docs/pricing.md` and `docs/api.md` |
| S2-3 | Today screen: Now card (Navigate, "On my way" text, Start), today and upcoming jobs, quotes awaiting approval; schedule a date and time from an approved quote | Dev B | An approved quote becomes a scheduled job that shows on Today | Update `docs/ui.md` |
| S2-4 | Photo storage: private bucket, folder-per-business rule, photos table, cross-business test | Dev A | Test proves business A can't read or write business B's photos | `docs/photos.md` |
| S2-5 | Photo helper: one place for uploads and signed links, thumbnails, receipt links through the edge function | Dev A | A thumbnail and a full image load through expiring links, and a receipt token returns that job's photos only | Update `docs/photos.md`, `docs/api.md` |
| S2-6 | Photo capture screen: camera, compress to about 250 KB plus a thumbnail of about 20 KB, record capture time, upload with progress, retry button on failure | Dev B | Six photos upload from a phone on mobile data, and a forced failure shows a retry that works | Update `docs/ui.md` |
| S2-7 | Edit-quote screen on site: change lines, send for re-approval or mark approved verbally, attach a Before photo | Dev B | The customer sees the new version and the old one stays in history | Update `docs/ui.md` |
| S2-8 | Mark-paid route and receipt link: cash or e-Transfer, receipt token, receipt data with photo links | Dev A | Marking paid creates a receipt link that shows line items and photos | Update `docs/api.md` |
| S2-9 | Mark-paid screen and public receipt page | Dev B | A receipt opens on a second phone with Before and After photos | Update `docs/ui.md` |
| S2-10 | Clients screen: search, job history, repeat last job | Dev B | Repeat last job opens a prefilled quote | Update `docs/ui.md` |
| S2-11 | Full-loop test on a real iPhone and an Android phone, then fix the worst problems | Pair | Three fake jobs run from quote to receipt on both phones | Fix list in `docs/dev-log.md` |

**Gate:** run three fake jobs start to finish, including one on-site quote edit.

## Stretch 3 tasks

Six sessions make the app installable, safe to hand to a stranger and tested by real detailers; S3-6 is a stretch. S3-7 was added in January 2027 and must be done before the pilot in S3-4.

| ID | Task | Who | Done when | Docs |
| --- | --- | --- | --- | --- |
| S3-1 | Install support: web app manifest, icons, install prompt with iPhone Add-to-Home-Screen steps, cached app shell and menu | Dev B | The app installs on both phones and opens with signal off | Update `docs/ui.md` |
| S3-2 | Error tracking with Sentry, upgrade Supabase to Pro, confirm secrets sit only in secret stores, restore one backup as a test | Dev A | A forced error appears in Sentry and a backup restores to a test database | `docs/runbook.md` |
| S3-3 | Polish and slow-phone pass: empty and error states, large tap targets, contrast, labels, throttled test against the size targets | Dev B | A new user goes from sign-up to a sent quote in under 2 minutes, and the size targets hold | Results in `docs/dev-log.md` |
| S3-4 | Demo business with sample data, pilot kit for 1-3 detailers, feedback log | Pair | Pilot users can sign in and finish a job without help | `docs/feedback.md` |
| S3-5 | Docs pass: README screenshots, decision records brought up to date, one-page guide for businesses | Pair | A stranger can follow the README and the guide to a working quote | `README.md`, `docs/user-guide.md`, `docs/decisions/` |
| S3-6 | If ahead: follow-up reminders (3 or 6 months) as a list on Today | Pair | A completed job can set a follow-up that appears when due | Update `docs/ui.md` and `docs/database.md` |
| S3-7 | Email sender: buy a domain, connect an email service to Supabase, raise the email limit. Supabase's built-in email only reaches our own team, about 2 an hour, on every plan | Dev A | Someone outside our Supabase organization gets a sign-in email and signs in | `docs/runbook.md` |

**Release:** once pilot feedback has been triaged. Anything bigger than a small fix goes on the later list.

## Open questions

Ticked questions are decided.

- [x] **Dev A and Dev B.** Decided: the repo owner is Dev A (data, pricing, API) and the partner is Dev B (screens).
- [x] **Account owner.** Decided: the repo owner owns the Supabase and Cloudflare accounts.
- [x] **Test project.** Decided: a separate free one, `detaily-dev`.
- [x] **Photo retention.** Decided: keep photos for 1 year. Revisit only if storage cost grows.
- [ ] **Test phones.** Decided: our own phones. Still open: what is the oldest phone the first business uses?
- [ ] **First business.** Who is it, and can they try a build once Stretch 3 starts?
- [x] **App name.** Decided: Detaily.
