import { Type } from 'class-transformer';
import { IsInt, IsISO8601, IsOptional, IsUUID, Max, Min } from 'class-validator';
import { BadRequestException } from '@nestjs/common';

export class PageQuery {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100000)
  page: number = 1;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(200)
  pageSize: number = 25;
}

export class HistoryQuery extends PageQuery {
  @IsOptional()
  @IsISO8601({ strict: true })
  from?: string;

  @IsOptional()
  @IsISO8601({ strict: true })
  to?: string;

  @IsOptional()
  @IsUUID()
  equipmentId?: string;

  @IsOptional()
  @IsUUID()
  groupId?: string;
}

export interface Page<T> {
  data: T[];
  page: number;
  pageSize: number;
  total: number;
}

export function toPage<T>(data: T[], total: number, query: PageQuery): Page<T> {
  return { data, page: query.page, pageSize: query.pageSize, total };
}

/** Parses an optional [from, to) range, rejecting an inverted one. */
export function dateRange(query: { from?: string; to?: string }) {
  const from = query.from ? new Date(query.from) : undefined;
  const to = query.to ? new Date(query.to) : undefined;
  if (from && to && from >= to) {
    throw new BadRequestException('"from" must be earlier than "to"');
  }
  return from || to ? { ...(from && { gte: from }), ...(to && { lt: to }) } : undefined;
}
