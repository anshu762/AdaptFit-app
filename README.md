# AdaptFit

Adaptive training for athletes with disabilities. Flutter app, Node/Express API, Postgres (Neon).
AdaptFit builds a weekly plan from an athlete's ability profile, equipment and goals, then adapts it from
RPE, completion and pain. The plan engine is rule-based and deterministic, with no black-box AI.

> **Safety:** AdaptFit is not medical advice. Users confirm medical clearance at sign-up. A pain flag stops
> progression and recommends a professional. All 58 seed exercises are `coach_reviewed: false` until a qualified
> adaptive-sport coach reviews them.

## Repository layout

```
backend/    Node 22 + Express API, SQL migrations, rule engine, Jest tests
frontend/   Flutter app (Material 3, provider), widget and unit tests
.github/    CI: backend tests on Postgres 16, Flutter analyze + test
```

## Quick start

### 1. Database (Neon or any Postgres 14+)
```bash
cd backend
cp .env.example .env        # set DATABASE_URL and a long random JWT_SECRET
npm install
npm run setup               # runs migrations, then seeds equipment and exercises
npm run dev                 # API on http://localhost:4000
```
Neon: copy the pooled connection string into `DATABASE_URL` (it needs `?sslmode=require`).
Generate a secret with `node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"`.

Migrations are forward-only SQL files in `backend/migrations/`. `npm run migrate` is safe to re-run.
`npm run seed` is idempotent and does not touch athlete data.

### 2. Flutter app
```bash
cd frontend
bash tool/setup_platforms.sh            # one time: generates android/ios/web, INTERNET permission, minSdk 23
flutter run                             # Android emulator uses 10.0.2.2:4000
flutter run -d chrome                   # web uses localhost:4000
flutter run --dart-define=API_BASE_URL=https://api.example.com
```

### 3. Tests
```bash
cd backend && npm test                  # 53 tests, in-memory Postgres (pg-mem)
cd frontend && flutter analyze && flutter test
```

## API (all under `/api`)

| Area | Endpoints |
|---|---|
| Auth | `POST /auth/register`, `/auth/login`, `/auth/forgot`, `/auth/reset` |
| Account | `GET /me`, `GET /me/export`, `DELETE /me`, `POST /me/consents`, `/me/coach-links*` |
| Profile | `GET /profile`, `PUT /profile/athlete`, `/profile/ability`, `/profile/equipment` |
| Catalogue | `GET /meta/options`, `GET|POST /equipment`, `GET /exercises`, `GET /exercises/:id` |
| Plans | `POST /plans/generate`, `GET /plans/current`, `GET /plans`, `GET /plans/:id`, `POST /plans/adapt`, `GET .../alternatives`, `POST .../substitute` |
| Workouts | `POST|GET /workouts`, `GET|DELETE /workouts/:id` |
| Progress | `GET /analytics/summary` |
| Coach | `POST /coach/link`, `GET /coach/athletes`, `GET|DELETE /coach/athletes/:id` |

## How it meets the requirements

| Requirement | Where |
|---|---|
| FR-1 auth, password reset | `routes/auth.js`, Flutter auth screens |
| FR-2 onboarding | `screens/onboarding/` |
| FR-3 ability profile and exclusions | `routes/profile.js`, `services/eligibility.js` |
| FR-4 equipment and custom items | `routes/catalog.js`, `data/equipment.js` |
| FR-5 tagged exercise library | `data/exercises.js`, `screens/library/` |
| FR-6 plan generator (versioned) | `services/planGenerator.js`, `GENERATOR_VERSION` |
| FR-7 workout logging, RPE, pain flag | `routes/workouts.js`, `screens/workout/` |
| FR-8 adaptation | `services/adaptation.js`, capped at +10% per week |
| FR-9 progress dashboard | `services/analytics.js`, `screens/progress/` |
| Safety, consent, privacy | versioned consents, export and delete (DPDP-style), pain stops progression |
| No regressions | tests per feature, immutable plans, migrations only, feature flags, CI, changelog |

Plans are immutable. Regeneration or adaptation inserts a new `(week_start, version)` row, so earlier plans stay readable.
The generator is seeded and deterministic. A test matrix of about 14,000 profile combinations checks that excluded or
ineligible exercises never appear in a plan.

## Deploy the API to Render

1. Push this repo to GitHub (the `.gitignore` keeps `.env` and `node_modules` out).
2. Render > **New > Blueprint** > pick the repo. It reads `render.yaml`.
3. When asked, paste your Neon `DATABASE_URL` (use `sslmode=verify-full` at the end).
   `JWT_SECRET` is generated for you.
4. After the first deploy, open `https://<your-service>.onrender.com/health`. It should return `{"status":"ok"}`.

The free plan sleeps after about 15 minutes idle, so the first request after a pause can take up to a minute.

## Build the Android APK

```powershell
cd frontend
flutter build apk --release --dart-define=API_BASE_URL=https://<your-service>.onrender.com
```
The file is `build\app\outputs\flutter-apk\app-release.apk`. Add `--split-per-abi` for smaller per-CPU files.
This APK is signed with the debug key, which is fine for sharing and testing but not for the Play Store.

## Verification status (be aware)

- **Backend:** 53 Jest tests pass. Migrate, seed and an API smoke test (register, profile, equipment, plan) were also run
  against a real Postgres 16.
- **Flutter:** the code was written without a Flutter SDK in the build environment. It has been syntax-parsed and
  import-audited, but **`flutter analyze` and `flutter test` have not been run.** Run them first and expect to fix a
  small number of compile or lint issues. CI will do this on every push.

## Known limitations

- Password reset: the API returns `dev_reset_token` only outside production. Production needs an email provider.
- The exercise library needs review by a qualified coach before real use.
- Accessibility testing with real users and the Phase 7 feedback collection are manual steps.
- pg-mem is an emulator used for speed. Final verification should use real Postgres, as CI does.