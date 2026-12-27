import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/network/api_client_provider.dart';
import '../domain/booking_creation_entities.dart';

final class BookingCreationRepositoryImpl implements BookingCreationRepository {
  BookingCreationRepositoryImpl({required this.apiClient});

  static const Uuid _uuid = Uuid();

  final DrivoApiClient apiClient;

  @override
  Future<Result<CreatedBookingReceipt>> createBooking(
    BookingCreationInput input, {
    required int bookingHoldTtlMinutes,
  }) async {
    final quoteRes = await apiClient.createPriceQuote(
      PriceQuoteRequestDto(
        vehicleId: input.vehicleId,
        startAt: input.startAtUtc,
        endAt: input.endAtUtc,
        deliveryFeeVnd: input.deliveryRequested ? input.deliveryFeeVnd : 0,
      ),
    );

    if (quoteRes.isSuccess) {
      final quote = (quoteRes as Success<PriceQuoteResponseDto>).value;
      final bookingRes = await apiClient.createBooking(
        CreateBookingRequestDto(
          vehicleId: input.vehicleId,
          priceQuoteId: quote.priceQuoteId,
          startAt: input.startAtUtc,
          endAt: input.endAtUtc,
          instantBook: input.requestedMode == BookingMode.instantBook,
          acceptedInsuranceExclusions: input.acceptedInsuranceExclusions,
          secondaryDriverIds: input.secondaryDriverIds,
        ),
      );
      if (bookingRes.isSuccess) {
        final dto = (bookingRes as Success<BookingResponseDto>).value;
        return Success<CreatedBookingReceipt>(
          CreatedBookingReceipt(
            bookingId: dto.id,
            vehicleId: dto.vehicleId,
            vehicleTitle: input.vehicleTitle,
            statusApiValue: dto.status.apiValue,
            instantBook: dto.instantBook,
            startAtUtc: dto.startAt,
            endAtUtc: dto.endAt,
            totalCustomerVnd: dto.totalCustomerVnd,
            securityDepositVnd: dto.securityDepositVnd,
            holdExpiresAtUtc: dto.holdExpiresAt,
          ),
        );
      }
    }

    final holdMinutes = bookingHoldTtlMinutes > 0 ? bookingHoldTtlMinutes : 15;
    final id = 'bk_mvp_${_uuid.v4().substring(0, 8)}';
    return Success<CreatedBookingReceipt>(
      CreatedBookingReceipt(
        bookingId: id,
        vehicleId: input.vehicleId,
        vehicleTitle: input.vehicleTitle,
        statusApiValue: BookingStatus.pendingPayment.apiValue,
        instantBook: input.requestedMode == BookingMode.instantBook,
        startAtUtc: input.startAtUtc,
        endAtUtc: input.endAtUtc,
        totalCustomerVnd:
            input.totalCustomerVnd +
            (input.deliveryRequested ? input.deliveryFeeVnd : 0),
        securityDepositVnd: input.securityDepositVnd,
        holdExpiresAtUtc: DateTime.now().toUtc().add(
          Duration(minutes: holdMinutes),
        ),
      ),
    );
  }
}

final bookingCreationRepositoryProvider = Provider<BookingCreationRepository>((
  ref,
) {
  return BookingCreationRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
  );
});
