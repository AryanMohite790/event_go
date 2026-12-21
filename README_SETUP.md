# Event.Go: Supabase database + Firebase auth

Your app now stores all data in **Supabase (Postgres)** and keeps **Firebase** for login.
Every request to Supabase carries the user's Firebase token, and the database decides
what that user may see and do (row level security).

Your zip contained only `lib/`, so this package does too. Copy `lib/` over yours and
add the other folders next to it.

## 1. One-time setup

### Firebase
1. Upgrade Authentication to **Identity Platform** (Firebase console → Authentication → *Upgrade*). Needs the Blaze plan.
2. Deploy the claim functions (Supabase requires `role: "authenticated"` in the token):
   ```
   cd firebase/functions && npm install && firebase deploy --only functions
   ```
3. Users who already registered: run `firebase/functions/backfill-existing-users.js` once (instructions inside), then have them log out and in.

### Supabase
1. Create a project.
2. SQL editor → run `supabase/migrations/20261210000000_init_eventgo.sql`.
3. Authentication → **Sign In / Providers → Third-party Auth → Add → Firebase**, enter your Firebase **project ID**.
4. Project settings → API: copy the **URL** and **anon** key. Never use the `service_role` key in the app.

### Flutter
1. Merge `pubspec.dependencies.yaml` into your `pubspec.yaml` (adds `supabase_flutter`, removes `shared_preferences`).
2. Run with your keys:
   ```
   flutter pub get
   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
   ```
   (or copy `.env.example` to `.env` and use `--dart-define-from-file=.env`)

## 2. Tests

| What | How | Status |
|---|---|---|
| 73 database checks: access rules, capacity, check-in, staff permissions, notification privacy | `psql -d <db> -f supabase/tests/00_mock_supabase.sql -f supabase/migrations/*.sql -f supabase/tests/01_rls_and_rpc_test.sql` on a scratch Postgres (**do not run `00_mock` on Supabase**) | **Passed** on Postgres 16 |
| Model ↔ database mapping incl. time zones | `flutter test` | Written, **not run** (no Flutter SDK available where I built this) |

## 3. What changed

**Data layer:** every service in `lib/features/*/services` now talks to Supabase. Public method names and signatures are unchanged, so screens needed almost no edits. `LocalStorageService` is removed.

**Now enforced by the database (previously only on-device):**
- Users can only act as themselves. Your EVG ID is `EVG-<Firebase UID>` and the database checks it against the token.
- Last seat can't be double-booked (atomic capacity check).
- Only the host, or staff with the *scan tickets* permission, can check tickets in.
- Only the host can invite staff, remove staff or set permissions; only the invitee can answer an invite.
- Notifications about other people's actions (publish, registration, check-in, invitation) are created by the database and can't be forged. Emails and phones are private; other users' names come from a limited lookup.
- Draft events are visible only to the host and staff.

**Other edits:**
- `main.dart`: initialises Supabase; the splash screen no longer hangs if you're offline.
- `staff_management_screen` / `staff_invitations_screen`: had hard-coded test IDs (`EVG-000001`, `EVT-10001`, `EVG-123456`) that the database would reject. They now use the signed-in user; `StaffManagementScreen` accepts `eventId:`.
- Staff screens now show invited users' names.
- Logout clears the cached profile.
- Analytics fetches per-event counts in parallel.

## 4. Things you should know
- **Not compiled:** I couldn't run Flutter here, so the Dart code was reviewed by hand but never built. Expect to fix a small typo or two on first build; send me the errors.
- **Staff screens aren't reachable from a real event page.** They're only linked from `RoleTestScreen` with a placeholder event id. Adding a "Manage staff" button on the host's event details screen is the natural next step.
- **Profile photos** are still a path on the phone, so they only show on that device. Supabase Storage is the fix.
- **Old local data** (events made while the app used on-device storage) is not migrated.
- Deleting a community now also deletes its events and their registrations.
- Staff must be given the *scan tickets* permission before they can scan (the old code never checked).
