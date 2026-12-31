#!/bin/sh
# Usage (project root): infrastructure/scripts/restore.sh .env.production <file.dump>
# REPLACES the current database. The API is stopped while it runs.
set -eu

env_file=${1:?give the env file}
dump=${2:?give the dump file}
compose() {
  docker compose --env-file "$env_file" -f infrastructure/docker-compose.prod.yml "$@"
}

printf 'This replaces the current database with %s. Type "restore" to continue: ' "$dump"
read -r answer
[ "$answer" = restore ] || { echo "Cancelled"; exit 1; }

compose stop backend
compose exec -T postgres sh -c \
  'pg_restore --clean --if-exists --no-owner --single-transaction -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < "$dump"
compose start backend
echo "Restore finished"
