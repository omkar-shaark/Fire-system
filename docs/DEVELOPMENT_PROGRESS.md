# Development progress

## 31 December 2026: simple phone interface

One overall status, plain rows for each system, a details sheet, and four buttons at the bottom. This replaces the two earlier designs.

- **Verified:** Dart syntax and imports; the layout as an HTML preview.
- **Not verified:** `flutter analyze`, `flutter test` and a build of this version. Run `scripts/check-frontend.cmd`.

The first version was compiled on the project PC with Flutter 3.50.1, so the "never compiled" note below applies only to the day it was written.

## 31 December 2026: version 1.0.0, first implementation

### Verified

| Check | Result |
| --- | --- |
| Backend type check and build | Pass |
| Backend tests, on PostgreSQL 16 and a real MQTT connection | 81 of 81 pass |
| Simulator tests | 4 of 4 pass |
| All 16 scenarios, end to end into the API | Events and faults as expected |
| Chrome: sign-in, refresh, live stream, logout against the API | Pass |
| Backup and restore into an empty and an existing database | Row counts match |
| Production start; refusal of simulation and demonstration data | Pass |
| Both Docker Compose files parse | Pass |

### Not verified

- **The Flutter app has never been compiled, analyzed, tested or viewed.** Flutter could not be installed in the build workspace. The code passed a syntax check only. Expect some fixes on the first run of `scripts/check-frontend.cmd`.
- Docker images have not been built and containers have not been started.
- Tests used the Aedes broker in place of Mosquitto, so Mosquitto's configuration, access rules, TLS and queueing are untested.
- Nginx configuration has not been loaded.
- `prisma migrate deploy` was run through Prisma's JavaScript engine, because the standard engine could not be downloaded.

### Blockers

1. The controller protocol and signal list ([DEVICE_DATA_CONTRACT.md](DEVICE_DATA_CONTRACT.md), Part 2)
2. SAARK support email and phone, for `SUPPORT_EMAIL` and `SUPPORT_PHONE`
3. Firebase configuration, only if Firebase sign-in is wanted

### Dependency notes

- NestJS 11, TypeScript 5.9 and Prisma 6.19 were chosen over newer major versions because they are proven together.
- `npm audit` reports high-severity issues in `deepmerge-ts` and `effect`. They belong to the Prisma command-line tool. It is not in the runtime image and never handles user input. Moving to a newer Prisma major version removes them.
