# SAARK Fire Management

A read-only web application that monitors fire pumps, zone pressures and faults. It runs on its own and does not depend on the SAARK BMS repository.

It supplements the local fire control panel. It cannot operate equipment and is not a certified fire safety system.

| Folder | Contents |
| --- | --- |
| `backend/` | NestJS API, MQTT ingestion, Prisma schema and migrations |
| `frontend/` | Flutter Web application |
| `simulator/` | Development-only MQTT controller simulator |
| `infrastructure/` | Docker Compose, Mosquitto, Nginx, backup scripts |
| `docs/` | Architecture, contracts, deployment, progress, handover |

## Run it locally

You need Node.js 22 or later, Docker Desktop, and Flutter 3.29 or later. Run everything from this folder unless a step says otherwise.

**1. Create `.env`** with random secrets. This prints the demonstration login.

```
node scripts/init-env.mjs
```

**2. Start PostgreSQL and Mosquitto.**

```
docker compose --env-file .env -f infrastructure/docker-compose.yml up -d
```

**3. Set up and start the backend** (first terminal).

```
cd backend
npm ci
npm run prisma:generate
npm run db:migrate
npm run db:seed
npm start
```

**4. Start the simulator** (second terminal).

```
cd simulator
npm ci
npm run sim -- history
npm run sim -- normal
```

`history` fills the charts with a day of test data and then exits. `normal` keeps reporting until you press Ctrl+C.

**5. Start the frontend** (third terminal).

```
cd frontend
flutter pub get
flutter run -d chrome --web-port 5173 --dart-define=API_BASE_URL=http://localhost:3000
```

Sign in as `mumbai_fire` with the password from step 1 (`DEMO_USER_PASSWORD` in `.env`).

If a port is already in use, change `PORT`, `POSTGRES_PORT` or `MQTT_PORT` in `.env`, along with the URLs that contain it.

## Simulator scenarios

`npm run sim` lists them all. Add `--duration 30` to stop after 30 seconds.

| Command: `npm run sim -- ...` | Condition |
| --- | --- |
| `normal` | Standby |
| `hydrant-running`, `sprinkler-running`, `jockey-running`, `booster-running`, `diesel-running` | Equipment running |
| `pump-trip`, `power-fault`, `diesel-fault` | Faults |
| `invalid-pressure`, `missing-battery` | Bad or missing readings |
| `communication-loss`, `reconnection` | Controller drops off, or returns |
| `duplicate`, `out-of-order` | Delivery problems |
| `running-with-fault` | Running and faulted together |
| `all` | Every scenario in turn |
| `history` | Backdated chart data (`--hours` up to 160) |

The simulator only connects to a local broker, and a production backend rejects its data.

## Tests

```
cd backend    && npm test       # needs PostgreSQL from step 2; uses the _test database only
cd simulator  && npm test
scripts\check-frontend.cmd      # Windows: pub get, analyze, test, production build
```

## Accounts

There is no sign-up. SAARK creates accounts on the server, from `backend/` after `npm run build`:

```
npm run admin -- site:list
npm run admin -- user:create --user-id client_name --site <site id>
npm run admin -- user:reset-password --user-id client_name
npm run admin -- user:revoke --user-id client_name
```

The password is generated and shown once. For production commands, see [docs/DEPLOYMENT_GUIDE.md](docs/DEPLOYMENT_GUIDE.md).
