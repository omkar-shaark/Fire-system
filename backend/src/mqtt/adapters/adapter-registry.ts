import { Injectable } from '@nestjs/common';
import { NormalizedJsonV1Adapter } from './normalized-json-v1.adapter';
import { HardwareAdapter, MessageRejected } from './normalized-message';

@Injectable()
export class AdapterRegistry {
  private readonly adapters = new Map<string, HardwareAdapter>(
    [new NormalizedJsonV1Adapter()].map((adapter) => [adapter.id, adapter]),
  );

  get(id: string): HardwareAdapter {
    const adapter = this.adapters.get(id);
    if (!adapter) throw new MessageRejected('UNKNOWN_ADAPTER', id);
    return adapter;
  }
}
