import { Injectable } from '@nestjs/common';
import { utcOffsetMinutes } from '../common/timezone';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async sites(userId: string) {
    const memberships = await this.prisma.siteMembership.findMany({
      where: { userId, active: true },
      include: { site: true },
      orderBy: { site: { name: 'asc' } },
    });
    return memberships.map(({ role, site }) => ({
      id: site.id,
      name: site.name,
      location: site.location,
      timezone: site.timezone,
      utcOffsetMinutes: utcOffsetMinutes(site.timezone),
      role,
    }));
  }
}
