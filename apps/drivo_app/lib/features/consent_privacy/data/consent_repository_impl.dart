import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client_provider.dart';
import '../domain/consent_entities.dart';

final class ConsentRepositoryImpl implements ConsentRepository {
  ConsentRepositoryImpl({required this.apiClient});

  static const Uuid _uuid = Uuid();

  final DrivoApiClient apiClient;
  final List<ConsentAuditEntry> _localAuditTrail = <ConsentAuditEntry>[];

  @override
  Future<Result<List<ConsentAuditEntry>>> saveConsentSelection(
    ConsentSelection selection,
  ) async {
    final entries = <ConsentUpdateEntryDto>[
      ConsentUpdateEntryDto(
        category: ConsentCategoryDto.basic,
        granted: selection.basicContract,
        policyVersion: selection.policyVersion,
      ),
      ConsentUpdateEntryDto(
        category: ConsentCategoryDto.biometric,
        granted: selection.biometricAndId,
        policyVersion: selection.policyVersion,
      ),
      ConsentUpdateEntryDto(
        category: ConsentCategoryDto.location,
        granted: selection.vehicleTelematics,
        policyVersion: selection.policyVersion,
      ),
      ConsentUpdateEntryDto(
        category: ConsentCategoryDto.marketing,
        granted: selection.marketingPromotions,
        policyVersion: selection.policyVersion,
      ),
    ];

    await apiClient.updateMyConsents(entries);
    final now = DateTime.now().toUtc();
    final appended = <ConsentAuditEntry>[
      ConsentAuditEntry(
        auditId: 'aud_${_uuid.v4().substring(0, 8)}',
        purpose: ConsentPurpose.basicContract,
        granted: selection.basicContract,
        policyVersion: selection.policyVersion,
        changedAtUtc: now,
      ),
      ConsentAuditEntry(
        auditId: 'aud_${_uuid.v4().substring(0, 8)}',
        purpose: ConsentPurpose.biometricAndId,
        granted: selection.biometricAndId,
        policyVersion: selection.policyVersion,
        changedAtUtc: now,
      ),
      ConsentAuditEntry(
        auditId: 'aud_${_uuid.v4().substring(0, 8)}',
        purpose: ConsentPurpose.vehicleTelematics,
        granted: selection.vehicleTelematics,
        policyVersion: selection.policyVersion,
        changedAtUtc: now,
      ),
      ConsentAuditEntry(
        auditId: 'aud_${_uuid.v4().substring(0, 8)}',
        purpose: ConsentPurpose.marketingPromotions,
        granted: selection.marketingPromotions,
        policyVersion: selection.policyVersion,
        changedAtUtc: now,
      ),
    ];
    _localAuditTrail.addAll(appended);

    final remoteAudit = await fetchConsentAudit();
    return remoteAudit.when(
      success: (items) => Success<List<ConsentAuditEntry>>(
        items.isNotEmpty
            ? items
            : List<ConsentAuditEntry>.unmodifiable(_localAuditTrail),
      ),
      failure: (_) => Success<List<ConsentAuditEntry>>(
        List<ConsentAuditEntry>.unmodifiable(_localAuditTrail),
      ),
    );
  }

  @override
  Future<Result<List<ConsentAuditEntry>>> fetchConsentAudit() async {
    final res = await apiClient.getConsentAudit();
    return res.when(
      success: (dtos) {
        final mapped = dtos
            .map(
              (dto) => ConsentAuditEntry(
                auditId: dto.auditId,
                purpose: _fromCategory(dto.category),
                previousGranted: dto.previousGranted,
                granted: dto.newGranted,
                policyVersion: dto.policyVersion,
                changedAtUtc: dto.changedAt,
              ),
            )
            .toList(growable: false);
        return Success<List<ConsentAuditEntry>>(mapped);
      },
      failure: (_) => Success<List<ConsentAuditEntry>>(
        List<ConsentAuditEntry>.unmodifiable(_localAuditTrail),
      ),
    );
  }

  ConsentPurpose _fromCategory(ConsentCategoryDto category) {
    return switch (category) {
      ConsentCategoryDto.basic => ConsentPurpose.basicContract,
      ConsentCategoryDto.biometric => ConsentPurpose.biometricAndId,
      ConsentCategoryDto.location => ConsentPurpose.vehicleTelematics,
      ConsentCategoryDto.marketing => ConsentPurpose.marketingPromotions,
      ConsentCategoryDto.scoring => ConsentPurpose.basicContract,
    };
  }
}

final consentRepositoryProvider = Provider<ConsentRepository>((ref) {
  return ConsentRepositoryImpl(apiClient: ref.watch(drivoApiClientProvider));
});
