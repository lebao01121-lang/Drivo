import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/domain/session_state.dart';
import '../data/consent_repository_impl.dart';
import '../domain/consent_entities.dart';

@immutable
final class ConsentFlowState {
  const ConsentFlowState({
    required this.selection,
    this.auditTrail = const <ConsentAuditEntry>[],
    this.isSaving = false,
    this.errorMessage,
  });

  final ConsentSelection selection;
  final List<ConsentAuditEntry> auditTrail;
  final bool isSaving;
  final String? errorMessage;

  ConsentFlowState copyWith({
    ConsentSelection? selection,
    List<ConsentAuditEntry>? auditTrail,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ConsentFlowState(
      selection: selection ?? this.selection,
      auditTrail: auditTrail ?? this.auditTrail,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class ConsentNotifier extends Notifier<ConsentFlowState> {
  @override
  ConsentFlowState build() {
    final current = ref.read(sessionProvider).consents;
    return ConsentFlowState(
      selection: ConsentSelection(
        basicContract: current.basicContractData,
        biometricAndId: current.biometricAndIdData,
        vehicleTelematics: current.vehicleTelematicsNotice,
        marketingPromotions: current.marketingPromotions,
        policyVersion: current.policyVersion,
      ),
    );
  }

  /// Bật/tắt độc lập từng mục đích xử lý dữ liệu (cấm gộp thành 1 nút).
  void setPurpose(ConsentPurpose purpose, bool granted) {
    state = state.copyWith(
      selection: state.selection.togglePurpose(purpose, granted),
      clearError: true,
    );
  }

  Future<bool> submitConsents() async {
    state = state.copyWith(isSaving: true, clearError: true);
    final useCase = SaveConsentUseCase(ref.read(consentRepositoryProvider));
    final result = await useCase.execute(state.selection);

    return result.when(
      success: (auditEntries) {
        ref
            .read(sessionProvider.notifier)
            .updateConsents(
              GranularConsentState(
                basicContractData: state.selection.basicContract,
                biometricAndIdData: state.selection.biometricAndId,
                vehicleTelematicsNotice: state.selection.vehicleTelematics,
                marketingPromotions: state.selection.marketingPromotions,
                policyVersion: state.selection.policyVersion,
                updatedAt: DateTime.now().toUtc(),
              ),
            );
        state = state.copyWith(
          isSaving: false,
          auditTrail: auditEntries,
          clearError: true,
        );
        return true;
      },
      failure: (failure) {
        state = state.copyWith(isSaving: false, errorMessage: failure.message);
        return false;
      },
    );
  }
}

final consentNotifierProvider =
    NotifierProvider.autoDispose<ConsentNotifier, ConsentFlowState>(
      ConsentNotifier.new,
    );
