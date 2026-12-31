import { config as loadDotenv } from 'dotenv';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { SiteRole } from '@prisma/client';
import { createPrismaClient } from '../prisma/prisma.service';
import { importSite, SiteConfig } from './site-config';
import { createUser, updateAccount } from './users';

/**
 * Development only: the demonstration site and, if DEMO_USER_PASSWORD is set,
 * a demonstration login. It never writes telemetry; the simulator does that
 * through the broker, as a real controller would.
 */
async function main() {
  loadDotenv({ path: ['.env', '../.env'], quiet: true });
  const { NODE_ENV = 'development', DATABASE_URL, DEMO_USER_PASSWORD } = process.env;
  if (!['development', 'test'].includes(NODE_ENV)) {
    throw new Error(`Refusing to seed demonstration data when NODE_ENV is "${NODE_ENV}"`);
  }
  if (!DATABASE_URL) throw new Error('DATABASE_URL is not set');

  const file = join(__dirname, '..', '..', 'prisma', 'config', 'demo-site.json');
  const config = JSON.parse(readFileSync(file, 'utf8')) as SiteConfig;
  config.site.name = process.env.DEMO_SITE_NAME || config.site.name;

  const prisma = createPrismaClient(DATABASE_URL);
  try {
    const site = await importSite(prisma, config);
    console.log(`Demonstration site ready: ${site.name} (${site.id})`);

    const userId = process.env.DEMO_USER_ID || 'mumbai_fire';
    if (!DEMO_USER_PASSWORD) {
      console.log('DEMO_USER_PASSWORD is empty, so no demonstration login was created');
      return;
    }
    if (await prisma.user.findUnique({ where: { userId } })) {
      await updateAccount(prisma, userId, { password: DEMO_USER_PASSWORD }, 'PASSWORD_RESET');
      console.log(`Demonstration login ${userId}: password set from DEMO_USER_PASSWORD`);
    } else {
      await createUser(prisma, {
        userId,
        displayName: site.name,
        password: DEMO_USER_PASSWORD,
        siteId: site.id,
        role: SiteRole.CLIENT_VIEWER,
      });
      console.log(`Demonstration login created: ${userId}`);
    }
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exit(1);
});
