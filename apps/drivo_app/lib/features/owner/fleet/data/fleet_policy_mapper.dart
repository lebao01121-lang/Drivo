import 'dart:convert';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';

import '../../../../core/config/system_config_provider.dart';
import '../domain/fleet_entities.dart';

/// Chuyển đổi tham số động từ Backend `GET /v1/system-configs` thành [FleetPolicyConfig].
final class FleetPolicyMapper {
  const FleetPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-fleet-fallback-v1",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "fleet.doc_expiry_alert_day_early": 30,
    "fleet.doc_expiry_alert_day_warning": 15,
    "fleet.doc_expiry_alert_day_urgent": 7,
    "delivery.max_radius_km": 20,
    "delivery.fee_per_km_cap_vnd": 20000,
    "fleet.maintenance_reminder_days": 14,
    "fleet.maintenance_reminder_km_buffer": 500,
    "fleet.min_car_seats": 4,
    "fleet.max_car_seats": 8
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  FleetPolicyConfig fromSystemConfig(SystemConfigState state) {
    final dto = state.dto;

    int readInt(List<String> keys) =>
        dto.readInt(keys) ?? _fallbackDto.readInt(keys) ?? 0;

    final early = readInt(const <String>['fleet.doc_expiry_alert_day_early']);
    final warning = readInt(const <String>[
      'fleet.doc_expiry_alert_day_warning',
    ]);
    final urgent = readInt(const <String>['fleet.doc_expiry_alert_day_urgent']);

    return FleetPolicyConfig(
      expiryAlertThresholdsDays: <int>[early, warning, urgent],
      maxDeliveryRadiusKm: readInt(const <String>[
        'delivery.max_radius_km',
        'fleet.max_delivery_radius_km',
      ]),
      maxDeliveryFeePerKm: Money.vnd(
        readInt(const <String>[
          'delivery.fee_per_km_cap_vnd',
          'surcharge.delivery_fee_per_km_cap_vnd',
        ]),
      ),
      maintenanceReminderDays: readInt(const <String>[
        'fleet.maintenance_reminder_days',
      ]),
      maintenanceReminderKmBuffer: readInt(const <String>[
        'fleet.maintenance_reminder_km_buffer',
      ]),
      minCarSeats: readInt(const <String>['fleet.min_car_seats']),
      maxCarSeats: readInt(const <String>['fleet.max_car_seats']),
    );
  }
}
