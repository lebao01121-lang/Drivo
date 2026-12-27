import 'dart:convert';

import 'package:drivo_api_client/drivo_api_client.dart';

import '../../../../core/config/system_config_provider.dart';
import '../domain/team_entities.dart';

/// Ánh xạ tham số động từ `SystemConfigState` sang [TeamPolicyConfig] (không hard-code).
final class TeamPolicyMapper {
  const TeamPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-team-v15-fallback",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "fleet.max_branches_per_org": 10,
    "fleet.staff_checkin_max_accuracy_meters": 150,
    "fleet.audit_log_retention_days": 365
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  TeamPolicyConfig fromSystemConfig(
    SystemConfigState state, {
    required bool hanoiExpansionEnabled,
  }) {
    final dto = state.dto;
    final maxBranches =
        dto.readInt(const <String>['fleet.max_branches_per_org']) ??
        _fallbackDto.readInt(const <String>['fleet.max_branches_per_org']) ??
        10;
    final maxAccuracy =
        dto.readDouble(const <String>[
          'fleet.staff_checkin_max_accuracy_meters',
        ]) ??
        _fallbackDto.readDouble(const <String>[
          'fleet.staff_checkin_max_accuracy_meters',
        ]) ??
        150.0;
    final retentionDays =
        dto.readInt(const <String>['fleet.audit_log_retention_days']) ??
        _fallbackDto.readInt(const <String>[
          'fleet.audit_log_retention_days',
        ]) ??
        365;

    return TeamPolicyConfig(
      maxBranchesPerOrg: maxBranches,
      maxGpsCheckInAccuracyMeters: maxAccuracy,
      auditLogRetentionDays: retentionDays,
      supportedCityCodes: hanoiExpansionEnabled
          ? const <String>['SGN', 'HAN']
          : const <String>['SGN'],
      allowMockedGpsCheckIn: false,
    );
  }
}
