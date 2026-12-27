import { Body, Controller, Get, Headers, HttpCode, Optional, Param, Post } from '@nestjs/common';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { BookingsService } from '../bookings/bookings.service';
import { ChatModerationService } from './chat-moderation.service';

@Controller('bookings/:bookingId/chat')
export class ChatController {
  constructor(
    private readonly chatModerationService: ChatModerationService,
    @Optional() private readonly bookingsService?: BookingsService,
  ) {}

  @Get('messages')
  list(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.assertBookingParticipantIfScoped(bookingId, userId, adminRole);
    return this.chatModerationService.listMessages(bookingId);
  }

  @Post('messages')
  @RateLimitBucket('chat_send')
  send(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body() body: { content: string; messageType?: string },
  ) {
    this.assertBookingParticipantIfScoped(bookingId, userId, adminRole);
    return this.chatModerationService.sendMessage(
      bookingId,
      userId ?? 'user-renter-001',
      body.content,
      body.messageType ?? 'TEXT',
    );
  }

  @Post('moderate-attachment')
  @HttpCode(200)
  moderateAttachment(
    @Body()
    body: {
      extractedOcrText: string;
      containsQrCode: boolean;
      qrPayloadSample?: string;
    },
  ) {
    return this.chatModerationService.moderateAttachment(body);
  }

  private assertBookingParticipantIfScoped(
    bookingId: string,
    userId?: string,
    adminRole?: string,
  ): void {
    if (!this.bookingsService || (!userId && !adminRole)) {
      return;
    }
    const exists = this.bookingsService.listBookings().some((b) => b.id === bookingId);
    if (exists) {
      this.bookingsService.getBookingForActor(bookingId, userId, adminRole);
    }
  }
}
