import { Body, Controller, Headers, Optional, Post } from '@nestjs/common';
import { BookingsService } from '../bookings/bookings.service';
import { MediaService } from './media.service';

@Controller('media')
export class MediaController {
  constructor(
    private readonly mediaService: MediaService,
    @Optional() private readonly bookingsService?: BookingsService,
  ) {}

  @Post('presigned-upload')
  createPresignedUpload(
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body()
    body: {
      bookingId: string;
      checkpointCode: string;
      contentType: string;
      sha256Hash: string;
      isMockedGps: boolean;
      latitude?: number | null;
      longitude?: number | null;
      expiresInSeconds?: number;
    },
  ) {
    this.assertBookingAccessIfScoped(body.bookingId, userId, adminRole);
    return this.mediaService.createPresignedUpload(body);
  }

  @Post('presigned-video-upload')
  createPresignedVideoUpload(
    @Headers('x-user-id') userId: string | undefined,
    @Headers('x-admin-role') adminRole: string | undefined,
    @Body()
    body: {
      bookingId: string;
      handoverType: 'CHECK_IN' | 'CHECK_OUT';
      durationSeconds: number;
      sha256Hash: string;
      isMockedGps: boolean;
      latitude?: number | null;
      longitude?: number | null;
      expiresInSeconds?: number;
    },
  ) {
    this.assertBookingAccessIfScoped(body.bookingId, userId, adminRole);
    return this.mediaService.createPresignedVideoUpload(body);
  }

  private assertBookingAccessIfScoped(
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
