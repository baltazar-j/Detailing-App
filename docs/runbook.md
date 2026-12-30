# Runbook

## Local Supabase

Needs Docker Desktop running and the [Supabase CLI](https://supabase.com/docs/guides/cli).

```sh
supabase start
cp .env.example .env.local
supabase status
```

Copy the publishable key from `supabase status` into `.env.local`. The first start downloads several images, so it takes longer.

| Address                | What it is                              |
| ---------------------- | --------------------------------------- |
| http://127.0.0.1:54321 | API                                     |
| http://127.0.0.1:54323 | Studio, to look at the database         |
| http://127.0.0.1:54324 | Inbox that catches local sign-in emails |

`supabase stop` shuts it down and keeps the data. `supabase db reset` wipes the local database and rebuilds it from the repo.

## Deploy the app

Cloudflare Pages builds from GitHub. Set it up once, from the account that owns the project:

1. In the Cloudflare dashboard, create a Pages project and connect this GitHub repo.
2. Use these settings:

   | Setting                | Value           |
   | ---------------------- | --------------- |
   | Production branch      | `main`          |
   | Build command          | `npm run build` |
   | Build output directory | `dist`          |

3. Deploy, then open the address on both phones.

After that, a push to `main` updates the live app. Pushes to other branches get their own preview address.

If a build uses the wrong Node version, set the `NODE_VERSION` build variable to the version in `.nvmrc`.

## Keys

- Variables starting with `VITE_` are built into the app and visible to anyone. Only the Supabase URL and publishable key belong there.
- Secret keys live only in Supabase function secrets and GitHub Actions secrets.
- `.env.local` is ignored by git. Don't commit it.
