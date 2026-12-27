import 'package:integration_test/integration_test.dart';

import '../test/features/v15_e2e_patrol_test.dart';

/// Điểm chạy Patrol V1.5 E2E chính thức cho thiết bị thật / Android Emulator / iOS Simulator:
/// `flutter test integration_test/v15_e2e_test.dart -d <device_id>`
///
/// Kịch bản dùng chung với `test/features/v15_e2e_patrol_test.dart` (chạy headless trên CI).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerV15PatrolE2eTests();
}
