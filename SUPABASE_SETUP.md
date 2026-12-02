# Supabase setup for ATIA Management

## Files
- `supabase-config.js` contains the Supabase project URL and publishable key. Publishable keys are intended for client applications; never put a `service_role` or secret key in this file.
- `supabase/schema.sql` creates member profiles, training-photo metadata, row-level security policies, and a private Storage bucket.

## Setup
1. In Supabase, open **SQL Editor**, paste and run `supabase/schema.sql`.
2. In **Authentication > Providers**, enable Email (email/password).
3. Create the first account using Supabase Authentication. New accounts are assigned the `member` role by default.
4. Promote the trusted administrator in SQL Editor, replacing the email with the administrator account email:

```sql
update public.profiles p
set role = 'admin'
from auth.users u
where p.id = u.id and u.email = 'admin@example.com';
```

5. Keep email confirmation enabled for production. Members should not be given access to the existing local-storage admin credentials.

## Important
This is the secure database foundation, not yet the complete app integration. The current `index.html` still uses localStorage/custom login. The UI must be updated to use Supabase Auth, profile roles, Storage uploads, and signed image URLs before member accounts and shared photos work in the live app. Creating accounts from an admin UI must use a server-side Supabase Edge Function; never expose the service-role key in the browser or repository.
