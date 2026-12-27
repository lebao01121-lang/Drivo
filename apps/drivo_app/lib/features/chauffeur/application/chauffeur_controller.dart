import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../core/config/system_config_provider.dart';
import '../data/chauffeur_repository_impl.dart';
import '../domain/chauffeur_entities.dart';
import '../domain/chauffeur_usecases.dart';

final chauffeurPolicyProvider = Provider.autoDispose<ChauffeurPolicyConfig>((
  ref,
) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(chauffeurPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

/// Trạng thái đặt xe Có tài xế biển vàng (NĐ 158/2024 — tách biệt tự lái).
final class ChauffeurBookingState {
  const ChauffeurBookingState({
    required this.policy,
    required this.featureEnabled,
    required this.offerings,
    required this.passengers,
    this.selectedOfferingId,
    this.selectedCityCode,
    this.pickupAddress = 'Ga Quốc tế Tân Sơn Nhất, TP.HCM',
    this.dropoffAddress = 'Quận 1, TP.HCM',
    this.contractPreview,
    this.latestBooking,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final ChauffeurPolicyConfig policy;
  final bool featureEnabled;
  final List<ChauffeurOffering> offerings;
  final List<PassengerManifestEntry> passengers;
  final String? selectedOfferingId;
  final String? selectedCityCode;
  final String pickupAddress;
  final String dropoffAddress;
  final ElectronicTransportContract? contractPreview;
  final ChauffeurBooking? latestBooking;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  ChauffeurOffering? get selectedOffering {
    if (offerings.isEmpty) {
      return null;
    }
    if (selectedOfferingId == null) {
      return offerings.first;
    }
    return offerings.where((o) => o.id == selectedOfferingId).firstOrNull ??
        offerings.first;
  }

  ChauffeurBookingState copyWith({
    ChauffeurPolicyConfig? policy,
    bool? featureEnabled,
    List<ChauffeurOffering>? offerings,
    List<PassengerManifestEntry>? passengers,
    String? selectedOfferingId,
    String? selectedCityCode,
    bool clearCityFilter = false,
    String? pickupAddress,
    String? dropoffAddress,
    ElectronicTransportContract? contractPreview,
    ChauffeurBooking? latestBooking,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return ChauffeurBookingState(
      policy: policy ?? this.policy,
      featureEnabled: featureEnabled ?? this.featureEnabled,
      offerings: offerings ?? this.offerings,
      passengers: passengers ?? this.passengers,
      selectedOfferingId: selectedOfferingId ?? this.selectedOfferingId,
      selectedCityCode: clearCityFilter
          ? null
          : (selectedCityCode ?? this.selectedCityCode),
      pickupAddress: pickupAddress ?? this.pickupAddress,
      dropoffAddress: dropoffAddress ?? this.dropoffAddress,
      contractPreview: contractPreview ?? this.contractPreview,
      latestBooking: latestBooking ?? this.latestBooking,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

/// Controller Riverpod 3 (`autoDispose`) cho đặt xe Có tài xế biển vàng (`/r/chauffeur`).
final class ChauffeurBookingController extends Notifier<ChauffeurBookingState> {
  static const Uuid _uuid = Uuid();
  static const ValidateYellowPlateComplianceUseCase _plateValidator =
      ValidateYellowPlateComplianceUseCase();
  static const EvaluateDriverHoursComplianceUseCase _hoursEvaluator =
      EvaluateDriverHoursComplianceUseCase();
  static const ValidatePassengerManifestUseCase _manifestValidator =
      ValidatePassengerManifestUseCase();
  static const BuildElectronicTransportContractUseCase _contractBuilder =
      BuildElectronicTransportContractUseCase();

  @override
  ChauffeurBookingState build() {
    final policy = ref.watch(chauffeurPolicyProvider);
    final flags = ref.watch(featureFlagsProvider);
    final enabled = flags.isChauffeurYellowPlateEnabled;
    Future<void>.microtask(loadOfferings);
    return ChauffeurBookingState(
      policy: policy,
      featureEnabled: enabled,
      offerings: const <ChauffeurOffering>[],
      passengers: const <PassengerManifestEntry>[
        PassengerManifestEntry(
          id: 'pax-01',
          fullName: 'Nguyễn Minh Quân',
          idDocumentMasked: '0790***8912',
          phoneMasked: '090***1122',
          isLeadPassenger: true,
        ),
      ],
      isLoading: true,
    );
  }

  Future<void> loadOfferings({String? cityCode}) async {
    state = state.copyWith(
      isLoading: true,
      selectedCityCode: cityCode,
      clearCityFilter: cityCode == null,
      clearMessages: true,
    );
    final repo = ref.read(chauffeurRepositoryProvider);
    final result = await repo.fetchChauffeurOfferings(cityCode: cityCode);
    if (!ref.mounted) {
      return;
    }

    result.when(
      success: (offerings) {
        final nextSelected = offerings.isEmpty ? null : offerings.first.id;
        state = state.copyWith(
          offerings: offerings,
          selectedOfferingId: nextSelected,
          isLoading: false,
        );
        _refreshContractPreview();
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  void selectOffering(String offeringId) {
    state = state.copyWith(selectedOfferingId: offeringId, clearMessages: true);
    _refreshContractPreview();
  }

  void updateRoute({String? pickupAddress, String? dropoffAddress}) {
    state = state.copyWith(
      pickupAddress: pickupAddress ?? state.pickupAddress,
      dropoffAddress: dropoffAddress ?? state.dropoffAddress,
      clearMessages: true,
    );
    _refreshContractPreview();
  }

  void addPassenger({
    required String fullName,
    required String idDocumentMasked,
    required String phoneMasked,
  }) {
    if (fullName.trim().length < 2 || idDocumentMasked.trim().length < 4) {
      state = state.copyWith(
        errorMessage: 'Vui lòng nhập đầy đủ họ tên (>= 2 ký tự) và CCCD/Hộ chiếu hành khách.',
      );
      return;
    }
    final next = <PassengerManifestEntry>[
      ...state.passengers,
      PassengerManifestEntry(
        id: 'pax-${DateTime.now().millisecondsSinceEpoch}',
        fullName: fullName.trim(),
        idDocumentMasked: idDocumentMasked.trim(),
        phoneMasked: phoneMasked.trim().isEmpty
            ? '090***0000'
            : phoneMasked.trim(),
      ),
    ];
    state = state.copyWith(
      passengers: List<PassengerManifestEntry>.unmodifiable(next),
      clearMessages: true,
      feedbackMessage: 'Đã thêm hành khách vào Danh sách bắt buộc NĐ 158/2024.',
    );
    _refreshContractPreview();
  }

  void removePassenger(String passengerId) {
    final next = state.passengers
        .where((p) => p.id != passengerId)
        .toList(growable: false);
    state = state.copyWith(
      passengers: List<PassengerManifestEntry>.unmodifiable(next),
      clearMessages: true,
    );
    _refreshContractPreview();
  }

  DrivingHoursComplianceReport? evaluateSelectedDriverHours() {
    final selected = state.selectedOffering;
    if (selected == null) {
      return null;
    }
    return _hoursEvaluator.evaluate(
      driver: selected.driver,
      policy: state.policy,
      plannedTripMinutes: selected.estimatedDurationMinutes,
    );
  }

  void _refreshContractPreview() {
    final selected = state.selectedOffering;
    if (selected == null) {
      return;
    }
    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final preview = _contractBuilder(
      bookingId: 'PREVIEW-${selected.id}',
      vehicle: selected.vehicle,
      driver: selected.driver,
      pickupAddress: state.pickupAddress,
      dropoffAddress: state.dropoffAddress,
      passengers: state.passengers,
      allInTotal: selected.vehicle.allInTripRate,
      generatedAtUtc: now,
    );
    state = state.copyWith(contractPreview: preview);
  }

  Future<Result<ChauffeurBooking>> submitChauffeurBooking() async {
    final selected = state.selectedOffering;
    if (selected == null) {
      const err = ValidationFailure(
        code: 'CHAUFFEUR_OFFERING_REQUIRED',
        message: 'Vui lòng chọn xe biển vàng có tài xế trước khi đặt.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<ChauffeurBooking>(err);
    }

    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final plateRes = _plateValidator(
      vehicle: selected.vehicle,
      policy: state.policy,
      nowUtc: now,
    );
    if (plateRes is FailureResult<void>) {
      state = state.copyWith(errorMessage: plateRes.error.message);
      return FailureResult<ChauffeurBooking>(plateRes.error);
    }

    final hoursRes = _hoursEvaluator(
      driver: selected.driver,
      policy: state.policy,
      plannedTripMinutes: selected.estimatedDurationMinutes,
    );
    if (hoursRes is FailureResult<DrivingHoursComplianceReport>) {
      state = state.copyWith(errorMessage: hoursRes.error.message);
      return FailureResult<ChauffeurBooking>(hoursRes.error);
    }

    final manifestRes = _manifestValidator(
      passengers: state.passengers,
      vehicleSeatClass: selected.vehicle.seatClass,
    );
    if (manifestRes is FailureResult<void>) {
      state = state.copyWith(errorMessage: manifestRes.error.message);
      return FailureResult<ChauffeurBooking>(manifestRes.error);
    }

    final contract = _contractBuilder(
      bookingId: 'BK-${now.millisecondsSinceEpoch}',
      vehicle: selected.vehicle,
      driver: selected.driver,
      pickupAddress: state.pickupAddress,
      dropoffAddress: state.dropoffAddress,
      passengers: state.passengers,
      allInTotal: selected.vehicle.allInTripRate,
      generatedAtUtc: now,
    );

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(chauffeurRepositoryProvider);
    final res = await repo.createChauffeurBooking(
      offering: selected,
      pickupAddress: state.pickupAddress,
      dropoffAddress: state.dropoffAddress,
      pickupAtUtc: now.add(const Duration(hours: 2)),
      passengers: state.passengers,
      contract: contract,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (booking) {
        state = state.copyWith(
          isSubmitting: false,
          latestBooking: booking,
          contractPreview: booking.contract,
          feedbackMessage:
              'Đã khởi tạo đơn Có tài xế biển vàng ${booking.bookingCode} qua TGTT '
              'kèm Hợp đồng vận chuyển điện tử (${booking.passengers.length} hành khách).',
        );
        return Success<ChauffeurBooking>(booking);
      },
      failure: (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return FailureResult<ChauffeurBooking>(failure);
      },
    );
  }
}

final chauffeurBookingControllerProvider =
    NotifierProvider.autoDispose<
      ChauffeurBookingController,
      ChauffeurBookingState
    >(ChauffeurBookingController.new);

/// Trạng thái danh sách Empty-Leg liên tỉnh 5 vùng (`WHOLE_VEHICLE_CHARTER_ONLY`).
final class EmptyLegState {
  const EmptyLegState({
    required this.policy,
    required this.featureEnabled,
    required this.deals,
    this.selectedCityCode,
    this.latestBooking,
    this.isLoading = false,
    this.isBooking = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final ChauffeurPolicyConfig policy;
  final bool featureEnabled;
  final List<EmptyLegDeal> deals;
  final String? selectedCityCode;
  final ChauffeurBooking? latestBooking;
  final bool isLoading;
  final bool isBooking;
  final String? errorMessage;
  final String? feedbackMessage;

  EmptyLegState copyWith({
    ChauffeurPolicyConfig? policy,
    bool? featureEnabled,
    List<EmptyLegDeal>? deals,
    String? selectedCityCode,
    bool clearCity = false,
    ChauffeurBooking? latestBooking,
    bool? isLoading,
    bool? isBooking,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return EmptyLegState(
      policy: policy ?? this.policy,
      featureEnabled: featureEnabled ?? this.featureEnabled,
      deals: deals ?? this.deals,
      selectedCityCode: clearCity
          ? null
          : (selectedCityCode ?? this.selectedCityCode),
      latestBooking: latestBooking ?? this.latestBooking,
      isLoading: isLoading ?? this.isLoading,
      isBooking: isBooking ?? this.isBooking,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

/// Controller Riverpod 3 (`autoDispose`) cho Empty-Leg chiều về (`/r/empty-leg`).
final class EmptyLegController extends Notifier<EmptyLegState> {
  static const Uuid _uuid = Uuid();
  static const ValidateEmptyLegBookingUseCase _bookingValidator =
      ValidateEmptyLegBookingUseCase();
  static const BuildElectronicTransportContractUseCase _contractBuilder =
      BuildElectronicTransportContractUseCase();

  @override
  EmptyLegState build() {
    final policy = ref.watch(chauffeurPolicyProvider);
    final flags = ref.watch(featureFlagsProvider);
    final enabled = flags.isEmptyLegCharterEnabled;
    Future<void>.microtask(loadDeals);
    return EmptyLegState(
      policy: policy,
      featureEnabled: enabled,
      deals: const <EmptyLegDeal>[],
      isLoading: true,
    );
  }

  Future<void> loadDeals({String? cityCode}) async {
    state = state.copyWith(
      isLoading: true,
      selectedCityCode: cityCode,
      clearCity: cityCode == null,
      clearMessages: true,
    );
    final repo = ref.read(chauffeurRepositoryProvider);
    final res = await repo.fetchEmptyLegDeals(cityCode: cityCode);
    if (!ref.mounted) {
      return;
    }
    res.when(
      success: (deals) =>
          state = state.copyWith(deals: deals, isLoading: false),
      failure: (f) =>
          state = state.copyWith(isLoading: false, errorMessage: f.message),
    );
  }

  /// Đặt nguyên xe Empty-Leg — chặn cứng mọi yêu cầu bán ghế lẻ / đi ghép!
  Future<Result<ChauffeurBooking>> bookWholeVehicleCharter({
    required EmptyLegDeal deal,
    required List<PassengerManifestEntry> passengers,
    EmptyLegBookingMode requestedMode =
        EmptyLegBookingMode.wholeVehicleCharterOnly,
    bool requestedSingleSeat = false,
  }) async {
    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final validation = _bookingValidator(
      deal: deal,
      requestedMode: requestedMode,
      requestedSingleSeat: requestedSingleSeat,
      passengers: passengers,
      policy: state.policy,
      nowUtc: now,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<ChauffeurBooking>(validation.error);
    }

    final contract = _contractBuilder(
      bookingId: 'EL-${deal.id}-${now.millisecondsSinceEpoch}',
      vehicle: deal.vehicle,
      driver: deal.driver,
      pickupAddress: deal.originCityLabelVi,
      dropoffAddress: deal.destinationCityLabelVi,
      passengers: passengers,
      allInTotal: deal.emptyLegCharterFare,
      generatedAtUtc: now,
    );

    state = state.copyWith(isBooking: true, clearMessages: true);
    final repo = ref.read(chauffeurRepositoryProvider);
    final res = await repo.bookEmptyLegCharter(
      deal: deal,
      passengers: passengers,
      contract: contract,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (booking) async {
        await loadDeals(cityCode: state.selectedCityCode);
        if (!ref.mounted) {
          return Success<ChauffeurBooking>(booking);
        }
        state = state.copyWith(
          isBooking: false,
          latestBooking: booking,
          feedbackMessage:
              'Đã đặt nguyên xe Empty-Leg ${booking.bookingCode} (tiết kiệm ${deal.discountPercent}% so với chiều đi · thanh toán TGTT).',
        );
        return Success<ChauffeurBooking>(booking);
      },
      failure: (f) {
        state = state.copyWith(isBooking: false, errorMessage: f.message);
        return FailureResult<ChauffeurBooking>(f);
      },
    );
  }
}

final emptyLegControllerProvider =
    NotifierProvider.autoDispose<EmptyLegController, EmptyLegState>(
      EmptyLegController.new,
    );

/// Trạng thái Yêu cầu Báo giá (RFQ) đa điểm / cưới hỏi / sự kiện (`/r/rfq`).
final class RfqEventsState {
  const RfqEventsState({
    required this.policy,
    required this.featureEnabled,
    required this.requests,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final ChauffeurPolicyConfig policy;
  final bool featureEnabled;
  final List<RfqRequest> requests;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  RfqEventsState copyWith({
    ChauffeurPolicyConfig? policy,
    bool? featureEnabled,
    List<RfqRequest>? requests,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return RfqEventsState(
      policy: policy ?? this.policy,
      featureEnabled: featureEnabled ?? this.featureEnabled,
      requests: requests ?? this.requests,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

/// Controller Riverpod 3 (`autoDispose`) cho RFQ đa điểm / đám cưới / sự kiện.
final class RfqEventsController extends Notifier<RfqEventsState> {
  static const Uuid _uuid = Uuid();
  static const ValidateRfqSubmissionUseCase _submitValidator =
      ValidateRfqSubmissionUseCase();
  static const ValidateRfqBidSelectionUseCase _bidValidator =
      ValidateRfqBidSelectionUseCase();

  @override
  RfqEventsState build() {
    final policy = ref.watch(chauffeurPolicyProvider);
    final flags = ref.watch(featureFlagsProvider);
    final enabled = flags.isRfqEventsEnabled;
    Future<void>.microtask(loadRequests);
    return RfqEventsState(
      policy: policy,
      featureEnabled: enabled,
      requests: const <RfqRequest>[],
      isLoading: true,
    );
  }

  Future<void> loadRequests() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(chauffeurRepositoryProvider);
    final res = await repo.fetchRfqRequests();
    if (!ref.mounted) {
      return;
    }
    res.when(
      success: (list) =>
          state = state.copyWith(requests: list, isLoading: false),
      failure: (f) =>
          state = state.copyWith(isLoading: false, errorMessage: f.message),
    );
  }

  Future<Result<RfqRequest>> submitRfq({
    required RfqEventType eventType,
    required String title,
    required String cityCode,
    required List<String> stops,
    required DateTime eventStartAtUtc,
    required DateTime eventEndAtUtc,
    required int passengerCount,
    required int requestedSeatClass,
    String notes = '',
  }) async {
    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final validation = _submitValidator(
      title: title,
      cityCode: cityCode,
      stops: stops,
      eventStartAtUtc: eventStartAtUtc,
      eventEndAtUtc: eventEndAtUtc,
      passengerCount: passengerCount,
      requestedSeatClass: requestedSeatClass,
      policy: state.policy,
      nowUtc: now,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<RfqRequest>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(chauffeurRepositoryProvider);
    final res = await repo.submitRfqRequest(
      eventType: eventType,
      title: title,
      cityCode: cityCode,
      stops: stops,
      eventStartAtUtc: eventStartAtUtc,
      eventEndAtUtc: eventEndAtUtc,
      passengerCount: passengerCount,
      requestedSeatClass: requestedSeatClass,
      notes: notes,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (created) async {
        await loadRequests();
        if (!ref.mounted) {
          return Success<RfqRequest>(created);
        }
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              'Đã gửi yêu cầu RFQ "${created.title}" tới các đối tác biển vàng tại ${created.cityCode}.',
        );
        return Success<RfqRequest>(created);
      },
      failure: (f) {
        state = state.copyWith(isSubmitting: false, errorMessage: f.message);
        return FailureResult<RfqRequest>(f);
      },
    );
  }

  Future<Result<RfqRequest>> selectBidToConvertTgtt({
    required String rfqId,
    required String bidId,
  }) async {
    final rfq = state.requests.where((r) => r.id == rfqId).firstOrNull;
    if (rfq == null) {
      const err = ValidationFailure(
        code: 'RFQ_NOT_FOUND',
        message: 'Không tìm thấy yêu cầu RFQ.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<RfqRequest>(err);
    }
    final bid = rfq.bids.where((b) => b.id == bidId).firstOrNull;
    if (bid == null) {
      const err = ValidationFailure(
        code: 'RFQ_BID_NOT_FOUND',
        message: 'Không tìm thấy báo giá được chọn.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<RfqRequest>(err);
    }

    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final validation = _bidValidator(
      rfq: rfq,
      bid: bid,
      policy: state.policy,
      nowUtc: now,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<RfqRequest>(validation.error);
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    final repo = ref.read(chauffeurRepositoryProvider);
    final res = await repo.awardRfqBid(
      rfqId: rfqId,
      bidId: bidId,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (updated) async {
        await loadRequests();
        if (!ref.mounted) {
          return Success<RfqRequest>(updated);
        }
        state = state.copyWith(
          isSubmitting: false,
          feedbackMessage:
              'Đã chốt báo giá All-in ${bid.allInQuote.format()} → Chuyển đổi đơn TGTT ${updated.convertedBookingCode}.',
        );
        return Success<RfqRequest>(updated);
      },
      failure: (f) {
        state = state.copyWith(isSubmitting: false, errorMessage: f.message);
        return FailureResult<RfqRequest>(f);
      },
    );
  }
}

final rfqEventsControllerProvider =
    NotifierProvider.autoDispose<RfqEventsController, RfqEventsState>(
      RfqEventsController.new,
    );

/// Trạng thái điều phối lệnh tài xế đối tác biển vàng (`/o/driver-dispatch`).
final class ChauffeurDriverDispatchState {
  const ChauffeurDriverDispatchState({
    required this.policy,
    required this.orders,
    this.isLoading = false,
    this.isUpdating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final ChauffeurPolicyConfig policy;
  final List<DriverDispatchOrder> orders;
  final bool isLoading;
  final bool isUpdating;
  final String? errorMessage;
  final String? feedbackMessage;

  ChauffeurDriverDispatchState copyWith({
    ChauffeurPolicyConfig? policy,
    List<DriverDispatchOrder>? orders,
    bool? isLoading,
    bool? isUpdating,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return ChauffeurDriverDispatchState(
      policy: policy ?? this.policy,
      orders: orders ?? this.orders,
      isLoading: isLoading ?? this.isLoading,
      isUpdating: isUpdating ?? this.isUpdating,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

/// Controller Riverpod 3 (`autoDispose`) cho Tài xế đối tác biển vàng (`/o/driver-dispatch`).
final class ChauffeurDriverDispatchController
    extends Notifier<ChauffeurDriverDispatchState> {
  static const Uuid _uuid = Uuid();
  static const ValidateDriverDispatchTransitionUseCase _transitionValidator =
      ValidateDriverDispatchTransitionUseCase();
  static const EvaluateDriverHoursComplianceUseCase _hoursEvaluator =
      EvaluateDriverHoursComplianceUseCase();

  @override
  ChauffeurDriverDispatchState build() {
    final policy = ref.watch(chauffeurPolicyProvider);
    Future<void>.microtask(loadOrders);
    return ChauffeurDriverDispatchState(
      policy: policy,
      orders: const <DriverDispatchOrder>[],
      isLoading: true,
    );
  }

  Future<void> loadOrders() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(chauffeurRepositoryProvider);
    final res = await repo.fetchDriverDispatchOrders();
    if (!ref.mounted) {
      return;
    }
    res.when(
      success: (orders) =>
          state = state.copyWith(orders: orders, isLoading: false),
      failure: (f) =>
          state = state.copyWith(isLoading: false, errorMessage: f.message),
    );
  }

  DrivingHoursComplianceReport evaluateOrderDriverHours(
    DriverDispatchOrder order,
  ) {
    return _hoursEvaluator.evaluate(
      driver: order.driver,
      policy: state.policy,
      plannedTripMinutes: order.estimatedTripMinutes,
    );
  }

  Future<Result<DriverDispatchOrder>> advanceOrder({
    required String dispatchId,
    required DriverDispatchStatus nextStatus,
  }) async {
    final order = state.orders
        .where((o) => o.dispatchId == dispatchId)
        .firstOrNull;
    if (order == null) {
      const err = ValidationFailure(
        code: 'DISPATCH_ORDER_NOT_FOUND',
        message: 'Không tìm thấy lệnh điều xe.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<DriverDispatchOrder>(err);
    }

    final now = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    final validation = _transitionValidator(
      order: order,
      nextStatus: nextStatus,
      policy: state.policy,
      nowUtc: now,
    );
    if (validation is FailureResult<DriverDispatchStatus>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<DriverDispatchOrder>(validation.error);
    }

    state = state.copyWith(isUpdating: true, clearMessages: true);
    final repo = ref.read(chauffeurRepositoryProvider);
    final res = await repo.transitionDriverDispatch(
      dispatchId: dispatchId,
      nextStatus: nextStatus,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (updated) async {
        await loadOrders();
        if (!ref.mounted) {
          return Success<DriverDispatchOrder>(updated);
        }
        state = state.copyWith(
          isUpdating: false,
          feedbackMessage:
              'Lệnh ${updated.bookingCode} đã chuyển sang "${updated.status.labelVi}".',
        );
        return Success<DriverDispatchOrder>(updated);
      },
      failure: (f) {
        state = state.copyWith(isUpdating: false, errorMessage: f.message);
        return FailureResult<DriverDispatchOrder>(f);
      },
    );
  }
}

final chauffeurDriverDispatchControllerProvider =
    NotifierProvider.autoDispose<
      ChauffeurDriverDispatchController,
      ChauffeurDriverDispatchState
    >(ChauffeurDriverDispatchController.new);
