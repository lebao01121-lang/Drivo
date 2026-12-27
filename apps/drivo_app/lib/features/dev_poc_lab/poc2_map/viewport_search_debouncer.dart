import 'dart:async';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:flutter/foundation.dart';

import 'map_adapter.dart';

/// Callback thực thi tìm kiếm theo khung nhìn bản đồ (hỗ trợ hủy bằng `CancelToken`).
typedef ViewportSearchExecutor = Future<int> Function(
  MapCameraViewport viewport,
  CancelToken cancelToken,
);

/// Bộ điều phối debounce `onCameraIdle` (mặc định 350ms) kết hợp Dio `CancelToken`
/// để hủy ngay các request tìm xe thuộc khung nhìn cũ khi người dùng tiếp tục kéo/zoom.
final class ViewportSearchDebouncer {
  ViewportSearchDebouncer({
    required this.executor,
    this.debounceDuration = const Duration(milliseconds: 350),
    this.onStateChanged,
  });

  final ViewportSearchExecutor executor;
  final Duration debounceDuration;
  final VoidCallback? onStateChanged;

  Timer? _debounceTimer;
  CancelToken? _activeCancelToken;

  int _cameraIdleEvents = 0;
  int _dispatchedRequests = 0;
  int _cancelledRequests = 0;
  int _completedRequests = 0;
  int _lastResultCount = 0;
  bool _isLoading = false;

  int get cameraIdleEvents => _cameraIdleEvents;
  int get dispatchedRequests => _dispatchedRequests;
  int get cancelledRequests => _cancelledRequests;
  int get completedRequests => _completedRequests;
  int get lastResultCount => _lastResultCount;
  bool get isLoading => _isLoading;

  /// Gọi mỗi khi camera ngừng di chuyển (`onCameraIdle`).
  void onCameraIdle(MapCameraViewport viewport) {
    _cameraIdleEvents++;
    _debounceTimer?.cancel();

    // Hủy ngay request cũ nếu đang bay để tránh ghi đè dữ liệu khung nhìn mới.
    if (_activeCancelToken != null && !_activeCancelToken!.isCancelled) {
      _activeCancelToken!.cancel('Khung nhìn bản đồ đã thay đổi');
      _cancelledRequests++;
      _isLoading = false;
      onStateChanged?.call();
    }

    _debounceTimer = Timer(debounceDuration, () {
      unawaited(_dispatch(viewport));
    });
  }

  Future<void> _dispatch(MapCameraViewport viewport) async {
    final token = CancelToken();
    _activeCancelToken = token;
    _dispatchedRequests++;
    _isLoading = true;
    onStateChanged?.call();

    try {
      final count = await executor(viewport, token);
      if (!token.isCancelled) {
        _completedRequests++;
        _lastResultCount = count;
      }
    } catch (_) {
      // Lỗi hủy request (DioExceptionType.cancel) hoặc offline được bỏ qua sạch sẽ.
    } finally {
      if (identical(_activeCancelToken, token)) {
        _activeCancelToken = null;
        _isLoading = false;
        onStateChanged?.call();
      }
    }
  }

  void dispose() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    if (_activeCancelToken != null && !_activeCancelToken!.isCancelled) {
      _activeCancelToken!.cancel('Disposed');
    }
    _activeCancelToken = null;
  }
}
