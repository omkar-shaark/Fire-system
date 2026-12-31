import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Client } from 'pg';
import { testDatabaseUrl } from './support/env';

/** Rebuilds the test database from the committed migrations before each run. */
export default async function globalSetup() {
  const url = testDatabaseUrl();
  const client = new Client({ connectionString: url });
  await client.connect();
  try {
    await client.query('DROP SCHEMA public CASCADE; CREATE SCHEMA public;');
    const root = join(__dirname, '..', 'prisma', 'migrations');
    const folders = readdirSync(root, { withFileTypes: true })
      .filter((entry) => entry.isDirectory())
      .map((entry) => entry.name)
      .sort();
    for (const folder of folders) {
      await client.query(readFileSync(join(root, folder, 'migration.sql'), 'utf8'));
    }
  } finally {
    await client.end();
  }
}
