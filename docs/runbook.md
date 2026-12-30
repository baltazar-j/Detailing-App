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

Cloudflare builds from GitHub and serves the app as a Worker with static files, set up in `wrangler.jsonc`.

In the Cloudflare dashboard, open the `detaily` Worker, then **Settings → Builds**. It has two tabs, and each keeps its own settings:

| Setting                   | Production tab                                          | Previews Base tab      |
| ------------------------- | ------------------------------------------------------- | ---------------------- |
| Used for                  | `main`, the live app                                    | Every other branch     |
| Build command             | `npm run build`                                         | `npm run build`        |
| Deploy or preview command | `npx wrangler deploy`                                   | `npx wrangler preview` |
| API token                 | A working Workers Builds token                          | The same token         |
| Variables                 | `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` | The same two names     |

Preview addresses are open to anyone with the link, so the Previews Base tab must always point at the `dev` Supabase project. The Production tab points at `dev` for now too. Switch it to the real project before any real business signs up.

A build without both variables fails on purpose, because the app can't start without them. They are read during the build, so start a new build after changing one. **Retry build** rebuilds the same branch as before.

If a build uses the wrong Node version, set the `NODE_VERSION` build variable to the version in `.nvmrc`.

## Sign-in on a hosted Supabase project

In the Supabase dashboard, under **Authentication → URL Configuration**:

- **Site URL:** the live app address.
- **Redirect URLs:** every other address people sign in from, such as preview addresses.

A sign-in link sent from an address that isn't listed opens the Site URL instead.

Supabase's built-in email only delivers to members of the project's organization and allows a few emails an hour. Set up our own email sender before the pilot.

## Keys

- Variables starting with `VITE_` are built into the app and visible to anyone. Only the Supabase URL and publishable key belong there.
- Secret keys live only in Supabase function secrets and GitHub Actions secrets.
- `.env.local` is ignored by git. Don't commit it.
