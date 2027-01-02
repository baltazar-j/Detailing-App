# 0003: Photos in a private Supabase bucket

Status: accepted, January 2027. Built in tasks S2-4 and S2-5.

## Decision

All photos go in one private Supabase Storage bucket, at `business_id/job_id/photo-id.jpg`, with a thumbnail beside each one. They open only through signed links that expire.

## Why

Photos can show licence plates, homes and damage, so they can't be public. Keeping them in Supabase means the same login and membership rules protect both the photos and the database.

## What follows from it

- A storage rule limits each business to its own folder, and a test must prove it.
- Customers have no login. The Edge Function checks their receipt link, then gives out short-lived links for that job only.
- The app reaches photos through one helper, so we could move to Cloudflare R2 later if storage gets expensive.
- We keep photos for 1 year. Automatic cleanup comes after launch.
