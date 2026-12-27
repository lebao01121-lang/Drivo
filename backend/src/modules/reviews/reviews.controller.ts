import { Body, Controller, Get, Headers, Param, Post } from '@nestjs/common';
import { ReviewsService } from './reviews.service';

@Controller('bookings/:bookingId/reviews')
export class ReviewsController {
  constructor(private readonly reviewsService: ReviewsService) {}

  @Get()
  getReviews(@Param('bookingId') bookingId: string) {
    return this.reviewsService.getReviews(bookingId);
  }

  @Post()
  submitReview(
    @Param('bookingId') bookingId: string,
    @Headers('x-user-id') userId: string | undefined,
    @Body() body: { reviewerRole: 'RENTER' | 'OWNER'; rating: number; comment?: string },
  ) {
    return this.reviewsService.submitReview(bookingId, userId ?? 'user-renter-001', body);
  }
}
