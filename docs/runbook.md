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

Cloudflare builds from GitHub and serves the app as a Worker with static files, set up in `wrangler.jsonc`. In the Cloudflare dashboard, open the `detaily` Worker and check its build settings:

| Setting                              | Value                                                   |
| ------------------------------------ | ------------------------------------------------------- |
| Production branch                    | `main`                                                  |
| Build command                        | `npm run build`                                         |
| Deploy command                       | `npx wrangler deploy`                                   |
| Non-production branch deploy command | `npx wrangler versions upload`                          |
| Build variables                      | `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` |

A push to `main` updates the live app. With non-production branch builds turned on, other branches get their own preview address. A build without both variables fails on purpose, because the app can't start without them. They are read during the build, so rebuild after changing one.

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
