#!/bin/sh
# Usage (project root): infrastructure/scripts/backup.sh .env.production [folder]
# Writes a compressed dump and deletes dumps older than BACKUP_KEEP_DAYS (30).
set -eu

env_file=${1:?give the env file}
folder=${2:-backups}
mkdir -p "$folder"
target="$folder/saark-fire-$(date -u +%Y%m%dT%H%M%SZ).dump"

docker compose --env-file "$env_file" -f infrastructure/docker-compose.prod.yml \
  exec -T postgres sh -c 'pg_dump -Fc -U "$POSTGRES_USER" "$POSTGRES_DB"' > "$target.partial"
# Only a dump that finished gets the final name.
mv "$target.partial" "$target"
find "$folder" -name 'saark-fire-*.dump' -mtime +"${BACKUP_KEEP_DAYS:-30}" -delete
echo "Backup written to $target"
