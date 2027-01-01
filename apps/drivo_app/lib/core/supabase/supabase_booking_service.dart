import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

/// Bản ghi đơn đặt xe dùng chung giữa Khách thuê và Chủ xe qua `public.bookings` trên Supabase.
@immutable
final class RemoteBookingRecord {
  const RemoteBookingRecord({
    required this.id,
    required this.bookingCode,
    required this.renterId,
    required this.renterName,
    required this.renterPhone,
    required this.ownerId,
    required this.vehicleId,
    required this.vehicleName,
    required this.vehiclePlate,
    required this.pickupLabel,
    required this.startTimeUtc,
    required this.endTimeUtc,
    required this.days,
    required this.totalVnd,
    required this.status,
    required this.notes,
    required this.rejectionReason,
    required this.createdAtUtc,
  });

  factory RemoteBookingRecord.fromJson(Map<String, Object?> json) {
    DateTime parseTime(Object? raw, DateTime fallback) {
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw)?.toUtc() ?? fallback;
      }
      return fallback;
    }

    final now = DateTime.now().toUtc();
    return RemoteBookingRecord(
      id: (json['id'] ?? '').toString(),
      bookingCode: (json['booking_code'] ?? '').toString(),
      renterId: (json['renter_id'] ?? '').toString(),
      renterName: (json['renter_name'] ?? 'Khách thuê Drivo').toString(),
      renterPhone: (json['renter_phone'] ?? '').toString(),
      ownerId: json['owner_id']?.toString(),
      vehicleId: (json['vehicle_id'] ?? '').toString(),
      vehicleName: (json['vehicle_name'] ?? 'Xe tự lái Drivo').toString(),
      vehiclePlate: (json['vehicle_plate'] ?? '').toString(),
      pickupLabel: (json['pickup_label'] ?? '').toString(),
      startTimeUtc: parseTime(json['start_time'], now),
      endTimeUtc: parseTime(json['end_time'], now.add(const Duration(days: 1))),
      days: int.tryParse((json['days'] ?? 1).toString()) ?? 1,
      totalVnd: int.tryParse((json['total_vnd'] ?? 0).toString()) ?? 0,
      status: (json['status'] ?? 'PENDING_OWNER_APPROVAL').toString(),
      notes: (json['notes'] ?? '').toString(),
      rejectionReason: (json['rejection_reason'] ?? '').toString(),
      createdAtUtc: parseTime(json['created_at'], now),
    );
  }

  final String id;
  final String bookingCode;
  final String renterId;
  final String renterName;
  final String renterPhone;
  final String? ownerId;
  final String vehicleId;
  final String vehicleName;
  final String vehiclePlate;
  final String pickupLabel;
  final DateTime startTimeUtc;
  final DateTime endTimeUtc;
  final int days;
  final int totalVnd;
  final String status;
  final String notes;
  final String rejectionReason;
  final DateTime createdAtUtc;
}

/// Dịch vụ đồng bộ đơn đặt xe theo thời gian thực qua Supabase Database & Realtime.
final class SupabaseBookingService {
  const SupabaseBookingService();

  SupabaseClient? get _client => SupabaseRuntime.clientOrNull;

  bool get isAvailable => _client != null && _client!.auth.currentUser != null;

  String? get currentUserId => _client?.auth.currentUser?.id;

  Future<RemoteBookingRecord?> createBooking({
    required String bookingCode,
    required String renterName,
    required String renterPhone,
    required String vehicleId,
    required String vehicleName,
    required String vehiclePlate,
    required String pickupLabel,
    required DateTime startTimeUtc,
    required DateTime endTimeUtc,
    required int days,
    required int totalVnd,
    String notes = '',
  }) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return null;
    }

    try {
      final row = await client
          .from('bookings')
          .insert(<String, Object?>{
            'booking_code': bookingCode,
            'renter_id': user.id,
            'renter_name': renterName.trim().isNotEmpty
                ? renterName.trim()
                : (user.email?.split('@').first ?? 'Khách thuê Drivo'),
            'renter_phone': renterPhone.trim(),
            'owner_id': null,
            'vehicle_id': vehicleId,
            'vehicle_name': vehicleName,
            'vehicle_plate': vehiclePlate,
            'pickup_label': pickupLabel,
            'start_time': startTimeUtc.toIso8601String(),
            'end_time': endTimeUtc.toIso8601String(),
            'days': days < 1 ? 1 : days,
            'total_vnd': totalVnd < 0 ? 0 : totalVnd,
            'status': 'PENDING_OWNER_APPROVAL',
            'notes': notes,
          })
          .select()
          .single();
      return RemoteBookingRecord.fromJson(row);
    } catch (err) {
      if (kDebugMode) {
        debugPrint('[SupabaseBookingService] createBooking error: $err');
      }
      return null;
    }
  }

  Future<List<RemoteBookingRecord>> fetchRenterBookings() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const <RemoteBookingRecord>[];
    }
    try {
      final rows = await client
          .from('bookings')
          .select()
          .eq('renter_id', user.id)
          .order('created_at', ascending: false);
      return rows
          .map(
            (row) =>
                RemoteBookingRecord.fromJson(Map<String, Object?>.from(row)),
          )
          .toList(growable: false);
    } catch (err) {
      if (kDebugMode) {
        debugPrint('[SupabaseBookingService] fetchRenterBookings error: $err');
      }
      return const <RemoteBookingRecord>[];
    }
  }

  Future<List<RemoteBookingRecord>> fetchOwnerBookings() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const <RemoteBookingRecord>[];
    }
    try {
      final rows = await client
          .from('bookings')
          .select()
          .order('created_at', ascending: false);
      return rows
          .map(
            (row) =>
                RemoteBookingRecord.fromJson(Map<String, Object?>.from(row)),
          )
          .toList(growable: false);
    } catch (err) {
      if (kDebugMode) {
        debugPrint('[SupabaseBookingService] fetchOwnerBookings error: $err');
      }
      return const <RemoteBookingRecord>[];
    }
  }

  Future<bool> updateBookingDecision({
    required String bookingCodeOrId,
    required String status,
    String rejectionReason = '',
    bool assignOwner = false,
  }) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return false;
    }
    try {
      final payload = <String, Object?>{
        'status': status,
        'rejection_reason': rejectionReason,
        if (assignOwner) 'owner_id': user.id,
      };
      final isUuid = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(bookingCodeOrId);

      if (isUuid) {
        await client.from('bookings').update(payload).eq('id', bookingCodeOrId);
      } else {
        await client
            .from('bookings')
            .update(payload)
            .eq('booking_code', bookingCodeOrId);
      }
      return true;
    } catch (err) {
      if (kDebugMode) {
        debugPrint('[SupabaseBookingService] updateDecision error: $err');
      }
      return false;
    }
  }

  /// Lắng nghe thay đổi bảng `public.bookings` theo thời gian thực qua Supabase Realtime.
  Stream<List<RemoteBookingRecord>> watchBookings() {
    final client = _client;
    if (client == null || client.auth.currentUser == null) {
      return const Stream<List<RemoteBookingRecord>>.empty();
    }
    try {
      return client
          .from('bookings')
          .stream(primaryKey: const <String>['id'])
          .order('created_at', ascending: false)
          .map(
            (rows) => rows
                .map(
                  (row) => RemoteBookingRecord.fromJson(
                    Map<String, Object?>.from(row),
                  ),
                )
                .toList(growable: false),
          );
    } catch (_) {
      return const Stream<List<RemoteBookingRecord>>.empty();
    }
  }
}

final supabaseBookingServiceProvider = Provider<SupabaseBookingService>(
  (ref) => const SupabaseBookingService(),
);
