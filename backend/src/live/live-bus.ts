import { Injectable } from '@nestjs/common';
import { Subject } from 'rxjs';

/** In-process signal that something about a site changed. */
@Injectable()
export class LiveBus {
  private readonly subject = new Subject<string>();
  readonly changes = this.subject.asObservable();

  siteChanged(siteId: string) {
    this.subject.next(siteId);
  }
}
