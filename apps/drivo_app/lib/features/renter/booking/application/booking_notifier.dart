import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../../../core/supabase/supabase_booking_service.dart';
import '../../../../shared/domain/booking_sync_bus.dart';
import '../../../../shared/domain/session_state.dart';
import '../../../growth/data/growth_repository_impl.dart';
import '../../../growth/domain/growth_entities.dart';
import '../../discovery/domain/discovery_entities.dart';
import '../../trips/application/renter_trips_notifier.dart';
import '../../trips/domain/renter_trips_entities.dart';
import '../../vehicle_detail/application/vehicle_detail_notifier.dart';
import '../data/booking_repository_impl.dart';
import '../domain/booking_creation_entities.dart';

@immutable
final class BookingCreationState {
  const BookingCreationState({
    required this.vehicle,
    required this.selectedMode,
    this.packageType = RentalPackageType.dailyStandard,
    this.multiCarRtbVehicleIds = const <String>[],
    this.appliedVoucherCode,
    this.voucherDiscountVnd = 0,
    this.voucherMessage,
    this.deliveryRequested = false,
    this.secondaryDriverIds = const <String>[],
    this.acceptedExclusions = true,
    this.isSubmitting = false,
    this.receipt,
    this.errorMessage,
  });

  final DiscoveryVehicle vehicle;
  final BookingMode selectedMode;
  final RentalPackageType packageType;
  final List<String> multiCarRtbVehicleIds;
  final String? appliedVoucherCode;
  final int voucherDiscountVnd;
  final String? voucherMessage;
  final bool deliveryRequested;
  final List<String> secondaryDriverIds;
  final bool acceptedExclusions;
  final bool isSubmitting;
  final CreatedBookingReceipt? receipt;
  final String? errorMessage;

  BookingCreationState copyWith({
    BookingMode? selectedMode,
    RentalPackageType? packageType,
    List<String>? multiCarRtbVehicleIds,
    String? appliedVoucherCode,
    int? voucherDiscountVnd,
    String? voucherMessage,
    bool? deliveryRequested,
    List<String>? secondaryDriverIds,
    bool? acceptedExclusions,
    bool? isSubmitting,
    CreatedBookingReceipt? receipt,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BookingCreationState(
      vehicle: vehicle,
      selectedMode: selectedMode ?? this.selectedMode,
      packageType: packageType ?? this.packageType,
      multiCarRtbVehicleIds:
          multiCarRtbVehicleIds ?? this.multiCarRtbVehicleIds,
      appliedVoucherCode: appliedVoucherCode ?? this.appliedVoucherCode,
      voucherDiscountVnd: voucherDiscountVnd ?? this.voucherDiscountVnd,
      voucherMessage: voucherMessage ?? this.voucherMessage,
      deliveryRequested: deliveryRequested ?? this.deliveryRequested,
      secondaryDriverIds: secondaryDriverIds ?? this.secondaryDriverIds,
      acceptedExclusions: acceptedExclusions ?? this.acceptedExclusions,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      receipt: receipt ?? this.receipt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class BookingCreationNotifier extends Notifier<BookingCreationState> {
  BookingCreationNotifier(this.vehicleId);

  final String vehicleId;

  @override
  BookingCreationState build() {
    final detail = ref.watch(vehicleDetailNotifierProvider(vehicleId));
    return BookingCreationState(
      vehicle: detail.vehicle,
      selectedMode: detail.vehicle.instantBookEnabled
          ? BookingMode.instantBook
          : BookingMode.requestToBookSingle,
    );
  }

  void setDeliveryRequested(bool requested) {
    state = state.copyWith(deliveryRequested: requested);
  }

  void setAcceptedExclusions(bool accepted) {
    state = state.copyWith(acceptedExclusions: accepted, clearError: true);
  }

  void toggleSecondaryDriver(String driverId) {
    final next = List<String>.from(state.secondaryDriverIds);
    if (next.contains(driverId)) {
      next.remove(driverId);
    } else if (next.length < 2) {
      next.add(driverId);
    }
    state = state.copyWith(secondaryDriverIds: List<String>.unmodifiable(next));
  }

  void selectPackageType(RentalPackageType type) {
    final config = ref.read(systemConfigProvider);
    final flags = ref.read(featureFlagsProvider);
    if (type.isHourlyTier2) {
      final check = const HourlyBookingV20PolicyUseCase()
          .computeHourlyPackageTotalVnd(
            packageType: type,
            dailyAllInVnd: state.vehicle.dailyAllInVnd,
            featureFlagEnabled: flags.isHourly4h8hEnabled,
            hasStableTier2Keyless: state.vehicle.hasStableTier2Keyless,
            estimatedHourlyCm1Vnd: state.vehicle.estimatedHourlyCm1Vnd,
            rateFactor4h: config.hourly4hRateFactor,
            rateFactor6h: config.hourly6hRateFactor,
            rateFactor8h: config.hourly8hRateFactor,
            voucherDiscountVnd: state.voucherDiscountVnd,
          );
      check.when(
        success: (_) {
          state = state.copyWith(packageType: type, clearError: true);
        },
        failure: (failure) {
          state = state.copyWith(errorMessage: failure.message);
        },
      );
      return;
    }

    final check = const BookingV15PolicyUseCase().computePackageTotalVnd(
      packageType: type,
      standardTripTotalVnd: state.vehicle.standardTripTotalVnd,
      dailyAllInVnd: state.vehicle.dailyAllInVnd,
      isStaffedFleet: state.vehicle.isStaffedFleet,
      estimated12hCm1Vnd: state.vehicle.estimated12hCm1Vnd,
      package12hRateFactor: config.package12hRateFactor,
      monthlyDiscountRate: config.monthlyRentalDiscountRate,
      voucherDiscountVnd: state.voucherDiscountVnd,
    );
    check.when(
      success: (_) {
        state = state.copyWith(packageType: type, clearError: true);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
      },
    );
  }

  void toggleBackupRtbVehicle(String candidateVehicleId) {
    final flags = ref.read(featureFlagsProvider);
    final config = ref.read(systemConfigProvider);
    final next = List<String>.from(state.multiCarRtbVehicleIds);
    if (next.contains(candidateVehicleId)) {
      next.remove(candidateVehicleId);
      state = state.copyWith(
        multiCarRtbVehicleIds: List<String>.unmodifiable(next),
        clearError: true,
      );
      return;
    }
    final allSelected = <String>[state.vehicle.id, ...next, candidateVehicleId];
    final validation = const BookingV15PolicyUseCase()
        .validateMultiCarRtbSelection(
          vehicleIds: allSelected,
          featureFlagEnabled: flags.isMultiCarRtbEnabled,
          maxAllowedCars: config.multiCarRtbMaxCount,
        );
    validation.when(
      success: (_) {
        next.add(candidateVehicleId);
        state = state.copyWith(
          selectedMode: BookingMode.requestToBookMultiV15,
          multiCarRtbVehicleIds: List<String>.unmodifiable(next),
          clearError: true,
        );
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
      },
    );
  }

  Future<bool> applyVoucher(String code) async {
    final config = ref.read(systemConfigProvider);
    final detail = ref.read(vehicleDetailNotifierProvider(vehicleId));
    final platformTakeRate =
        config.renterServiceFeeRate + config.ownerCommissionRate;
    final estimatedCmBeforePromoVnd =
        (detail.breakdown.totalCustomerVnd * platformTakeRate).round();
    final res = await ref
        .read(growthRepositoryProvider)
        .validateAndApplyVoucher(
          code: code,
          city: DrivoCityCode.fromCode(state.vehicle.cityCode),
          rentalDays: config.standardTripDays > 0 ? config.standardTripDays : 3,
          subtotalVnd: detail.breakdown.totalCustomerVnd,
          estimatedCmBeforePromoVnd: estimatedCmBeforePromoVnd,
          isNewUser: false,
        );
    if (!ref.mounted) {
      return false;
    }
    return res.when(
      success: (decision) {
        if (!decision.applied) {
          state = state.copyWith(
            voucherDiscountVnd: 0,
            voucherMessage: decision.messageVi,
            errorMessage: decision.messageVi,
          );
          return false;
        }
        state = state.copyWith(
          appliedVoucherCode: decision.code,
          voucherDiscountVnd: decision.discountVnd,
          voucherMessage: decision.messageVi,
          clearError: true,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(
          voucherDiscountVnd: 0,
          errorMessage: failure.message,
        );
        return false;
      },
    );
  }

  Future<CreatedBookingReceipt?> submitBooking() async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    final config = ref.read(systemConfigProvider);
    final flags = ref.read(featureFlagsProvider);
    final detail = ref.read(vehicleDetailNotifierProvider(vehicleId));
    final nowUtc = config.serverAdjustedNowUtc;
    final days = config.standardTripDays > 0 ? config.standardTripDays : 3;
    final startAt = nowUtc.add(const Duration(days: 2));
    final hourlyHours = state.packageType.hourlyDurationHours;
    final endAt = hourlyHours != null
        ? startAt.add(Duration(hours: hourlyHours))
        : startAt.add(Duration(days: days));

    final int computedTotal;
    if (state.packageType.isHourlyTier2) {
      final hourlyCheck = const HourlyBookingV20PolicyUseCase()
          .computeHourlyPackageTotalVnd(
            packageType: state.packageType,
            dailyAllInVnd: state.vehicle.dailyAllInVnd,
            featureFlagEnabled: flags.isHourly4h8hEnabled,
            hasStableTier2Keyless: state.vehicle.hasStableTier2Keyless,
            estimatedHourlyCm1Vnd: state.vehicle.estimatedHourlyCm1Vnd,
            rateFactor4h: config.hourly4hRateFactor,
            rateFactor6h: config.hourly6hRateFactor,
            rateFactor8h: config.hourly8hRateFactor,
            voucherDiscountVnd: state.voucherDiscountVnd,
          );
      final hourlyError = hourlyCheck.when(
        success: (_) => null,
        failure: (f) => f.message,
      );
      if (hourlyError != null) {
        state = state.copyWith(isSubmitting: false, errorMessage: hourlyError);
        return null;
      }
      computedTotal = hourlyCheck.when(
        success: (v) => v,
        failure: (_) => detail.breakdown.totalCustomerVnd,
      );
    } else {
      computedTotal = const BookingV15PolicyUseCase()
          .computePackageTotalVnd(
            packageType: state.packageType,
            standardTripTotalVnd: detail.breakdown.totalCustomerVnd,
            dailyAllInVnd: state.vehicle.dailyAllInVnd,
            isStaffedFleet: state.vehicle.isStaffedFleet,
            estimated12hCm1Vnd: state.vehicle.estimated12hCm1Vnd,
            package12hRateFactor: config.package12hRateFactor,
            monthlyDiscountRate: config.monthlyRentalDiscountRate,
            voucherDiscountVnd: state.voucherDiscountVnd,
          )
          .when(
            success: (v) => v,
            failure: (_) => detail.breakdown.totalCustomerVnd,
          );
    }

    final useCase = CreateBookingUseCase(
      ref.read(bookingCreationRepositoryProvider),
    );
    final result = await useCase.execute(
      BookingCreationInput(
        vehicleId: state.vehicle.id,
        vehicleTitle: state.vehicle.title,
        startAtUtc: startAt,
        endAtUtc: endAt,
        requestedMode: state.selectedMode,
        vehicleCalendarHealthScore: state.vehicle.calendarHealthScore,
        minInstantBookCalendarHealth: config.instantBookMinCalendarHealth > 0
            ? config.instantBookMinCalendarHealth
            : 85,
        acceptedInsuranceExclusions: state.acceptedExclusions,
        deliveryRequested: state.deliveryRequested,
        deliveryFeeVnd: 0,
        totalCustomerVnd: computedTotal,
        securityDepositVnd: detail.breakdown.securityDepositVnd,
        secondaryDriverIds: state.secondaryDriverIds,
      ),
      bookingHoldTtlMinutes: config.bookingHoldTtlMinutes,
    );

    return result.when(
      success: (receipt) async {
        final session = ref.read(sessionProvider);
        final renterName = session.displayName.trim().isNotEmpty
            ? session.displayName.trim()
            : (session.email.isNotEmpty
                  ? session.email.split('@').first
                  : 'Khách thuê Drivo');
        final totalDays = receipt.endAtUtc
            .difference(receipt.startAtUtc)
            .inDays
            .clamp(1, 365);
        final plate =
            '51K-${receipt.vehicleId.hashCode.abs() % 900 + 100}.88';

        // 1. Đẩy sang bus cục bộ (demo offline: Chủ xe thấy đơn ngay lập tức).
        ref
            .read(sharedBookingSyncBusProvider.notifier)
            .upsertOrder(
              SharedBookingOrder(
                bookingCode: receipt.bookingId,
                vehicleId: receipt.vehicleId,
                vehicleTitle: receipt.vehicleTitle,
                vehiclePlate: plate,
                renterName: renterName,
                pickupLabel: state.vehicle.district,
                startAtUtc: receipt.startAtUtc,
                endAtUtc: receipt.endAtUtc,
                days: totalDays,
                totalVnd: receipt.totalCustomerVnd,
                securityDepositVnd: receipt.securityDepositVnd,
                status: 'PENDING_OWNER_APPROVAL',
                createdAtUtc: DateTime.now().toUtc(),
                isEvVehicle: state.vehicle.isEv,
              ),
            );

        // 2. Đồng bộ trực tiếp lên Supabase `public.bookings` (await để đảm bảo Chủ xe thấy ngay).
        final supaBookings = ref.read(supabaseBookingServiceProvider);
        if (supaBookings.isAvailable) {
          final createdRemote = await supaBookings.createBooking(
            bookingCode: receipt.bookingId,
            renterName: renterName,
            renterPhone: session.maskedPhone,
            vehicleId: receipt.vehicleId,
            vehicleName: receipt.vehicleTitle,
            vehiclePlate: plate,
            pickupLabel: state.vehicle.district,
            startTimeUtc: receipt.startAtUtc,
            endTimeUtc: receipt.endAtUtc,
            days: totalDays,
            totalVnd: receipt.totalCustomerVnd,
          );
          if (createdRemote == null && ref.mounted) {
            state = state.copyWith(
              isSubmitting: false,
              errorMessage:
                  'Không thể đồng bộ đơn đặt xe lên Supabase. Kiểm tra kết nối mạng và quyền RLS bảng bookings.',
            );
            return null;
          }
        }

        if (!ref.mounted) {
          return receipt;
        }

        // 3. Cập nhật danh sách chuyến đi của Khách thuê với trạng thái chờ chủ xe duyệt.
        ref
            .read(renterTripsNotifierProvider.notifier)
            .addCreatedTrip(
              RenterTripItem(
                bookingId: receipt.bookingId,
                vehicleId: receipt.vehicleId,
                vehicleTitle: receipt.vehicleTitle,
                statusApiValue: 'PENDING_APPROVAL',
                startAtUtc: receipt.startAtUtc,
                endAtUtc: receipt.endAtUtc,
                totalCustomerVnd: receipt.totalCustomerVnd,
                securityDepositVnd: receipt.securityDepositVnd,
                isEvVehicle: state.vehicle.isEv,
              ),
            );
        state = state.copyWith(
          isSubmitting: false,
          receipt: receipt,
          clearError: true,
        );
        return receipt;
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return null;
      },
    );
  }
}

final bookingCreationNotifierProvider = NotifierProvider.autoDispose
    .family<BookingCreationNotifier, BookingCreationState, String>(
      BookingCreationNotifier.new,
    );
