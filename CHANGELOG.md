# Changelog

## 1.0.0 (2026-12-19)
Initial full build covering phases 0 to 6 of the requirements document.

### Added
- **Phase 0**: repository, CI (backend tests on Postgres 16, Flutter analyze and test), branching rules, migrations runner, full schema.
- **Phase 1**: accounts (register, login, password reset), safety disclaimer, medical-clearance and health-data consent screens with stored, versioned consent records.
- **Phase 2**: onboarding (sport, goal, experience, days, session length), ability profile, equipment catalogue plus custom equipment, profile editing.
- **Phase 3**: 58-exercise starter library (wheelchair basketball and general fitness) with search and filters. All entries `coach_reviewed = false` until a coach signs off.
- **Phase 4**: rule-based plan generator v1.0.0 (ability, equipment, pain-area and exclusion filters, weekly template by goal and days), plan screens, substitution.
- **Phase 5**: workout logging (sets, reps, load, duration, RPE, pain flag) and history.
- **Phase 6**: adaptation rules (pain hold, deload, reduce, progress, maintain), versioned next-week regeneration, progress dashboard.
- Coach view (athlete-approved links), data export and account deletion.

### Tests
- 53 backend tests: generator safety matrix (~14,000 profile combinations), adaptation scenarios, analytics, and an end-to-end API flow.
