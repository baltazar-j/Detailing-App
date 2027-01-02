# Detailing-App

An app to streamline detailing business operations to ensure the owner stays focused on more volume rather than logistics. We are building it as a monolith to ship fast and fail fast.

## Run it

Needs Node 22.12 or newer (CI uses the version in `.nvmrc`).

```sh
git clone https://github.com/baltazar-j/Detailing-App.git
cd Detailing-App
npm install
cp .env.example .env.local
npm run dev
npm run check
```

`npm run dev` prints a local address to open. `npm run check` runs everything CI does: formatting, lint, types, tests and build.

For the local database and deploy steps, see [docs/runbook.md](docs/runbook.md).

## Sign-in

People sign in with an emailed link, with no password. The code is in `src/data/auth.ts`. The app needs the settings in `.env.local`; the runbook explains how to fill them in. Local sign-in emails aren't really sent. They land in the inbox at http://127.0.0.1:54324.

## Where things go

| Folder     | What belongs there                                          |
| ---------- | ----------------------------------------------------------- |
| `src/app`  | React screens                                               |
| `src/core` | Pricing and other business logic, plain TypeScript only     |
| `src/data` | The only code that talks to Supabase                        |
| `supabase` | Local Supabase settings, and later migrations and functions |

Lint fails if `src/core` or `src/app` breaks these rules.
