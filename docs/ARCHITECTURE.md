# Architecture

```text
Controller or simulator
   | MQTT (TLS in production), one login per controller
Mosquitto            ACL: a device can publish only under its own identifier
   | subscribe only
NestJS backend       adapter -> validation -> one database transaction -> live signal
   |                                   |
PostgreSQL                        REST and Server-Sent Events
                                       |
                                 Nginx (same origin)
                                       |
                                 Flutter Web
```

It is one backend process. There is no Redis, queue service or orchestration.

## Safety boundary

- The backend only subscribes to MQTT. No code publishes, the ACL gives it no write permission, and no command topic exists.
- The API has two write routes, sign-in and sign-out. A global guard refuses any other write, and a test lists every route to keep it that way.
- The local fire control panel stays fully independent.

## How state is decided

**Unknown is never shown as healthy.** Missing or unreadable values become `UNKNOWN`. They never become false, zero or stopped.

**Freshness is worked out when data is read.** The database keeps the last report unchanged. Each response marks it `STALE` and sets the current state to `UNKNOWN` once the controller is offline or the report is older than the timeout. The last known state is returned separately.

**Mode, running, trip and quality are independent.** Running never clears a trip, and stopped is not a fault.

**A fault closes only on a newer, explicit healthy report.** Silence, `UNKNOWN` or a disconnection never closes one. A unique `activeKey` allows only one open fault per controller, type and subject.

**All fault counts come from one query** (`DashboardService.activeFaults`). Communication loss belongs to the site, not to a group, so the total is the group counts plus the site count.

**Connections are reported separately:** browser to server, server to broker, and controller. While the broker is unreachable, controllers show `UNKNOWN` and no communication-loss fault is raised.

## Ingestion

1. The topic names the tenant, site and controller. All three must match a registered, active controller. The payload's `controllerId` must agree.
2. The controller's `adapter` decodes the payload into a hardware-independent message.
3. Messages are rejected when they are malformed, more than 2 minutes in the future or older than 7 days.
4. One transaction locks the controller, records the message id, stores readings and updates state, faults and events.
5. MQTT is acknowledged only after the commit. If the database is down, the message is held and retried. If the backend restarts, the broker delivers what it queued.

Delayed messages are stored in history but cannot overwrite newer state. A trip that appears only in a delayed message is logged as an event marked "late".

### Adding the real controller

Implement `HardwareAdapter` in `backend/src/mqtt/adapters/`, list it in `adapter-registry.ts`, and set `adapter` for the controller in its site file. Nothing downstream changes.

## Identity provider

Firebase configuration was not available, so sign-in is managed by the backend:

- Passwords are hashed with Argon2id.
- A signed token (HS256, 12 hours by default) refers to a `Session` row. Every request checks that row, so logout, revocation and password resets take effect immediately.
- Browsers hold the token in an HttpOnly, SameSite=Strict cookie. In production it is also Secure with the `__Host-` prefix. Page scripts cannot read it.
- Five failed attempts for one user ID from one address block that pair for 15 minutes. Wider limits apply per address and per user ID.

`AuthProvider` is the replaceable part. A Firebase provider would verify credentials there and match `authProvider` and `authProviderUid`. Sessions, memberships and guards would not change. `AUTH_PROVIDER` accepts only `local` for now, and the backend refuses to start with anything else.

## Live updates

The backend uses Server-Sent Events, because data flows one way. EventSource cannot send an Authorization header, so the same-origin cookie authenticates it and no token appears in a URL.

Each event is a complete dashboard, sent on every change and at least every 5 seconds. Access is checked again each time. The client reconnects with increasing delays and refreshes over REST first. After 15 seconds without data it stops presenting anything as current.

## Database

- UUID keys throughout. Times are stored in UTC and displayed in the site's time zone.
- Composite foreign keys on `(id, siteId)` stop PostgreSQL from linking records of different sites.
- Beyond the requested models: `Session`, `SensorStatus` and `FaultSignalStatus` (latest values), and `ProcessedMessage` (deduplication).
- Telemetry older than `TELEMETRY_RETENTION_DAYS` is deleted. Events and faults are kept.
- Charts read averages per interval, at most about 400 points per line.

## Frontend

Riverpod holds the session, site and live dashboard. GoRouter handles navigation only; the backend authorizes everything. Groups, equipment and sensors are drawn from the API, so nothing about Mumbai is in the code. Fonts are bundled, so the page loads nothing from other sites.

The interface has three layouts, chosen by window width in `core/theme/layout.dart`: compact (under 700), medium (under 1100) and wide. Colors come only from `core/theme/palette.dart`, which has a dark and a light set; widgets read them through `context.palette`. The hydrant and sprinkler colors are checked for color-blind separation because the charts use them. The theme and the sidebar state are remembered in the browser's local storage. Equipment drawings are painted in `features/equipment/illustrations`, so an impeller can turn while, and only while, valid running feedback arrives.

## Known limits

- Login limits and live signals are held in memory, so run one backend instance.
- The site's UTC offset is the current one. Correct for India; zones with daylight saving would show older times an hour off.
