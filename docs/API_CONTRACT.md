# API contract

Base path `/api/v1`. JSON throughout. Times are ISO 8601 in UTC.

## Authentication

Every route needs a session except login, logout, `app-info` and `/health`. Browsers use the session cookie. Other clients can send `Authorization: Bearer <token>`.

A site the user does not belong to answers `404`, the same as one that does not exist.

## Errors

```json
{ "statusCode": 401, "error": "UNAUTHORIZED", "message": "The user ID or password is incorrect." }
```

`message` is a list of strings for validation errors (`400`). Others: `401` no session, `403` refused, `404` not found or not yours, `429` too many failed sign-ins.

## Routes

| Method and path | Returns |
| --- | --- |
| `POST /auth/login` | `{ expiresAt }` and sets the cookie |
| `POST /auth/logout` | `204`, ends the session |
| `GET /app-info` | Version and support contact |
| `GET /me` | User, sites, roles, session expiry |
| `GET /sites` | `{ data: [site] }` |
| `GET /sites/:siteId/dashboard` | Complete dashboard |
| `GET /sites/:siteId/equipment` | `{ data: [equipment] }` |
| `GET /equipment/:equipmentId` | One item with sensors and its last 10 events |
| `GET /sites/:siteId/telemetry` | Pressure and voltage history |
| `GET /sites/:siteId/events` | Paged events |
| `GET /sites/:siteId/faults` | Paged faults and active counts |
| `GET /sites/:siteId/live` | Server-Sent Events |
| `GET /health` (no prefix) | `ok`, `degraded` (no broker) or `down` (no database, `503`) |

No route changes equipment, faults, telemetry or configuration.

### Login

```json
{ "userId": "mumbai_fire", "password": "...", "tokenDelivery": "cookie" }
```

With `"tokenDelivery": "bearer"` the response also has `accessToken` and no cookie is set. This is for server-side clients such as the BMS.

### Dashboard

```json
{
  "serverTime": "2026-12-31T10:00:05.000Z",
  "site": { "id": "...", "name": "Mumbai Fire Installation", "location": "...", "timezone": "Asia/Kolkata" },
  "simulation": true,
  "ingestion": { "brokerConnected": true },
  "controllers": [{ "id": "...", "hardwareIdentifier": "FIRE-001", "name": "...", "connectivity": "ONLINE", "lastSeenAt": "...", "staleTimeoutSeconds": 60 }],
  "summary": { "equipment": 6, "running": 0, "activeFaults": 0, "offline": 0, "siteFaults": 0 },
  "siteFaults": [],
  "groups": [{
    "id": "...", "type": "HYDRANT", "name": "Hydrant System", "activeFaults": 0,
    "sensors": [{ "id": "...", "sensorIdentifier": "HYD-P-UP", "displayName": "...", "metricType": "PRESSURE", "unit": "bar", "equipmentId": null, "value": 8.2, "quality": "VALID", "lastValidValue": 8.2, "lastValidAt": "...", "sourceTimestamp": "..." }],
    "equipment": [{
      "id": "...", "equipmentIdentifier": "HYD-MP-01", "equipmentType": "MAIN_PUMP", "displayName": "Hydrant Pump", "groupId": "...",
      "connectivity": "ONLINE", "quality": "VALID",
      "current": { "mode": "AUTO", "running": "STOPPED", "trip": "INACTIVE" },
      "lastKnown": { "mode": "AUTO", "running": "STOPPED", "trip": "INACTIVE" },
      "sourceTimestamp": "...",
      "faultSignals": [{ "faultType": "POWER_FAULT", "state": "INACTIVE" }],
      "activeFaults": []
    }]
  }]
}
```

- `value` is null unless `quality` is `VALID`.
- `current` is what can be stated now. `lastKnown` may be old. Never show `lastKnown` as current.
- `connectivity` is `ONLINE`, `OFFLINE`, `NEVER_SEEN` or `UNKNOWN`.

### Paging and dates

Events, faults and raw telemetry accept `page` (from 1), `pageSize` (at most 200), `from` (inclusive) and `to` (exclusive). They return `{ data, page, pageSize, total }`.

- **Events** also filter by `equipmentId`, `groupId` and `type`.
- **Faults** also filter by `equipmentId`, `groupId`, `type` and `status` (`ACTIVE` or `CLEARED`). The response adds `activeSummary`, which ignores the filters.

### Telemetry

`sensorIds` is a comma-separated list, defaulting to all sensors. The range defaults to the last 24 hours and may not exceed one year.

- `view=series` (default) returns `stepSeconds` and, per sensor, `points` of `{ t, avg, min, max }`. Intervals with no valid reading are left out, so break the line where points are further apart than `stepSeconds`.
- `view=raw` returns pages of individual readings with their quality.

### Live

- `snapshot`: the dashboard object above, complete each time.
- `session-expired`: access has ended, and the stream closes.
