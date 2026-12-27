import {
  OnGatewayConnection,
  OnGatewayDisconnect,
  WebSocketGateway,
  WebSocketServer,
} from '@nestjs/websockets';
import type { IncomingMessage } from 'node:http';
import type { Server, WebSocket } from 'ws';
import { BookingStatus } from '../../common/domain.enums';

export interface BookingRealtimeEvent {
  event: 'booking.status_changed';
  bookingId: string;
  status: BookingStatus;
  pspTransactionId?: string;
  ledgerJournalId?: string | null;
  emittedAt: string;
}

@WebSocketGateway({ path: '/ws' })
export class BookingEventsGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server?: Server;

  private readonly clients = new Set<WebSocket>();
  private readonly emittedEvents: BookingRealtimeEvent[] = [];

  handleConnection(client: WebSocket, _request: IncomingMessage): void {
    this.clients.add(client);
    if (client.readyState === 1) {
      client.send(
        JSON.stringify({
          event: 'ws.connected',
          channel: 'drivo-booking-events',
          serverTimestamp: new Date().toISOString(),
        }),
      );
    }
  }

  handleDisconnect(client: WebSocket): void {
    this.clients.delete(client);
  }

  emitBookingStatusChanged(payload: Omit<BookingRealtimeEvent, 'event' | 'emittedAt'>): BookingRealtimeEvent {
    const message: BookingRealtimeEvent = {
      event: 'booking.status_changed',
      ...payload,
      emittedAt: new Date().toISOString(),
    };
    this.emittedEvents.push(message);

    const serialized = JSON.stringify(message);
    for (const client of this.clients) {
      if (client.readyState === 1) {
        client.send(serialized);
      }
    }
    return message;
  }

  getEmittedEvents(): readonly BookingRealtimeEvent[] {
    return this.emittedEvents;
  }
}
