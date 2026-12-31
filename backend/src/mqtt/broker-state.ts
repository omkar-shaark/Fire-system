import { Injectable } from '@nestjs/common';

/** Whether this backend currently has a working broker connection. */
@Injectable()
export class BrokerState {
  connectedSince: Date | null = null;
}
