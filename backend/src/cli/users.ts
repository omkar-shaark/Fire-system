import { randomInt } from 'node:crypto';
import { PrismaClient, SiteRole } from '@prisma/client';
import { hashPassword } from '../auth/local-auth.provider';

export const MIN_PASSWORD_LENGTH = 10;

export function assertAcceptablePassword(password: string) {
  if (password.length < MIN_PASSWORD_LENGTH) {
    throw new Error(`The password must be at least ${MIN_PASSWORD_LENGTH} characters`);
  }
}

/** Avoids look-alike characters, since these get read out or typed by hand. */
export function generatePassword() {
  const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
  const part = () => Array.from({ length: 5 }, () => alphabet[randomInt(alphabet.length)]).join('');
  return [part(), part(), part()].join('-');
}

export async function createUser(
  prisma: PrismaClient,
  input: { userId: string; displayName: string; password: string; siteId: string; role: SiteRole },
) {
  assertAcceptablePassword(input.password);
  if (!/^[\w.@-]{3,60}$/.test(input.userId)) {
    throw new Error('The user ID must be 3 to 60 letters, digits or . _ @ -');
  }
  const passwordHash = await hashPassword(input.password);
  return prisma.user.create({
    data: {
      userId: input.userId,
      displayName: input.displayName,
      passwordHash,
      memberships: { create: { siteId: input.siteId, role: input.role } },
      auditLogs: { create: { action: 'ACCOUNT_CREATED', metadata: { role: input.role } } },
    },
  });
}

/** Ends every session as well, so a change applies to signed-in browsers too. */
export async function updateAccount(
  prisma: PrismaClient,
  userId: string,
  change: { active?: boolean; password?: string },
  action: string,
) {
  if (change.password !== undefined) assertAcceptablePassword(change.password);
  const user = await prisma.user.findUnique({ where: { userId } });
  if (!user) throw new Error(`No account with user ID "${userId}"`);
  const passwordHash = change.password && (await hashPassword(change.password));
  await prisma.$transaction([
    prisma.user.update({
      where: { id: user.id },
      data: { active: change.active, ...(passwordHash && { passwordHash }) },
    }),
    prisma.session.updateMany({
      where: { userId: user.id, revokedAt: null },
      data: { revokedAt: new Date() },
    }),
    prisma.auditLog.create({ data: { userId: user.id, action } }),
  ]);
}
