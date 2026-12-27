import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'drivo_local_database.dart';

/// Kho tổng hợp thực hiện đồng thời cả 3 giao diện offline (`drift`):
/// nháp bàn giao/upload, lịch xe chủ xe và hàng đợi outbox chat.
final _unifiedDriftStoreProvider = Provider<_LazyUnifiedDriftStore>((ref) {
  final store = _LazyUnifiedDriftStore();
  ref.onDispose(store.closeStore);
  return store;
});

/// Provider kho nháp bàn giao 16+ điểm & hàng đợi upload (`drift`).
final handoverLocalStoreProvider = Provider<HandoverLocalStore>(
  (ref) => ref.watch(_unifiedDriftStoreProvider),
);

/// Provider kho lịch bận/trống offline cho Mini-SaaS Chủ xe (`drift`).
final calendarLocalStoreProvider = Provider<CalendarLocalStore>(
  (ref) => ref.watch(_unifiedDriftStoreProvider),
);

/// Provider kho outbox tin nhắn chat offline (`drift`).
final chatOutboxStoreProvider = Provider<ChatOutboxStore>(
  (ref) => ref.watch(_unifiedDriftStoreProvider),
);

/// Provider kho gói trả xe Offline dưới tầng hầm (`drift`).
final offlineBasementReturnStoreProvider = Provider<OfflineBasementReturnStore>(
  (ref) => ref.watch(_unifiedDriftStoreProvider),
);

final class _LazyUnifiedDriftStore
    implements
        HandoverLocalStore,
        CalendarLocalStore,
        ChatOutboxStore,
        OfflineBasementReturnStore {
  Object? _delegate;
  Future<Object>? _opening;

  Future<Object> _ensureOpen() async {
    final existing = _delegate;
    if (existing != null) {
      return existing;
    }
    final inFlight = _opening;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _openBestAvailable();
    _opening = future;
    final opened = await future;
    _delegate = opened;
    _opening = null;
    return opened;
  }

  Future<Object> _openBestAvailable() async {
    try {
      final db = await DrivoLocalDatabase.openDefault();
      await db.listDrafts('_health_check');
      return db;
    } on MissingPluginException {
      return _openInMemoryFallback();
    } catch (_) {
      return _openInMemoryFallback();
    }
  }

  Future<Object> _openInMemoryFallback() async {
    try {
      final memDb = DrivoLocalDatabase.inMemory();
      await memDb.listDrafts('_health_check');
      return memDb;
    } catch (_) {
      return InMemoryHandoverLocalStore();
    }
  }

  Future<HandoverLocalStore> _handover() async =>
      (await _ensureOpen()) as HandoverLocalStore;
  Future<CalendarLocalStore> _calendar() async =>
      (await _ensureOpen()) as CalendarLocalStore;
  Future<ChatOutboxStore> _chat() async =>
      (await _ensureOpen()) as ChatOutboxStore;
  Future<OfflineBasementReturnStore> _offlineReturn() async =>
      (await _ensureOpen()) as OfflineBasementReturnStore;

  @override
  Future<void> upsertDraft(HandoverDraftRecord draft) async =>
      (await _handover()).upsertDraft(draft);

  @override
  Future<List<HandoverDraftRecord>> listDrafts(String bookingId) async =>
      (await _handover()).listDrafts(bookingId);

  @override
  Future<void> markDraftUploadStatus({
    required String draftId,
    required EvidenceUploadStatus status,
    String? remoteMediaId,
    int? retryCount,
  }) async => (await _handover()).markDraftUploadStatus(
    draftId: draftId,
    status: status,
    remoteMediaId: remoteMediaId,
    retryCount: retryCount,
  );

  @override
  Future<void> upsertUploadTask(UploadQueueRecord task) async =>
      (await _handover()).upsertUploadTask(task);

  @override
  Future<List<UploadQueueRecord>> listUploadQueue(String bookingId) async =>
      (await _handover()).listUploadQueue(bookingId);

  @override
  Future<void> updateUploadTask({
    required String taskId,
    required EvidenceUploadStatus status,
    double? progress,
    int? retryCount,
    String? presignedUrl,
    String? lastError,
  }) async => (await _handover()).updateUploadTask(
    taskId: taskId,
    status: status,
    progress: progress,
    retryCount: retryCount,
    presignedUrl: presignedUrl,
    lastError: lastError,
  );

  @override
  Future<void> upsertCalendarBlock(CalendarBlockCacheRecord record) async =>
      (await _calendar()).upsertCalendarBlock(record);

  @override
  Future<List<CalendarBlockCacheRecord>> listCalendarBlocks(
    String vehicleId,
  ) async => (await _calendar()).listCalendarBlocks(vehicleId);

  @override
  Future<void> deleteCalendarBlock(String blockId) async =>
      (await _calendar()).deleteCalendarBlock(blockId);

  @override
  Future<void> enqueueChatOutbox(ChatOutboxRecord record) async =>
      (await _chat()).enqueueChatOutbox(record);

  @override
  Future<List<ChatOutboxRecord>> listChatOutbox({
    required String bookingId,
    required String activeRole,
  }) async => (await _chat()).listChatOutbox(
    bookingId: bookingId,
    activeRole: activeRole,
  );

  @override
  Future<void> markChatOutboxStatus({
    required String messageId,
    required String status,
    String? moderationReason,
  }) async => (await _chat()).markChatOutboxStatus(
    messageId: messageId,
    status: status,
    moderationReason: moderationReason,
  );

  @override
  Future<void> upsertOfflineReturn(OfflineBasementReturnRecord record) async =>
      (await _offlineReturn()).upsertOfflineReturn(record);

  @override
  Future<List<OfflineBasementReturnRecord>> listOfflineReturns(
    String bookingId,
  ) async => (await _offlineReturn()).listOfflineReturns(bookingId);

  @override
  Future<void> markOfflineReturnSynced({
    required String id,
    required DateTime wormSyncedAtUtc,
  }) async => (await _offlineReturn()).markOfflineReturnSynced(
    id: id,
    wormSyncedAtUtc: wormSyncedAtUtc,
  );

  @override
  Future<void> closeStore() async {
    final existing = _delegate;
    _delegate = null;
    if (existing is HandoverLocalStore) {
      await existing.closeStore();
    }
  }
}
