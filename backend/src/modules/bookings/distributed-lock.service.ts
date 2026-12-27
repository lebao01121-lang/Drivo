import { ConflictException, Injectable } from '@nestjs/common';

@Injectable()
export class DistributedLockService {
  private readonly activeLocks = new Map<string, number>();
  private readonly lockQueues = new Map<string, Promise<void>>();

  async withVehicleLock<T>(
    vehicleId: string,
    ttlMs: number,
    fn: () => Promise<T> | T,
  ): Promise<T> {
    const key = `lock:vehicle:${vehicleId}`;
    const prev = this.lockQueues.get(key) ?? Promise.resolve();

    let releaseQueue!: () => void;
    const current = new Promise<void>((resolve) => {
      releaseQueue = resolve;
    });
    const chained = prev.then(() => current);
    this.lockQueues.set(key, chained);

    await prev;

    const now = Date.now();
    const existingExpiry = this.activeLocks.get(key);
    if (existingExpiry && existingExpiry > now) {
      releaseQueue();
      throw new ConflictException({
        code: 'VEHICLE_LOCK_BUSY',
        message: `Vehicle ${vehicleId} is currently locked by another booking transaction.`,
      });
    }

    this.activeLocks.set(key, now + ttlMs);
    try {
      return await fn();
    } finally {
      this.activeLocks.delete(key);
      releaseQueue();
      if (this.lockQueues.get(key) === chained) {
        this.lockQueues.delete(key);
      }
    }
  }
}
