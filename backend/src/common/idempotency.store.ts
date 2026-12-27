import { Injectable } from '@nestjs/common';

export interface StoredIdempotentResponse {
  key: string;
  requestHash: string;
  responseBody: unknown;
  createdAt: number;
}

@Injectable()
export class IdempotencyStore {
  private readonly records = new Map<string, StoredIdempotentResponse>();

  get(key: string): StoredIdempotentResponse | undefined {
    return this.records.get(key);
  }

  set(record: StoredIdempotentResponse): void {
    this.records.set(record.key, record);
  }

  clear(): void {
    this.records.clear();
  }
}
