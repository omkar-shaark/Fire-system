import { config as loadDotenv } from 'dotenv';
import { readFileSync } from 'node:fs';
import { parseArgs } from 'node:util';
import { SiteRole } from '@prisma/client';
import { createPrismaClient } from '../prisma/prisma.service';
import { importSite, SiteConfig } from './site-config';
import { createUser, generatePassword, updateAccount } from './users';

const HELP = `SAARK Fire administration. Run on the server; nothing here is reachable over HTTP.

  site:import <file.json>        Create or update a site from a configuration file
  site:list                      List sites with the ids used in MQTT topics

  user:create --user-id <id> --site <site id> [--name <text>] [--role CLIENT_VIEWER|SAARK_ADMIN]
  user:grant --user-id <id> --site <site id> [--role ...]
  user:reset-password --user-id <id>
  user:revoke --user-id <id>     Disable the account and end its sessions
  user:activate --user-id <id>
  user:list

A strong password is generated and printed once. To choose it yourself, pipe it in:
  echo 'the password' | npm run admin -- user:create ... --password-stdin`;

async function main() {
  loadDotenv({ path: ['.env', '../.env'], quiet: true });
  const { values, positionals } = parseArgs({
    allowPositionals: true,
    options: {
      'user-id': { type: 'string' },
      site: { type: 'string' },
      name: { type: 'string' },
      role: { type: 'string', default: SiteRole.CLIENT_VIEWER },
      'password-stdin': { type: 'boolean', default: false },
      help: { type: 'boolean', default: false },
    },
  });
  const [command, file] = positionals;
  if (!command || values.help) {
    console.log(HELP);
    return;
  }
  const need = (key: 'user-id' | 'site') => {
    const value = values[key];
    if (!value) throw new Error(`--${key} is required`);
    return value;
  };
  const role = values.role as SiteRole;
  if (!Object.values(SiteRole).includes(role)) throw new Error(`Unknown role "${role}"`);
  const password = () =>
    values['password-stdin'] ? readFileSync(0, 'utf8').replace(/\r?\n$/, '') : generatePassword();
  const show = (secret: string) => {
    if (values['password-stdin']) return;
    console.log(`Password (shown once, not stored in readable form): ${secret}`);
  };

  if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is not set');
  const prisma = createPrismaClient(process.env.DATABASE_URL);
  try {
    switch (command) {
      case 'site:import': {
        if (!file) throw new Error('Give the path of the site configuration file');
        const parsed = JSON.parse(readFileSync(file, 'utf8')) as SiteConfig;
        if (
          process.env.NODE_ENV === 'production' &&
          parsed.controllers.some((controller) => controller.isSimulated)
        ) {
          throw new Error('Simulated controllers cannot be registered in production');
        }
        const site = await importSite(prisma, parsed);
        console.log(`Imported "${site.name}"\n  tenant ${site.tenantId}\n  site   ${site.id}`);
        break;
      }
      case 'site:list': {
        const sites = await prisma.site.findMany({ include: { tenant: true, controllers: true } });
        for (const site of sites) {
          console.log(
            `${site.tenant.name} / ${site.name}\n  tenant ${site.tenantId}\n  site   ${site.id}`,
          );
          for (const controller of site.controllers) {
            console.log(
              `  controller ${controller.hardwareIdentifier} (${controller.connectionState})`,
            );
          }
        }
        break;
      }
      case 'user:create': {
        const secret = password();
        const userId = need('user-id');
        await createUser(prisma, {
          userId,
          displayName: values.name ?? userId,
          password: secret,
          siteId: need('site'),
          role,
        });
        console.log(`Created ${userId} with role ${role}`);
        show(secret);
        break;
      }
      case 'user:grant': {
        const user = await prisma.user.findUniqueOrThrow({ where: { userId: need('user-id') } });
        const key = { userId: user.id, siteId: need('site') };
        await prisma.siteMembership.upsert({
          where: { userId_siteId: key },
          create: { ...key, role },
          update: { role, active: true },
        });
        console.log(`Granted ${role} on site ${key.siteId} to ${user.userId}`);
        break;
      }
      case 'user:reset-password': {
        const secret = password();
        await updateAccount(prisma, need('user-id'), { password: secret }, 'PASSWORD_RESET');
        console.log('Password changed and existing sessions ended');
        show(secret);
        break;
      }
      case 'user:revoke':
        await updateAccount(prisma, need('user-id'), { active: false }, 'ACCOUNT_REVOKED');
        console.log('Account disabled and existing sessions ended');
        break;
      case 'user:activate':
        await updateAccount(prisma, need('user-id'), { active: true }, 'ACCOUNT_ACTIVATED');
        console.log('Account enabled');
        break;
      case 'user:list': {
        const users = await prisma.user.findMany({
          include: { memberships: { include: { site: true } } },
          orderBy: { userId: 'asc' },
        });
        for (const user of users) {
          const sites = user.memberships
            .filter((membership) => membership.active)
            .map((membership) => `${membership.site.name} (${membership.role})`);
          console.log(
            `${user.userId}  ${user.active ? 'active' : 'DISABLED'}  ${sites.join(', ')}`,
          );
        }
        break;
      }
      default:
        throw new Error(`Unknown command "${command}". Run with --help for the list.`);
    }
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exit(1);
});
