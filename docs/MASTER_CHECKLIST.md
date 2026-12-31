# Master checklist

`[x]` was run and verified. `[~]` is written but not verified. `[ ]` is not done.

## Phase 1: Foundation
- [x] Workspace and tools inspected, Git repository already present
- [x] NestJS project, lockfile
- [~] Flutter Web project (no `pubspec.lock` until `flutter pub get` runs)
- [x] Docker Compose files parse
- [ ] Docker Compose files started
- [x] Documentation and environment templates

## Phase 2: Database and authentication
- [x] Prisma schema and migration on PostgreSQL 16
- [x] Demonstration site, equipment and sensors seeded
- [x] Account provisioning commands
- [x] Login, logout, expiry, revocation, rate limiting
- [x] Site membership and read-only enforcement

## Phase 3: Frontend dashboard
- [~] Design system, login, navigation
- [~] Four equipment groups, pump and pressure widgets
- [~] Responsive layouts
- [~] Equipment detail view

## Phase 4: Backend monitoring
- [x] MQTT ingestion, identity checks, deduplication, ordering
- [x] Current state, telemetry history, events, faults
- [x] Live updates (SSE), also in Chrome with cookie sign-in
- [~] Frontend connected to the real API

## Phase 5: Simulator and remaining pages
- [x] All 16 scenarios run through a broker into the API
- [~] Faults, History and Profile pages

## Phase 6: Testing and production preparation
- [x] Backend tests and build
- [x] Backup and restore, using the same commands as the scripts
- [x] Production-mode backend start and refusal of unsafe settings
- [ ] `flutter analyze`, `flutter test`, production web build
- [ ] Browser check of the Flutter interface
- [ ] Mosquitto access rules and TLS on a real broker
- [ ] Nginx and the complete Docker deployment
- [ ] Real controller integration
