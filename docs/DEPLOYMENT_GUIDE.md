# Deployment guide

For local startup, see the [README](../README.md).

> Before client use, qualified fire-system personnel must review the hardware integration. The configuration has not yet been run on a server; see [DEVELOPMENT_PROGRESS.md](DEVELOPMENT_PROGRESS.md).

## Production

You need a Linux server with Docker, the DNS record for `fire.saarkerp.cloud`, and a TLS certificate. Open ports 80, 443 and 8883. PostgreSQL and plain MQTT are not published.

If the server already runs another site on ports 80 and 443, do not start the `web` service there as it is. Change its published ports and proxy to it from the existing web server, forwarding the visitor's address in `X-Forwarded-For`, and set `TRUST_PROXY_HOPS` accordingly.

**1. Get the code and create the settings file.**

```
cp .env.production.example .env.production
chmod 600 .env.production
```

Fill in every blank. The password inside `DATABASE_URL` must equal `POSTGRES_PASSWORD`. The backend refuses to start if a secret is missing or weak, or if simulation or a demonstration password is set.

**2. Provide the certificate.** `TLS_CERT_DIR` must hold `fullchain.pem` and `privkey.pem` as real files. Let's Encrypt keeps links in its `live` folder, so copy them out, following links:

```
cp -L /etc/letsencrypt/live/fire.saarkerp.cloud/{fullchain,privkey}.pem /opt/saark-fire/certs/
```

Repeat this after each renewal and restart `web` and `mosquitto`.

**3. Start.** Migrations run before the backend starts.

```
alias fire='docker compose --env-file .env.production -f infrastructure/docker-compose.prod.yml'
fire up -d --build
fire ps
curl https://fire.saarkerp.cloud/health
```

**4. Describe the site.** Copy `backend/prisma/config/demo-site.json`, then change the tenant, site, controllers, equipment and sensors. Remove the `id` lines under `tenant` and `site` so that new ids are generated, and remove `isSimulated`.

```
fire exec -T backend node dist/cli/admin.js site:import /dev/stdin < mumbai-site.json
```

You can import again after edits: rows are matched by identifier and nothing is deleted. Optional sensor settings are `scaleFactor`, `scaleOffset`, `spanMin` and `spanMax`. Set `lowLimit`, `highLimit` and `limitsApprovedBy` only from approved specifications; limits are ignored without an approver.

**5. Create the client's login.** The password is shown once.

```
fire exec backend node dist/cli/admin.js site:list
fire exec backend node dist/cli/admin.js user:create --user-id <id> --site <site id> --name "<client>"
```

**6. Create each controller's MQTT login.** The username is its hardware identifier.

```
fire exec mosquitto mosquitto_passwd /mosquitto/data/auth/passwd FIRE-001
fire restart mosquitto
```

Devices connect to `fire.saarkerp.cloud:8883` over TLS.

## Updating

```
git pull
infrastructure/scripts/backup.sh .env.production
fire up -d --build
```

To go back, check out the previous version and start again. If the update included a migration, restore the backup too.

## Staging

Use a separate server, database and settings file with `NODE_ENV=staging`, its own `SERVER_NAME` and its own secrets. Staging follows the production security rules but allows `SIMULATION_ENABLED=true`. The supplied simulator connects only to a local broker, so staging tests need a test device.

## Backup and recovery

```
infrastructure/scripts/backup.sh .env.production /var/backups/saark-fire
infrastructure/scripts/restore.sh .env.production /var/backups/saark-fire/<file>.dump
```

Run the backup daily from cron and copy the files to another machine. Backups older than 30 days are removed (`BACKUP_KEEP_DAYS`). Restoring replaces the whole database and asks for confirmation. Practice a restore before go-live.

Also keep `.env.production` somewhere safe. MQTT device logins live in the `mosquitto-data` volume; if it is lost, create them again.

## Monitoring

- `/health` returns `503` without a database and `degraded` without a broker. Point an uptime monitor at it and alert on both.
- `fire logs backend` shows structured logs. Search for `Message rejected` when a new controller does not appear.
