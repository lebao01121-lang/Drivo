import 'package:integration_test/integration_test.dart';

import '../test/features/v20_e2e_patrol_test.dart';

/// Điểm chạy Patrol V2.0 E2E chính thức cho thiết bị thật / Android Emulator / iOS Simulator:
/// `flutter test integration_test/v20_e2e_test.dart -d <device_id>`
///
/// Kịch bản dùng chung với `test/features/v20_e2e_patrol_test.dart` (chạy headless trên CI).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerV20PatrolE2eTests();
}
