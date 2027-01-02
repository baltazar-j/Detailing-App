# 0001: Stack

Status: accepted, January 2027

## Decision

- **App:** React, TypeScript, Vite and Tailwind, as an installable web app.
- **Hosting:** Cloudflare, as a Worker that serves static files.
- **Backend:** Supabase for login, Postgres, photo storage and one small API in an Edge Function.
- **Login:** an emailed link, with no passwords.

## Why

We both know React, the builds are small enough for slow phones, and it costs close to nothing until real businesses use it. Supabase gives us login, database and storage with one set of access rules.

## What follows from it

- The plan said Cloudflare Pages. Cloudflare set the project up as a Worker instead, which does the same job for us, so we kept it.
- TypeScript stays on 6.0 until typescript-eslint supports 7.
- Supabase's built-in email sends about 2 messages an hour, only to members of our organization, on every plan. We need our own email sender before the pilot (task S3-7).
- Free Supabase projects pause after about a week without activity. The real project moves to Pro before the pilot.
