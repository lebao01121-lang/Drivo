import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../fleet/application/fleet_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../data/earnings_repository_impl.dart';
import '../domain/earnings_entities.dart';
import '../domain/earnings_usecases.dart';

/// Trạng thái Thu nhập chờ thanh toán / Số dư đối soát, thuế NĐ 117/2025 & chứng từ PDF.
final class OwnerEarningsState {
  const OwnerEarningsState({
    required this.policy,
    required this.activeRole,
    required this.taxCertificates,
    required this.platformInvoices,
    this.summary,
    this.isLoading = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final OwnerEarningsPolicy policy;
  final FleetMemberRole activeRole;
  final OwnerEarningsSummary? summary;
  final List<TaxCertificateDocument> taxCertificates;
  final List<PlatformFeeInvoiceDocument> platformInvoices;
  final bool isLoading;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get canViewEarningsAndTax =>
      const CheckEarningsAccessUseCase().call(activeRole).isSuccess;

  OwnerEarningsState copyWith({
    OwnerEarningsPolicy? policy,
    FleetMemberRole? activeRole,
    OwnerEarningsSummary? summary,
    List<TaxCertificateDocument>? taxCertificates,
    List<PlatformFeeInvoiceDocument>? platformInvoices,
    bool? isLoading,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerEarningsState(
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      summary: summary ?? this.summary,
      taxCertificates: taxCertificates ?? this.taxCertificates,
      platformInvoices: platformInvoices ?? this.platformInvoices,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final ownerEarningsPolicyProvider = Provider.autoDispose<OwnerEarningsPolicy>((
  ref,
) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(ownerEarningsPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

/// Controller Riverpod 3.x (`autoDispose`) cho Thu nhập chờ thanh toán & Thuế khấu trừ NĐ 117/2025.
final class OwnerEarningsController extends Notifier<OwnerEarningsState> {
  static const CheckEarningsAccessUseCase _accessGuard =
      CheckEarningsAccessUseCase();

  @override
  OwnerEarningsState build() {
    final policy = ref.watch(ownerEarningsPolicyProvider);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);
    Future<void>.microtask(loadEarnings);
    return OwnerEarningsState(
      policy: policy,
      activeRole: activeRole,
      taxCertificates: const <TaxCertificateDocument>[],
      platformInvoices: const <PlatformFeeInvoiceDocument>[],
      isLoading: true,
    );
  }

  Future<void> loadEarnings() async {
    final access = _accessGuard(state.activeRole);
    if (access is FailureResult<void>) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: access.error.message,
      );
      return;
    }

    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(ownerEarningsRepositoryProvider);
    final summaryRes = await repo.fetchEarningsSummary(policy: state.policy);
    final certRes = await repo.fetchTaxCertificates();
    final invRes = await repo.fetchPlatformInvoices();
    if (!ref.mounted) {
      return;
    }

    summaryRes.when(
      success: (summary) {
        final certs = certRes.when(
          success: (list) => list,
          failure: (_) => const <TaxCertificateDocument>[],
        );
        final invoices = invRes.when(
          success: (list) => list,
          failure: (_) => const <PlatformFeeInvoiceDocument>[],
        );
        state = state.copyWith(
          summary: summary,
          taxCertificates: certs,
          platformInvoices: invoices,
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  Future<Result<String>> downloadDocument({
    required String documentId,
    required String documentType,
  }) async {
    final access = _accessGuard(state.activeRole);
    if (access is FailureResult<void>) {
      state = state.copyWith(errorMessage: access.error.message);
      return FailureResult<String>(access.error);
    }

    final repo = ref.read(ownerEarningsRepositoryProvider);
    final result = await repo.preparePdfDownload(
      documentId: documentId,
      documentType: documentType,
    );
    if (!ref.mounted) {
      return result;
    }
    return result.when(
      success: (message) {
        state = state.copyWith(feedbackMessage: message);
        return Success<String>(message);
      },
      failure: (failure) {
        state = state.copyWith(errorMessage: failure.message);
        return FailureResult<String>(failure);
      },
    );
  }
}

final ownerEarningsControllerProvider =
    NotifierProvider.autoDispose<OwnerEarningsController, OwnerEarningsState>(
      OwnerEarningsController.new,
    );
