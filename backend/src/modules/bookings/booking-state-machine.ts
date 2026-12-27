import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { BookingStatus } from '../../common/domain.enums';

export interface StateTransitionContext {
  verifiedByPspIpn?: boolean;
  pspTransactionId?: string;
  actorType: string;
  actorId?: string | null;
  reason: string;
}

export const ALLOWED_BOOKING_TRANSITIONS: Record<BookingStatus, readonly BookingStatus[]> = {
  [BookingStatus.PENDING_PAYMENT]: [
    BookingStatus.PENDING_APPROVAL,
    BookingStatus.CONFIRMED,
    BookingStatus.CANCELLED,
  ],
  [BookingStatus.PENDING_APPROVAL]: [BookingStatus.CONFIRMED, BookingStatus.CANCELLED],
  [BookingStatus.CONFIRMED]: [
    BookingStatus.AWAITING_FINAL_PAYMENT,
    BookingStatus.READY_FOR_HANDOVER,
    BookingStatus.CANCELLED,
  ],
  [BookingStatus.AWAITING_FINAL_PAYMENT]: [
    BookingStatus.READY_FOR_HANDOVER,
    BookingStatus.CANCELLED,
  ],
  [BookingStatus.READY_FOR_HANDOVER]: [BookingStatus.IN_PROGRESS, BookingStatus.CANCELLED],
  [BookingStatus.IN_PROGRESS]: [
    BookingStatus.OVERDUE,
    BookingStatus.ACCIDENT_IMPOUNDED,
    BookingStatus.SETTLEMENT_WINDOW_24H,
    BookingStatus.DISPUTED,
  ],
  [BookingStatus.OVERDUE]: [BookingStatus.SETTLEMENT_WINDOW_24H, BookingStatus.DISPUTED],
  [BookingStatus.ACCIDENT_IMPOUNDED]: [BookingStatus.DISPUTED],
  [BookingStatus.SETTLEMENT_WINDOW_24H]: [BookingStatus.DISPUTED, BookingStatus.COMPLETED],
  [BookingStatus.DISPUTED]: [BookingStatus.COMPLETED],
  [BookingStatus.COMPLETED]: [],
  [BookingStatus.CANCELLED]: [],
};

const IPN_GATED_TRANSITIONS = new Set<string>([
  `${BookingStatus.PENDING_PAYMENT}->${BookingStatus.PENDING_APPROVAL}`,
  `${BookingStatus.PENDING_PAYMENT}->${BookingStatus.CONFIRMED}`,
  `${BookingStatus.CONFIRMED}->${BookingStatus.READY_FOR_HANDOVER}`,
  `${BookingStatus.AWAITING_FINAL_PAYMENT}->${BookingStatus.READY_FOR_HANDOVER}`,
]);

export function assertValidBookingTransition(
  fromStatus: BookingStatus,
  toStatus: BookingStatus,
  context: StateTransitionContext,
): void {
  const allowedTargets = ALLOWED_BOOKING_TRANSITIONS[fromStatus] ?? [];
  if (!allowedTargets.includes(toStatus)) {
    throw new BadRequestException({
      code: 'INVALID_BOOKING_STATE_TRANSITION',
      message: `Transition from ${fromStatus} to ${toStatus} is not permitted by Drivo 12-state Booking State Machine.`,
    });
  }

  const transitionKey = `${fromStatus}->${toStatus}`;
  if (IPN_GATED_TRANSITIONS.has(transitionKey)) {
    if (!context.verifiedByPspIpn || !context.pspTransactionId) {
      throw new ForbiddenException({
        code: 'PAYMENT_IPN_REQUIRED',
        message: `Transition ${transitionKey} is strictly restricted to HMAC-verified server-to-server PSP IPN webhooks.`,
      });
    }
  }
}
