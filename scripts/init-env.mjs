// Creates .env from .env.example with random development secrets.
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const path = (name) => fileURLToPath(new URL(`../${name}`, import.meta.url));
if (existsSync(path('.env'))) {
  console.error('.env already exists, so nothing was changed.');
  process.exit(1);
}
const secret = (bytes) => randomBytes(bytes).toString('hex');
const database = secret(16);
const demo = secret(6);
const values = {
  POSTGRES_PASSWORD: database,
  DATABASE_URL: `postgresql://saark_fire:${database}@localhost:5433/saark_fire`,
  TEST_DATABASE_URL: `postgresql://saark_fire:${database}@localhost:5433/saark_fire_test`,
  JWT_SECRET: secret(32),
  MQTT_PASSWORD: secret(16),
  SIMULATOR_MQTT_PASSWORD: secret(16),
  DEMO_USER_PASSWORD: demo,
};
const text = readFileSync(path('.env.example'), 'utf8')
  .replace(/^# Development settings[\s\S]*?\n\n/, '')
  .replace(/^(\w+)=$/gm, (line, key) => (values[key] ? `${key}=${values[key]}` : line));
writeFileSync(path('.env'), text, { mode: 0o600 });
console.log(`Created .env\n\nDemonstration login\n  User ID   mumbai_fire\n  Password  ${demo}`);
