# Working agreement

These rules exist so new work never breaks working features.

## Branching
- `main`: always releasable. Only merged via pull request with green CI. Each phase ends with a tag (`v0.1.0-phase0` ... `v1.0.0`).
- `develop`: integration branch for the current phase.
- `feature/<phase>-<short-name>` (e.g. `feature/p4-substitution`): branch from `develop`, one feature each.
- `hotfix/<name>`: branch from `main`, merged to both `main` and `develop`.

## Before you move on from a feature or phase
1. Write automated tests for the feature first or alongside it.
2. `cd backend && npm test` and `cd frontend && flutter analyze && flutter test` must pass. CI runs both on every commit.
3. Database changes are **new numbered files** in `backend/migrations/`. Never edit an applied migration. Never change the database by hand.
4. Changing plan-generation rules? Bump `GENERATOR_VERSION` in `backend/src/services/planGenerator.js`. Older plans stay in the database untouched.
5. Unfinished work ships behind a flag in `backend/src/config.js` (`flags`) and stays `false` until its checks pass.
6. Add a line to `CHANGELOG.md`.
7. Tag the release at the end of the phase: `git tag -a v0.4.0-phase4 -m "Plan generator" && git push --tags`. Roll back by deploying the previous tag.

## Content safety
Exercises ship with `coach_reviewed = false`. A qualified coach or physiotherapist reviews each one, then an admin sets `coach_reviewed = true` in the database. Do not hard-code approval.
