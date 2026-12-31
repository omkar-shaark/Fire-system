import {
  BadRequestException,
  Controller,
  Get,
  NotFoundException,
  Param,
  Query,
  UseGuards,
} from '@nestjs/common';
import { Transform } from 'class-transformer';
import { ArrayMaxSize, IsArray, IsIn, IsISO8601, IsOptional, IsUUID } from 'class-validator';
import { SiteAccessGuard } from '../auth/guards';
import { PageQuery, toPage } from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';

const DAY_MS = 24 * 3600_000;
const MAX_POINTS = 400;
/** Bucket widths in seconds. */
const STEPS = [60, 300, 900, 1800, 3600, 7200, 14400, 21600, 43200, 86400];

export class TelemetryQuery extends PageQuery {
  /** Comma-separated sensor ids. Defaults to every sensor on the site. */
  @IsOptional()
  @Transform(({ value }) => (typeof value === 'string' ? value.split(',') : value))
  @IsArray()
  @ArrayMaxSize(50)
  @IsUUID(undefined, { each: true })
  sensorIds?: string[];

  @IsOptional()
  @IsISO8601({ strict: true })
  from?: string;

  @IsOptional()
  @IsISO8601({ strict: true })
  to?: string;

  /** "series" returns averaged buckets for charts, "raw" pages of readings. */
  @IsOptional()
  @IsIn(['series', 'raw'])
  view: 'series' | 'raw' = 'series';
}

export function stepFor(rangeMs: number) {
  return STEPS.find((step) => rangeMs / 1000 / step <= MAX_POINTS) ?? STEPS[STEPS.length - 1];
}

@Controller('api/v1/sites/:siteId/telemetry')
@UseGuards(SiteAccessGuard)
export class TelemetryController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  async read(@Param('siteId') siteId: string, @Query() query: TelemetryQuery) {
    const to = query.to ? new Date(query.to) : new Date();
    const from = query.from ? new Date(query.from) : new Date(+to - DAY_MS);
    if (from >= to) throw new BadRequestException('"from" must be earlier than "to"');
    if (+to - +from > 366 * DAY_MS) {
      throw new BadRequestException('The date range cannot exceed one year.');
    }
    const sensors = await this.prisma.sensorPoint.findMany({
      where: { siteId, ...(query.sensorIds && { id: { in: query.sensorIds } }) },
      orderBy: { displayOrder: 'asc' },
    });
    if (query.sensorIds && sensors.length !== new Set(query.sensorIds).size) {
      throw new NotFoundException('Sensor not found on this site.');
    }
    return query.view === 'raw'
      ? this.raw(sensors, from, to, query)
      : this.series(sensors, from, to);
  }

  private async raw(sensors: { id: string }[], from: Date, to: Date, query: TelemetryQuery) {
    const where = {
      sensorPointId: { in: sensors.map((sensor) => sensor.id) },
      sourceTimestamp: { gte: from, lt: to },
    };
    const [rows, total] = await this.prisma.$transaction([
      this.prisma.telemetryReading.findMany({
        where,
        orderBy: [{ sourceTimestamp: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      this.prisma.telemetryReading.count({ where }),
    ]);
    return toPage(
      rows.map((row) => ({
        id: row.id,
        sensorId: row.sensorPointId,
        value: row.numericValue,
        quality: row.quality,
        sourceTimestamp: row.sourceTimestamp,
        receivedAt: row.receivedAt,
      })),
      total,
      query,
    );
  }

  private async series(
    sensors: { id: string; displayName: string; metricType: string; engineeringUnit: string }[],
    from: Date,
    to: Date,
  ) {
    const step = stepFor(+to - +from);
    const ids = sensors.map((sensor) => sensor.id);
    const rows = await this.prisma.$queryRaw<
      { id: string; bucket: number; avg: number; min: number; max: number }[]
    >`
      SELECT "sensorPointId"::text AS id,
             (floor(extract(epoch FROM "sourceTimestamp") / ${step}::int) * ${step}::int)::float8 AS bucket,
             avg("numericValue")::float8 AS avg,
             min("numericValue")::float8 AS min,
             max("numericValue")::float8 AS max
        FROM "TelemetryReading"
       WHERE "sensorPointId" = ANY(${ids}::uuid[])
         AND "sourceTimestamp" >= ${from} AND "sourceTimestamp" < ${to}
         AND quality = 'VALID' AND "numericValue" IS NOT NULL
       GROUP BY 1, 2
       ORDER BY 1, 2`;
    return {
      from,
      to,
      stepSeconds: step,
      // Buckets without a valid reading are left out. Clients must break the
      // line where points are further apart than stepSeconds.
      series: sensors.map((sensor) => ({
        sensorId: sensor.id,
        displayName: sensor.displayName,
        metricType: sensor.metricType,
        unit: sensor.engineeringUnit,
        points: rows
          .filter((row) => row.id === sensor.id)
          .map((row) => ({
            t: new Date(row.bucket * 1000),
            avg: row.avg,
            min: row.min,
            max: row.max,
          })),
      })),
    };
  }
}
