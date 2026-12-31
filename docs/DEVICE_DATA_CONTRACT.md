# Device data contract

> **Provisional.** This is the simulator's format. The real controller protocol has not been provided, and nothing here describes confirmed hardware behavior.

## Part 1: simulator contract (`saark-normalized-v1`)

### Topics

```text
saark/v1/{tenantId}/{siteId}/fire/{controllerId}/telemetry
saark/v1/{tenantId}/{siteId}/fire/{controllerId}/events
saark/v1/{tenantId}/{siteId}/fire/{controllerId}/heartbeat
saark/v1/{tenantId}/{siteId}/fire/{controllerId}/status
```

`tenantId` and `siteId` are the UUIDs printed by `npm run admin -- site:list`. `controllerId` is the hardware identifier and also the MQTT username. Publish with QoS 1 and without the retain flag; retained messages are ignored. There are no command topics.

### Common fields

| Field | Rule |
| --- | --- |
| `schemaVersion` | `1` |
| `messageId` | Unique per controller, forever, including across restarts. Repeats are ignored. |
| `controllerId` | Must equal the identifier in the topic |
| `timestamp` | When measured, with `Z` or an offset. The controller needs a correct clock (NTP). |
| `simulated` | `true` for the simulator. Omit on real devices. |

A controller's `simulated` flag must match its registration, and simulated data is rejected unless `SIMULATION_ENABLED=true`.

### Telemetry and events

Both topics take the same body. Use `events` to report a change at once.

```json
{
  "schemaVersion": 1,
  "messageId": "SIM-000001",
  "controllerId": "FIRE-001",
  "simulated": true,
  "timestamp": "2026-12-31T10:00:00Z",
  "measurements": [
    { "sensorId": "HYD-P-UP", "value": 8.2, "unit": "bar", "quality": "VALID" }
  ],
  "equipment": [
    { "equipmentId": "HYD-MP-01", "mode": "AUTO", "running": false, "trip": false }
  ],
  "faults": [
    { "equipmentId": "DSL-01", "type": "DIESEL_FAULT", "active": false }
  ]
}
```

`faults` is an addition to the original proposal, which had no way to report power and diesel faults. Its `type` is `POWER_FAULT` or `DIESEL_FAULT`.

| Received | Stored as |
| --- | --- |
| Item not listed | Unchanged, and goes stale after the timeout |
| Item listed, property missing or null | `UNKNOWN` |
| `trip` or `active` of `"UNSUPPORTED"` | `UNSUPPORTED` |
| `quality` missing on a measurement | `UNKNOWN`, value discarded |
| `VALID` without a finite number | `INVALID`, raises a fault |
| Unit differs from the configured unit | `INVALID`, raises a fault |
| Value outside the sensor's configured span | `INVALID`, raises a fault |
| Unknown sensor or equipment | Ignored and logged; the rest is used |

Because a missing property means `UNKNOWN`, always send `mode`, `running` and `trip` together.

### Heartbeat and status

A heartbeat has only the common fields. It proves the connection, not the state of any equipment.

```json
{ "schemaVersion": 1, "controllerId": "FIRE-001", "simulated": true, "state": "OFFLINE" }
```

Set the `OFFLINE` status as the MQTT last will, so a lost connection shows at once instead of after the timeout.

## Part 2: actual hardware contract (pending)

These need written answers from the hardware team before any client deployment:

1. Protocol and transport: MQTT directly, or Modbus or another protocol through a gateway?
2. Payload format, or the register map with data types, byte order and scaling.
3. Topics, credentials and TLS support on the device.
4. Reporting interval, whether changes are sent immediately, and buffering while offline.
5. Clock source and time zone.
6. How message ids are produced, and whether they survive a restart.
7. For each pump: is there AUTO/MANUAL/OFF selector feedback, true running feedback (contactor or flow, not the start command), and a trip contact? Which contact state means "tripped"?
8. What the diesel equipment is: a diesel-driven fire pump or a generator? Which signals does it provide?
9. Where power and diesel fault signals come from, and which equipment each covers.
10. Pressure transducer range and output, and the battery's nominal voltage.
11. Approved pressure limits, and who approved them.
