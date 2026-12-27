import { Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';

export type FcmChannel = 'critical_security' | 'booking' | 'chat' | 'promo';

export interface NotificationEntry {
  id: string;
  userId: string;
  channel: FcmChannel;
  title: string;
  body: string;
  targetRole: 'RENTER' | 'OWNER' | 'ADMIN';
  createdAt: string;
}

@Injectable()
export class NotificationsService {
  private readonly entries: NotificationEntry[] = [];

  dispatch(input: {
    userId: string;
    channel: FcmChannel;
    title: string;
    body: string;
    targetRole: 'RENTER' | 'OWNER' | 'ADMIN';
  }): NotificationEntry {
    const entry: NotificationEntry = {
      id: randomUUID(),
      ...input,
      createdAt: new Date().toISOString(),
    };
    this.entries.push(entry);
    return entry;
  }

  listForUser(userId: string): NotificationEntry[] {
    return this.entries.filter((e) => e.userId === userId);
  }

  listAll(): readonly NotificationEntry[] {
    return [...this.entries];
  }
}
