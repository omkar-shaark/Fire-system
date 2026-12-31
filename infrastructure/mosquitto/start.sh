#!/bin/sh
# Prepares logins, ACL and certificates in the data volume, then starts the
# broker. Controller logins added later with mosquitto_passwd are kept.
set -eu

auth=/mosquitto/data/auth
mkdir -p "$auth"
touch "$auth/passwd"
chmod 0600 "$auth/passwd"

mosquitto_passwd -b "$auth/passwd" "$MQTT_USERNAME" "$MQTT_PASSWORD"
if [ -n "${SIMULATOR_MQTT_PASSWORD:-}" ]; then
  mosquitto_passwd -b "$auth/passwd" "$SIMULATOR_CONTROLLER_ID" "$SIMULATOR_MQTT_PASSWORD"
fi

# Copied because Mosquitto wants these owned by its own user and private.
cp /mosquitto/setup/acl "$auth/acl"
if [ -f /mosquitto/certs/privkey.pem ]; then
  cp /mosquitto/certs/fullchain.pem /mosquitto/certs/privkey.pem "$auth/"
fi
chown -R mosquitto:mosquitto /mosquitto/data
chmod 0700 "$auth"
chmod 0600 "$auth"/*

exec mosquitto -c /mosquitto/setup/mosquitto.conf
