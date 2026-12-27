import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Trạng thái tải lên của bằng chứng bàn giao trong hàng đợi nền offline.
enum EvidenceUploadStatus {
  queuedOffline('QUEUED_OFFLINE'),
  uploading('UPLOADING'),
  pausedOffline('PAUSED_OFFLINE'),
  uploadedWorm('UPLOADED_WORM'),
  failed('FAILED');

  const EvidenceUploadStatus(this.dbValue);

  final String dbValue;

  static EvidenceUploadStatus fromDbValue(String raw) {
    for (final status in EvidenceUploadStatus.values) {
      if (status.dbValue == raw) {
        return status;
      }
    }
    return EvidenceUploadStatus.queuedOffline;
  }
}

/// Bản ghi nháp ảnh/video bàn giao 16+ điểm lưu cục bộ trong SQLite (`drift`).
@immutable
final class HandoverDraftRecord {
  const HandoverDraftRecord({
    required this.id,
    required this.bookingId,
    required this.checkpointCode,
    required this.localFilePath,
    required this.sha256Hash,
    required this.capturedAtUtc,
    required this.serverAdjustedUtc,
    required this.isMockedGps,
    required this.watermarkDurationMs,
    required this.imageWidth,
    required this.imageHeight,
    required this.fileSizeBytes,
    required this.uploadStatus,
    this.latitude,
    this.longitude,
    this.remoteMediaId,
    this.retryCount = 0,
  });

  final String id;
  final String bookingId;
  final String checkpointCode;
  final String localFilePath;
  final String sha256Hash;
  final DateTime capturedAtUtc;
  final DateTime serverAdjustedUtc;
  final double? latitude;
  final double? longitude;
  final bool isMockedGps;
  final int watermarkDurationMs;
  final int imageWidth;
  final int imageHeight;
  final int fileSizeBytes;
  final EvidenceUploadStatus uploadStatus;
  final String? remoteMediaId;
  final int retryCount;

  HandoverDraftRecord copyWith({
    EvidenceUploadStatus? uploadStatus,
    String? remoteMediaId,
    int? retryCount,
  }) {
    return HandoverDraftRecord(
      id: id,
      bookingId: bookingId,
      checkpointCode: checkpointCode,
      localFilePath: localFilePath,
      sha256Hash: sha256Hash,
      capturedAtUtc: capturedAtUtc,
      serverAdjustedUtc: serverAdjustedUtc,
      latitude: latitude,
      longitude: longitude,
      isMockedGps: isMockedGps,
      watermarkDurationMs: watermarkDurationMs,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      fileSizeBytes: fileSizeBytes,
      uploadStatus: uploadStatus ?? this.uploadStatus,
      remoteMediaId: remoteMediaId ?? this.remoteMediaId,
      retryCount: retryCount ?? this.retryCount,
    );
  }
}

/// Mục hàng đợi upload nền resumable (lưu bền vững trong `drift` khi mất sóng tầng hầm).
@immutable
final class UploadQueueRecord {
  const UploadQueueRecord({
    required this.taskId,
    required this.draftId,
    required this.bookingId,
    required this.checkpointCode,
    required this.localFilePath,
    required this.sha256Hash,
    required this.status,
    required this.progress,
    required this.retryCount,
    required this.createdAtUtc,
    this.presignedUrl,
    this.lastError,
  });

  final String taskId;
  final String draftId;
  final String bookingId;
  final String checkpointCode;
  final String localFilePath;
  final String sha256Hash;
  final EvidenceUploadStatus status;
  final double progress;
  final int retryCount;
  final DateTime createdAtUtc;
  final String? presignedUrl;
  final String? lastError;

  UploadQueueRecord copyWith({
    EvidenceUploadStatus? status,
    double? progress,
    int? retryCount,
    String? presignedUrl,
    String? lastError,
  }) {
    return UploadQueueRecord(
      taskId: taskId,
      draftId: draftId,
      bookingId: bookingId,
      checkpointCode: checkpointCode,
      localFilePath: localFilePath,
      sha256Hash: sha256Hash,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      retryCount: retryCount ?? this.retryCount,
      createdAtUtc: createdAtUtc,
      presignedUrl: presignedUrl ?? this.presignedUrl,
      lastError: lastError ?? this.lastError,
    );
  }
}

/// Giao diện lưu trữ nháp bàn giao & hàng đợi upload (triển khai thật bằng `drift` SQLite,
/// có fallback bộ nhớ khi môi trường test thiếu thư viện động sqlite3).
abstract interface class HandoverLocalStore {
  Future<void> upsertDraft(HandoverDraftRecord draft);
  Future<List<HandoverDraftRecord>> listDrafts(String bookingId);
  Future<void> markDraftUploadStatus({
    required String draftId,
    required EvidenceUploadStatus status,
    String? remoteMediaId,
    int? retryCount,
  });
  Future<void> upsertUploadTask(UploadQueueRecord task);
  Future<List<UploadQueueRecord>> listUploadQueue(String bookingId);
  Future<void> updateUploadTask({
    required String taskId,
    required EvidenceUploadStatus status,
    double? progress,
    int? retryCount,
    String? presignedUrl,
    String? lastError,
  });
  Future<void> closeStore();
}

/// Bản ghi lịch khóa ngoài sàn lưu cục bộ trong `drift` phục vụ Mini-SaaS offline (`@flutter-owner`).
@immutable
final class CalendarBlockCacheRecord {
  const CalendarBlockCacheRecord({
    required this.id,
    required this.vehicleId,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.reason,
    required this.synced,
    this.note,
  });

  final String id;
  final String vehicleId;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final String reason;
  final bool synced;
  final String? note;
}

/// Bản ghi tin nhắn hàng đợi offline (outbox) trong `drift` có tách khóa theo `activeRole` (`@flutter-trip`).
@immutable
final class ChatOutboxRecord {
  const ChatOutboxRecord({
    required this.id,
    required this.bookingId,
    required this.activeRole,
    required this.messageType,
    required this.content,
    required this.status,
    required this.createdAtUtc,
    this.moderationReason,
  });

  final String id;
  final String bookingId;
  final String activeRole;
  final String messageType;
  final String content;
  final String status;
  final DateTime createdAtUtc;
  final String? moderationReason;
}

/// Giao diện kho lịch xe offline (`drift`).
abstract interface class CalendarLocalStore {
  Future<void> upsertCalendarBlock(CalendarBlockCacheRecord record);
  Future<List<CalendarBlockCacheRecord>> listCalendarBlocks(String vehicleId);
  Future<void> deleteCalendarBlock(String blockId);
}

/// Giao diện kho tin nhắn outbox offline (`drift`).
abstract interface class ChatOutboxStore {
  Future<void> enqueueChatOutbox(ChatOutboxRecord record);
  Future<List<ChatOutboxRecord>> listChatOutbox({
    required String bookingId,
    required String activeRole,
  });
  Future<void> markChatOutboxStatus({
    required String messageId,
    required String status,
    String? moderationReason,
  });
}

/// Bản ghi gói trả xe Offline dưới tầng hầm đã ký khóa phần cứng (V2.0 WS 1) lưu bền vững trong `drift`.
@immutable
final class OfflineBasementReturnRecord {
  const OfflineBasementReturnRecord({
    required this.id,
    required this.bookingId,
    required this.vehicleId,
    required this.iotBoxId,
    required this.capturedPointCount,
    required this.odoKm,
    required this.payloadSha256,
    required this.monotonicTimestampMs,
    required this.hardwareSignatureBase64,
    required this.devicePublicKeyPem,
    required this.boxAckSignatureBase64,
    required this.doorsLockedConfirmed,
    required this.syncStatus,
    required this.createdAtUtc,
    this.evSocPercent,
    this.fuelLevelPercent,
    this.photoMediaIdsCsv = '',
    this.wormSyncedAtUtc,
  });

  final String id;
  final String bookingId;
  final String vehicleId;
  final String iotBoxId;
  final int capturedPointCount;
  final int odoKm;
  final double? evSocPercent;
  final int? fuelLevelPercent;
  final String photoMediaIdsCsv;
  final String payloadSha256;
  final int monotonicTimestampMs;
  final String hardwareSignatureBase64;
  final String devicePublicKeyPem;
  final String boxAckSignatureBase64;
  final bool doorsLockedConfirmed;
  final String syncStatus;
  final DateTime createdAtUtc;
  final DateTime? wormSyncedAtUtc;

  bool get isSyncedWorm => syncStatus == 'SYNCED_WORM';

  OfflineBasementReturnRecord copyWith({
    String? syncStatus,
    DateTime? wormSyncedAtUtc,
  }) {
    return OfflineBasementReturnRecord(
      id: id,
      bookingId: bookingId,
      vehicleId: vehicleId,
      iotBoxId: iotBoxId,
      capturedPointCount: capturedPointCount,
      odoKm: odoKm,
      evSocPercent: evSocPercent,
      fuelLevelPercent: fuelLevelPercent,
      photoMediaIdsCsv: photoMediaIdsCsv,
      payloadSha256: payloadSha256,
      monotonicTimestampMs: monotonicTimestampMs,
      hardwareSignatureBase64: hardwareSignatureBase64,
      devicePublicKeyPem: devicePublicKeyPem,
      boxAckSignatureBase64: boxAckSignatureBase64,
      doorsLockedConfirmed: doorsLockedConfirmed,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAtUtc: createdAtUtc,
      wormSyncedAtUtc: wormSyncedAtUtc ?? this.wormSyncedAtUtc,
    );
  }
}

/// Giao diện kho trả xe Offline dưới tầng hầm (`drift` SQLite -> đồng bộ WORM khi có mạng).
abstract interface class OfflineBasementReturnStore {
  Future<void> upsertOfflineReturn(OfflineBasementReturnRecord record);
  Future<List<OfflineBasementReturnRecord>> listOfflineReturns(
    String bookingId,
  );
  Future<void> markOfflineReturnSynced({
    required String id,
    required DateTime wormSyncedAtUtc,
  });
}

/// Cơ sở dữ liệu SQLite cục bộ dùng `drift` (`GeneratedDatabase`) để lưu nháp bàn giao
/// 16+ điểm, hàng đợi tải lên nền khi mất sóng ở tầng hầm, lịch xe offline, outbox chat và gói trả xe offline V2.0.
final class DrivoLocalDatabase extends GeneratedDatabase
    implements
        HandoverLocalStore,
        CalendarLocalStore,
        ChatOutboxStore,
        OfflineBasementReturnStore {
  DrivoLocalDatabase(super.e);

  factory DrivoLocalDatabase.inMemory() =>
      DrivoLocalDatabase(NativeDatabase.memory());

  static Future<DrivoLocalDatabase> openDefault() async {
    final dir = await getApplicationDocumentsDirectory();
    final dbFile = File(p.join(dir.path, 'drivo_offline_vault.sqlite3'));
    return DrivoLocalDatabase(NativeDatabase.createInBackground(dbFile));
  }

  @override
  int get schemaVersion => 3;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      const <TableInfo<Table, Object?>>[];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await customStatement(
        'CREATE TABLE IF NOT EXISTS handover_drafts ('
        'id TEXT PRIMARY KEY, '
        'booking_id TEXT NOT NULL, '
        'checkpoint_code TEXT NOT NULL, '
        'local_file_path TEXT NOT NULL, '
        'sha256_hash TEXT NOT NULL, '
        'captured_at_utc TEXT NOT NULL, '
        'server_adjusted_utc TEXT NOT NULL, '
        'latitude REAL, '
        'longitude REAL, '
        'is_mocked_gps INTEGER NOT NULL DEFAULT 0, '
        'watermark_duration_ms INTEGER NOT NULL DEFAULT 0, '
        'image_width INTEGER NOT NULL DEFAULT 0, '
        'image_height INTEGER NOT NULL DEFAULT 0, '
        'file_size_bytes INTEGER NOT NULL DEFAULT 0, '
        'upload_status TEXT NOT NULL, '
        'remote_media_id TEXT, '
        'retry_count INTEGER NOT NULL DEFAULT 0, '
        'updated_at_utc TEXT NOT NULL'
        ')',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_handover_drafts_booking '
        'ON handover_drafts (booking_id, checkpoint_code)',
      );
      await customStatement(
        'CREATE TABLE IF NOT EXISTS upload_queue_items ('
        'task_id TEXT PRIMARY KEY, '
        'draft_id TEXT NOT NULL, '
        'booking_id TEXT NOT NULL, '
        'checkpoint_code TEXT NOT NULL, '
        'local_file_path TEXT NOT NULL, '
        'sha256_hash TEXT NOT NULL, '
        'presigned_url TEXT, '
        'status TEXT NOT NULL, '
        'progress REAL NOT NULL DEFAULT 0.0, '
        'retry_count INTEGER NOT NULL DEFAULT 0, '
        'last_error TEXT, '
        'created_at_utc TEXT NOT NULL, '
        'updated_at_utc TEXT NOT NULL'
        ')',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_upload_queue_booking '
        'ON upload_queue_items (booking_id, status)',
      );
      await _createMvpTables();
      await _createV20Tables();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await _createMvpTables();
      }
      if (from < 3) {
        await _createV20Tables();
      }
    },
  );

  Future<void> _createV20Tables() async {
    await customStatement(
      'CREATE TABLE IF NOT EXISTS offline_basement_returns ('
      'id TEXT PRIMARY KEY, '
      'booking_id TEXT NOT NULL, '
      'vehicle_id TEXT NOT NULL, '
      'iot_box_id TEXT NOT NULL, '
      'captured_point_count INTEGER NOT NULL DEFAULT 16, '
      'odo_km INTEGER NOT NULL, '
      'ev_soc_percent REAL, '
      'fuel_level_percent INTEGER, '
      'photo_media_ids_csv TEXT NOT NULL, '
      'payload_sha256 TEXT NOT NULL, '
      'monotonic_timestamp_ms INTEGER NOT NULL, '
      'hardware_signature_base64 TEXT NOT NULL, '
      'device_public_key_pem TEXT NOT NULL, '
      'box_ack_signature_base64 TEXT NOT NULL, '
      'doors_locked_confirmed INTEGER NOT NULL DEFAULT 1, '
      'sync_status TEXT NOT NULL, '
      'created_at_utc TEXT NOT NULL, '
      'worm_synced_at_utc TEXT'
      ')',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_offline_returns_booking '
      'ON offline_basement_returns (booking_id, created_at_utc)',
    );
  }

  Future<void> _createMvpTables() async {
    await customStatement(
      'CREATE TABLE IF NOT EXISTS calendar_blocks_cache ('
      'id TEXT PRIMARY KEY, '
      'vehicle_id TEXT NOT NULL, '
      'start_at_utc TEXT NOT NULL, '
      'end_at_utc TEXT NOT NULL, '
      'reason TEXT NOT NULL, '
      'note TEXT, '
      'synced INTEGER NOT NULL DEFAULT 0, '
      'updated_at_utc TEXT NOT NULL'
      ')',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_calendar_blocks_vehicle '
      'ON calendar_blocks_cache (vehicle_id, start_at_utc)',
    );
    await customStatement(
      'CREATE TABLE IF NOT EXISTS chat_outbox_messages ('
      'id TEXT PRIMARY KEY, '
      'booking_id TEXT NOT NULL, '
      'active_role TEXT NOT NULL, '
      'message_type TEXT NOT NULL, '
      'content TEXT NOT NULL, '
      'status TEXT NOT NULL, '
      'moderation_reason TEXT, '
      'created_at_utc TEXT NOT NULL'
      ')',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_chat_outbox_booking_role '
      'ON chat_outbox_messages (booking_id, active_role, created_at_utc)',
    );
  }

  @override
  Future<void> upsertDraft(HandoverDraftRecord draft) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      'INSERT OR REPLACE INTO handover_drafts ('
      'id, booking_id, checkpoint_code, local_file_path, sha256_hash, '
      'captured_at_utc, server_adjusted_utc, latitude, longitude, is_mocked_gps, '
      'watermark_duration_ms, image_width, image_height, file_size_bytes, '
      'upload_status, remote_media_id, retry_count, updated_at_utc'
      ') VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[
        draft.id,
        draft.bookingId,
        draft.checkpointCode,
        draft.localFilePath,
        draft.sha256Hash,
        draft.capturedAtUtc.toUtc().toIso8601String(),
        draft.serverAdjustedUtc.toUtc().toIso8601String(),
        draft.latitude,
        draft.longitude,
        draft.isMockedGps ? 1 : 0,
        draft.watermarkDurationMs,
        draft.imageWidth,
        draft.imageHeight,
        draft.fileSizeBytes,
        draft.uploadStatus.dbValue,
        draft.remoteMediaId,
        draft.retryCount,
        nowIso,
      ],
    );
  }

  @override
  Future<List<HandoverDraftRecord>> listDrafts(String bookingId) async {
    final rows = await customSelect(
      'SELECT * FROM handover_drafts WHERE booking_id = ? '
      'ORDER BY captured_at_utc ASC',
      variables: <Variable<Object>>[Variable.withString(bookingId)],
    ).get();

    return rows
        .map(
          (row) => HandoverDraftRecord(
            id: row.read<String>('id'),
            bookingId: row.read<String>('booking_id'),
            checkpointCode: row.read<String>('checkpoint_code'),
            localFilePath: row.read<String>('local_file_path'),
            sha256Hash: row.read<String>('sha256_hash'),
            capturedAtUtc: DateTime.parse(row.read<String>('captured_at_utc')),
            serverAdjustedUtc: DateTime.parse(
              row.read<String>('server_adjusted_utc'),
            ),
            latitude: row.readNullable<double>('latitude'),
            longitude: row.readNullable<double>('longitude'),
            isMockedGps: row.read<int>('is_mocked_gps') == 1,
            watermarkDurationMs: row.read<int>('watermark_duration_ms'),
            imageWidth: row.read<int>('image_width'),
            imageHeight: row.read<int>('image_height'),
            fileSizeBytes: row.read<int>('file_size_bytes'),
            uploadStatus: EvidenceUploadStatus.fromDbValue(
              row.read<String>('upload_status'),
            ),
            remoteMediaId: row.readNullable<String>('remote_media_id'),
            retryCount: row.read<int>('retry_count'),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> markDraftUploadStatus({
    required String draftId,
    required EvidenceUploadStatus status,
    String? remoteMediaId,
    int? retryCount,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      'UPDATE handover_drafts '
      'SET upload_status = ?, '
      'remote_media_id = COALESCE(?, remote_media_id), '
      'retry_count = COALESCE(?, retry_count), '
      'updated_at_utc = ? '
      'WHERE id = ?',
      <Object?>[status.dbValue, remoteMediaId, retryCount, nowIso, draftId],
    );
  }

  @override
  Future<void> upsertUploadTask(UploadQueueRecord task) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      'INSERT OR REPLACE INTO upload_queue_items ('
      'task_id, draft_id, booking_id, checkpoint_code, local_file_path, '
      'sha256_hash, presigned_url, status, progress, retry_count, '
      'last_error, created_at_utc, updated_at_utc'
      ') VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[
        task.taskId,
        task.draftId,
        task.bookingId,
        task.checkpointCode,
        task.localFilePath,
        task.sha256Hash,
        task.presignedUrl,
        task.status.dbValue,
        task.progress,
        task.retryCount,
        task.lastError,
        task.createdAtUtc.toUtc().toIso8601String(),
        nowIso,
      ],
    );
  }

  @override
  Future<List<UploadQueueRecord>> listUploadQueue(String bookingId) async {
    final rows = await customSelect(
      'SELECT * FROM upload_queue_items WHERE booking_id = ? '
      'ORDER BY created_at_utc ASC',
      variables: <Variable<Object>>[Variable.withString(bookingId)],
    ).get();

    return rows
        .map(
          (row) => UploadQueueRecord(
            taskId: row.read<String>('task_id'),
            draftId: row.read<String>('draft_id'),
            bookingId: row.read<String>('booking_id'),
            checkpointCode: row.read<String>('checkpoint_code'),
            localFilePath: row.read<String>('local_file_path'),
            sha256Hash: row.read<String>('sha256_hash'),
            presignedUrl: row.readNullable<String>('presigned_url'),
            status: EvidenceUploadStatus.fromDbValue(
              row.read<String>('status'),
            ),
            progress: row.read<double>('progress'),
            retryCount: row.read<int>('retry_count'),
            lastError: row.readNullable<String>('last_error'),
            createdAtUtc: DateTime.parse(row.read<String>('created_at_utc')),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> updateUploadTask({
    required String taskId,
    required EvidenceUploadStatus status,
    double? progress,
    int? retryCount,
    String? presignedUrl,
    String? lastError,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      'UPDATE upload_queue_items '
      'SET status = ?, '
      'progress = COALESCE(?, progress), '
      'retry_count = COALESCE(?, retry_count), '
      'presigned_url = COALESCE(?, presigned_url), '
      'last_error = ?, '
      'updated_at_utc = ? '
      'WHERE task_id = ?',
      <Object?>[
        status.dbValue,
        progress,
        retryCount,
        presignedUrl,
        lastError,
        nowIso,
        taskId,
      ],
    );
  }

  @override
  Future<void> upsertCalendarBlock(CalendarBlockCacheRecord record) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      'INSERT OR REPLACE INTO calendar_blocks_cache ('
      'id, vehicle_id, start_at_utc, end_at_utc, reason, note, synced, updated_at_utc'
      ') VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[
        record.id,
        record.vehicleId,
        record.startAtUtc.toUtc().toIso8601String(),
        record.endAtUtc.toUtc().toIso8601String(),
        record.reason,
        record.note,
        record.synced ? 1 : 0,
        nowIso,
      ],
    );
  }

  @override
  Future<List<CalendarBlockCacheRecord>> listCalendarBlocks(
    String vehicleId,
  ) async {
    final rows = await customSelect(
      'SELECT * FROM calendar_blocks_cache WHERE vehicle_id = ? '
      'ORDER BY start_at_utc ASC',
      variables: <Variable<Object>>[Variable.withString(vehicleId)],
    ).get();

    return rows
        .map(
          (row) => CalendarBlockCacheRecord(
            id: row.read<String>('id'),
            vehicleId: row.read<String>('vehicle_id'),
            startAtUtc: DateTime.parse(row.read<String>('start_at_utc')),
            endAtUtc: DateTime.parse(row.read<String>('end_at_utc')),
            reason: row.read<String>('reason'),
            note: row.readNullable<String>('note'),
            synced: row.read<int>('synced') == 1,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> deleteCalendarBlock(String blockId) async {
    await customStatement(
      'DELETE FROM calendar_blocks_cache WHERE id = ?',
      <Object?>[blockId],
    );
  }

  @override
  Future<void> enqueueChatOutbox(ChatOutboxRecord record) async {
    await customStatement(
      'INSERT OR REPLACE INTO chat_outbox_messages ('
      'id, booking_id, active_role, message_type, content, status, moderation_reason, created_at_utc'
      ') VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[
        record.id,
        record.bookingId,
        record.activeRole,
        record.messageType,
        record.content,
        record.status,
        record.moderationReason,
        record.createdAtUtc.toUtc().toIso8601String(),
      ],
    );
  }

  @override
  Future<List<ChatOutboxRecord>> listChatOutbox({
    required String bookingId,
    required String activeRole,
  }) async {
    final rows = await customSelect(
      'SELECT * FROM chat_outbox_messages '
      'WHERE booking_id = ? AND active_role = ? '
      'ORDER BY created_at_utc ASC',
      variables: <Variable<Object>>[
        Variable.withString(bookingId),
        Variable.withString(activeRole),
      ],
    ).get();

    return rows
        .map(
          (row) => ChatOutboxRecord(
            id: row.read<String>('id'),
            bookingId: row.read<String>('booking_id'),
            activeRole: row.read<String>('active_role'),
            messageType: row.read<String>('message_type'),
            content: row.read<String>('content'),
            status: row.read<String>('status'),
            moderationReason: row.readNullable<String>('moderation_reason'),
            createdAtUtc: DateTime.parse(row.read<String>('created_at_utc')),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> markChatOutboxStatus({
    required String messageId,
    required String status,
    String? moderationReason,
  }) async {
    await customStatement(
      'UPDATE chat_outbox_messages '
      'SET status = ?, moderation_reason = COALESCE(?, moderation_reason) '
      'WHERE id = ?',
      <Object?>[status, moderationReason, messageId],
    );
  }

  @override
  Future<void> upsertOfflineReturn(OfflineBasementReturnRecord record) async {
    await customStatement(
      'INSERT OR REPLACE INTO offline_basement_returns ('
      'id, booking_id, vehicle_id, iot_box_id, captured_point_count, odo_km, '
      'ev_soc_percent, fuel_level_percent, photo_media_ids_csv, payload_sha256, '
      'monotonic_timestamp_ms, hardware_signature_base64, device_public_key_pem, '
      'box_ack_signature_base64, doors_locked_confirmed, sync_status, '
      'created_at_utc, worm_synced_at_utc'
      ') VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[
        record.id,
        record.bookingId,
        record.vehicleId,
        record.iotBoxId,
        record.capturedPointCount,
        record.odoKm,
        record.evSocPercent,
        record.fuelLevelPercent,
        record.photoMediaIdsCsv,
        record.payloadSha256,
        record.monotonicTimestampMs,
        record.hardwareSignatureBase64,
        record.devicePublicKeyPem,
        record.boxAckSignatureBase64,
        record.doorsLockedConfirmed ? 1 : 0,
        record.syncStatus,
        record.createdAtUtc.toUtc().toIso8601String(),
        record.wormSyncedAtUtc?.toUtc().toIso8601String(),
      ],
    );
  }

  @override
  Future<List<OfflineBasementReturnRecord>> listOfflineReturns(
    String bookingId,
  ) async {
    final rows = await customSelect(
      'SELECT * FROM offline_basement_returns WHERE booking_id = ? '
      'ORDER BY created_at_utc DESC',
      variables: <Variable<Object>>[Variable.withString(bookingId)],
    ).get();

    return rows
        .map(
          (row) => OfflineBasementReturnRecord(
            id: row.read<String>('id'),
            bookingId: row.read<String>('booking_id'),
            vehicleId: row.read<String>('vehicle_id'),
            iotBoxId: row.read<String>('iot_box_id'),
            capturedPointCount: row.read<int>('captured_point_count'),
            odoKm: row.read<int>('odo_km'),
            evSocPercent: row.readNullable<double>('ev_soc_percent'),
            fuelLevelPercent: row.readNullable<int>('fuel_level_percent'),
            photoMediaIdsCsv: row.read<String>('photo_media_ids_csv'),
            payloadSha256: row.read<String>('payload_sha256'),
            monotonicTimestampMs: row.read<int>('monotonic_timestamp_ms'),
            hardwareSignatureBase64: row.read<String>(
              'hardware_signature_base64',
            ),
            devicePublicKeyPem: row.read<String>('device_public_key_pem'),
            boxAckSignatureBase64: row.read<String>('box_ack_signature_base64'),
            doorsLockedConfirmed: row.read<int>('doors_locked_confirmed') == 1,
            syncStatus: row.read<String>('sync_status'),
            createdAtUtc: DateTime.parse(row.read<String>('created_at_utc')),
            wormSyncedAtUtc:
                row.readNullable<String>('worm_synced_at_utc') != null
                ? DateTime.parse(row.read<String>('worm_synced_at_utc'))
                : null,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> markOfflineReturnSynced({
    required String id,
    required DateTime wormSyncedAtUtc,
  }) async {
    await customStatement(
      'UPDATE offline_basement_returns '
      'SET sync_status = ?, worm_synced_at_utc = ? '
      'WHERE id = ?',
      <Object?>['SYNCED_WORM', wormSyncedAtUtc.toUtc().toIso8601String(), id],
    );
  }

  @override
  Future<void> closeStore() => close();
}

/// Triển khai lưu trữ trong bộ nhớ dùng dự phòng khi unit test không có sqlite3 native DLL.
final class InMemoryHandoverLocalStore
    implements
        HandoverLocalStore,
        CalendarLocalStore,
        ChatOutboxStore,
        OfflineBasementReturnStore {
  final Map<String, HandoverDraftRecord> _drafts =
      <String, HandoverDraftRecord>{};
  final Map<String, UploadQueueRecord> _tasks = <String, UploadQueueRecord>{};
  final Map<String, CalendarBlockCacheRecord> _calendarBlocks =
      <String, CalendarBlockCacheRecord>{};
  final Map<String, ChatOutboxRecord> _chatOutbox =
      <String, ChatOutboxRecord>{};
  final Map<String, OfflineBasementReturnRecord> _offlineReturns =
      <String, OfflineBasementReturnRecord>{};

  @override
  Future<void> upsertDraft(HandoverDraftRecord draft) async {
    _drafts[draft.id] = draft;
  }

  @override
  Future<List<HandoverDraftRecord>> listDrafts(String bookingId) async {
    final items = _drafts.values
        .where((item) => item.bookingId == bookingId)
        .toList();
    items.sort((a, b) => a.capturedAtUtc.compareTo(b.capturedAtUtc));
    return List<HandoverDraftRecord>.unmodifiable(items);
  }

  @override
  Future<void> markDraftUploadStatus({
    required String draftId,
    required EvidenceUploadStatus status,
    String? remoteMediaId,
    int? retryCount,
  }) async {
    final existing = _drafts[draftId];
    if (existing == null) {
      return;
    }
    _drafts[draftId] = existing.copyWith(
      uploadStatus: status,
      remoteMediaId: remoteMediaId,
      retryCount: retryCount,
    );
  }

  @override
  Future<void> upsertUploadTask(UploadQueueRecord task) async {
    _tasks[task.taskId] = task;
  }

  @override
  Future<List<UploadQueueRecord>> listUploadQueue(String bookingId) async {
    final items = _tasks.values
        .where((item) => item.bookingId == bookingId)
        .toList();
    items.sort((a, b) => a.createdAtUtc.compareTo(b.createdAtUtc));
    return List<UploadQueueRecord>.unmodifiable(items);
  }

  @override
  Future<void> updateUploadTask({
    required String taskId,
    required EvidenceUploadStatus status,
    double? progress,
    int? retryCount,
    String? presignedUrl,
    String? lastError,
  }) async {
    final existing = _tasks[taskId];
    if (existing == null) {
      return;
    }
    _tasks[taskId] = existing.copyWith(
      status: status,
      progress: progress,
      retryCount: retryCount,
      presignedUrl: presignedUrl,
      lastError: lastError,
    );
  }

  @override
  Future<void> upsertCalendarBlock(CalendarBlockCacheRecord record) async {
    _calendarBlocks[record.id] = record;
  }

  @override
  Future<List<CalendarBlockCacheRecord>> listCalendarBlocks(
    String vehicleId,
  ) async {
    final items = _calendarBlocks.values
        .where((item) => item.vehicleId == vehicleId)
        .toList();
    items.sort((a, b) => a.startAtUtc.compareTo(b.startAtUtc));
    return List<CalendarBlockCacheRecord>.unmodifiable(items);
  }

  @override
  Future<void> deleteCalendarBlock(String blockId) async {
    _calendarBlocks.remove(blockId);
  }

  @override
  Future<void> enqueueChatOutbox(ChatOutboxRecord record) async {
    _chatOutbox[record.id] = record;
  }

  @override
  Future<List<ChatOutboxRecord>> listChatOutbox({
    required String bookingId,
    required String activeRole,
  }) async {
    final items = _chatOutbox.values
        .where(
          (item) =>
              item.bookingId == bookingId && item.activeRole == activeRole,
        )
        .toList();
    items.sort((a, b) => a.createdAtUtc.compareTo(b.createdAtUtc));
    return List<ChatOutboxRecord>.unmodifiable(items);
  }

  @override
  Future<void> markChatOutboxStatus({
    required String messageId,
    required String status,
    String? moderationReason,
  }) async {
    final existing = _chatOutbox[messageId];
    if (existing == null) {
      return;
    }
    _chatOutbox[messageId] = ChatOutboxRecord(
      id: existing.id,
      bookingId: existing.bookingId,
      activeRole: existing.activeRole,
      messageType: existing.messageType,
      content: existing.content,
      status: status,
      moderationReason: moderationReason ?? existing.moderationReason,
      createdAtUtc: existing.createdAtUtc,
    );
  }

  @override
  Future<void> upsertOfflineReturn(OfflineBasementReturnRecord record) async {
    _offlineReturns[record.id] = record;
  }

  @override
  Future<List<OfflineBasementReturnRecord>> listOfflineReturns(
    String bookingId,
  ) async {
    final items = _offlineReturns.values
        .where((item) => item.bookingId == bookingId)
        .toList();
    items.sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
    return List<OfflineBasementReturnRecord>.unmodifiable(items);
  }

  @override
  Future<void> markOfflineReturnSynced({
    required String id,
    required DateTime wormSyncedAtUtc,
  }) async {
    final existing = _offlineReturns[id];
    if (existing == null) {
      return;
    }
    _offlineReturns[id] = existing.copyWith(
      syncStatus: 'SYNCED_WORM',
      wormSyncedAtUtc: wormSyncedAtUtc,
    );
  }

  @override
  Future<void> closeStore() async {}
}
