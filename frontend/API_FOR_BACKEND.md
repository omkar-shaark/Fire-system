# What the app needs from the backend

Three routes, JSON, over HTTPS. If yours differ, only `lib/core/api.dart` and `lib/core/models.dart` need to change.

## 1. Sign in

`POST /api/v1/auth/login`

```json
{ "userId": "greenpark", "password": "..." }
```

- `200`: `{ "accessToken": "..." }`. Make it long-lived (30 days or more), because there is no refresh step.
- `401`: wrong user ID or password.
- `429`: too many attempts.

### Customer accounts

Accounts live only on the server. SAARK creates one for each customer and gives them the user ID and password.

- **User ID:** based on the customer's name, such as `greenpark`. Never `demo`, `test` or `admin`.
- **Password:** a different random one for each customer, stored only as a hash.
- **Site name:** the customer's own building name. The app shows it on every screen as `siteName`.
- **Data:** only that customer's own panel.

## 2. Panel status

`GET /api/v1/panel` with `Authorization: Bearer <accessToken>`

The app asks every 3 seconds while it is on screen, and not at all in the background. Answer from memory or a cache if you can, and return only the panel that belongs to this user.

```json
{
  "siteName": "Green Park Towers",
  "online": true,
  "updatedAt": "2027-01-02T10:43:05Z",
  "systems": [
    {
      "name": "Hydrant",
      "readings": [
        { "name": "Upper zone", "value": 8.2, "unit": "bar", "max": 16 },
        { "name": "Lower zone", "value": 8.6, "unit": "bar", "max": 16 }
      ],
      "pumps": [
        { "id": "hyd-jockey", "name": "Jockey pump", "state": "running", "mode": "auto" },
        { "id": "hyd-main", "name": "Hydrant pump", "state": "stopped", "mode": "auto" }
      ]
    }
  ],
  "faults": [
    { "title": "Sprinkler pump tripped", "place": "Sprinkler", "pumpId": "spr-main", "since": "2027-01-02T10:34:00Z" }
  ]
}
```

| Field | Rule |
| --- | --- |
| `siteName` | The customer's building name, exactly as they should see it |
| `online` | Required. `false` once the fire panel has stopped reporting to the server |
| `updatedAt` | When the fire panel last reported, in UTC. Not the time of the request |
| `systems`, `faults` | Required, in display order. Send `[]` when empty |
| `state` | `running`, `stopped`, `tripped` or `unknown` |
| `mode` | `auto`, `manual`, `off` or `unknown` |
| `value` | A number, or `null` when there is no valid reading. Never `0` or `NaN` for a missing one |
| `max` | The top of the sensor's range, for the gauge. Optional: without it only the number is shown. The sample data's 16 bar and 32 V are examples, so use the real sensor ranges |
| `faults` | Active faults only. `place` is the system's `name`, and `pumpId` is the pump's `id` |

Systems in the sample data: Hydrant, Sprinkler, Terrace booster, Diesel generator (with a `Battery` reading in `V`).

`401` means the session has ended, and the app returns to sign-in.

## 3. Sign out

`POST /api/v1/auth/logout` with the same header. Ends the token.

## The desktop version

It runs in a browser. Serve it from the same address as the API if you can. Otherwise, allow its address in CORS, with the `Authorization` and `Content-Type` headers. The phone app needs no CORS.
