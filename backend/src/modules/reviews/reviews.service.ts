import { BadRequestException, Injectable } from '@nestjs/common';
import { BookingStatus } from '../../common/domain.enums';
import { BookingsService } from '../bookings/bookings.service';
import { SystemConfigService } from '../system-config/system-config.service';

interface StoredReview {
  reviewerId: string;
  reviewerRole: 'RENTER' | 'OWNER';
  rating: number;
  comment: string | null;
  submittedAt: string;
}

@Injectable()
export class ReviewsService {
  private readonly reviewsByBooking = new Map<string, Map<'RENTER' | 'OWNER', StoredReview>>();

  constructor(
    private readonly bookingsService: BookingsService,
    private readonly systemConfigService: SystemConfigService,
  ) {}

  submitReview(
    bookingId: string,
    reviewerId: string,
    input: { reviewerRole: 'RENTER' | 'OWNER'; rating: number; comment?: string; now?: Date },
  ) {
    const booking = this.bookingsService.getBookingById(bookingId);
    if (booking.status !== BookingStatus.COMPLETED || !booking.completedAt) {
      throw new BadRequestException({
        code: 'REVIEW_REQUIRES_COMPLETED_BOOKING',
        message: 'Reviews can only be submitted after booking reaches COMPLETED status.',
      });
    }

    if (!Number.isInteger(input.rating) || input.rating < 1 || input.rating > 5) {
      throw new BadRequestException({
        code: 'INVALID_REVIEW_RATING',
        message: 'Rating must be an integer between 1 and 5.',
      });
    }

    const now = input.now ?? new Date();
    const deadline = this.computeDeadline(booking.completedAt);
    if (now.getTime() > deadline.getTime()) {
      throw new BadRequestException({
        code: 'REVIEW_WINDOW_EXPIRED',
        message: '7-day double-blind review window has closed (NO auto 5-star is generated).',
      });
    }

    let bookingMap = this.reviewsByBooking.get(bookingId);
    if (!bookingMap) {
      bookingMap = new Map();
      this.reviewsByBooking.set(bookingId, bookingMap);
    }

    if (bookingMap.has(input.reviewerRole)) {
      throw new BadRequestException({
        code: 'REVIEW_ALREADY_SUBMITTED',
        message: `${input.reviewerRole} has already submitted a review for booking ${bookingId}.`,
      });
    }

    bookingMap.set(input.reviewerRole, {
      reviewerId,
      reviewerRole: input.reviewerRole,
      rating: input.rating,
      comment: input.comment?.trim() ?? null,
      submittedAt: now.toISOString(),
    });

    return this.getReviews(bookingId, now);
  }

  getReviews(bookingId: string, now: Date = new Date()) {
    const booking = this.bookingsService.getBookingById(bookingId);
    const completedAt = booking.completedAt ?? booking.createdAt;
    const deadline = this.computeDeadline(completedAt);
    const bookingMap = this.reviewsByBooking.get(bookingId) ?? new Map();

    const renterReview = bookingMap.get('RENTER');
    const ownerReview = bookingMap.get('OWNER');

    // BR-10: Reveal ONLY when both submitted OR after 7-day window; strictly NO auto 5-star!
    const bothSubmitted = Boolean(renterReview && ownerReview);
    const deadlinePassed = now.getTime() >= deadline.getTime();
    const revealed = bothSubmitted || deadlinePassed;

    return {
      bookingId,
      revealDeadlineAt: deadline.toISOString(),
      revealed,
      autoFiveStarEnabled: false as const,
      reviews: (['RENTER', 'OWNER'] as const).map((role) => {
        const rec = bookingMap.get(role);
        return {
          reviewerRole: role,
          submitted: Boolean(rec),
          rating: revealed && rec ? rec.rating : null,
          comment: revealed && rec ? rec.comment : null,
        };
      }),
    };
  }

  private computeDeadline(completedAtIso: string): Date {
    const windowDays = this.systemConfigService.getInteger('ttl.review_window_days');
    return new Date(new Date(completedAtIso).getTime() + windowDays * 24 * 3600 * 1000);
  }
}
