import { config } from 'dotenv';

config({ path: ['.env', '../.env'], quiet: true });

export function testDatabaseUrl() {
  const url = process.env.TEST_DATABASE_URL;
  if (!url) throw new Error('Set TEST_DATABASE_URL (scripts/init-env.mjs does this)');
  // The suite wipes this database, so refuse anything not clearly meant for it.
  if (!new URL(url).pathname.endsWith('_test')) {
    throw new Error('TEST_DATABASE_URL must name a database ending in "_test"');
  }
  return url;
}
