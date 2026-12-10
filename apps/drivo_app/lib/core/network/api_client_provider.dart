import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/env/app_env.dart';

/// Cấu hình API gốc đọc từ `appEnvProvider` (được nối vào `dio` ở Sprint 1).
final apiConfigProvider = Provider<DrivoApiConfig>((ref) {
  final env = ref.watch(appEnvProvider);
  return DrivoApiConfig.fromEnv(env);
});
