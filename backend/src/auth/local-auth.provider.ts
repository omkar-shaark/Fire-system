import { Injectable } from '@nestjs/common';
import * as argon2 from 'argon2';
import { PrismaService } from '../prisma/prisma.service';
import { AuthProvider } from './auth-provider';

/** OWASP-recommended Argon2id parameters (19 MiB, 2 passes). */
const ARGON2_OPTIONS = {
  type: argon2.argon2id,
  memoryCost: 19456,
  timeCost: 2,
  parallelism: 1,
} as const;

export const hashPassword = (password: string) => argon2.hash(password, ARGON2_OPTIONS);

@Injectable()
export class LocalAuthProvider extends AuthProvider {
  readonly name = 'local';
  private readonly decoyHash = hashPassword('decoy-password-for-constant-work');

  constructor(private readonly prisma: PrismaService) {
    super();
  }

  async verify(userId: string, password: string) {
    const user = await this.prisma.user.findUnique({ where: { userId } });
    const usable = user?.authProvider === this.name && user.active && user.passwordHash;
    // Always do one verification, so timing does not reveal which IDs exist.
    const matches = await argon2.verify(usable || (await this.decoyHash), password);
    return usable && matches ? user.id : null;
  }
}
