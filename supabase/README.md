# Stilltime cloud sync setup

The app is preconfigured with the project URL and public publishable key supplied by the owner. The publishable key is intended for client apps; never put a `service_role` or secret key in the app.

## One-time database setup

1. In the Supabase dashboard, open **SQL Editor** and run `migrations/202610230001_focus_sessions.sql`.
2. Keep **Enable Data API** enabled. **Automatically expose new tables** can stay disabled: this migration explicitly grants the required authenticated access. It also enables RLS and limits each user to their own rows.
3. In Authentication > URL Configuration, add `stilltime://auth/callback` to **Redirect URLs**. This lets a signup confirmation link reopen the macOS app instead of sending you to the default localhost address.
4. In the Stilltime app choose **Connect cloud**, then create an account or sign in with email and password. Signup and resend links use the Stilltime callback.
4. If earlier sessions are in the browser page rather than the macOS app, export a Stilltime backup from that page and import it in the app before first cloud sync. After sign-in, local sessions upload first and existing cloud sessions merge down.

New sessions sync after completion. On later app launches the app pulls and merges cloud sessions automatically. Failed network syncs leave the local copy untouched; use the Sessions tab's Export backup as a separate recovery path.

The same database and per-user rows can be used by future web, iOS, and Android clients. Each client should use a public publishable/anon key, Supabase Auth, and this RLS-protected `focus_sessions` table. Never ship a service role key to any client.
