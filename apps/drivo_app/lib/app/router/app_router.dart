import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/owner/dashboard/presentation/owner_dashboard_screen.dart';
import '../../features/renter/discovery/presentation/explore_screen.dart';
import '../../shared/domain/session_state.dart';
import '../../shared/widgets/module_placeholder_view.dart';
import 'owner_shell.dart';
import 'renter_shell.dart';

/// Cấu hình điều hướng Dual-Role với 2 `StatefulShellRoute.indexedStack` độc lập:
/// - Khách thuê (`/r/*`): Khám phá · Chuyến đi · Tin nhắn · Tài khoản
/// - Chủ xe (`/o/*`): Tổng quan · Lịch xe · Yêu cầu · Đội xe · Thu nhập
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _SessionRefreshListenable(ref);
  ref.onDispose(refreshNotifier.dispose);

  final router = GoRouter(
    initialLocation: '/r/explore',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final location = state.matchedLocation;

      // Bảo vệ shell Chủ xe nếu tài khoản chưa được duyệt / chưa xác thực VNeID.
      if (location.startsWith('/o/') && !session.canAccessOwnerShell) {
        return '/r/account';
      }

      // Đồng bộ đường dẫn với vai trò đang hoạt động khi chuyển vai trò.
      if (session.activeRole == UserRole.owner && location.startsWith('/r/')) {
        return '/o/dashboard';
      }
      if (session.activeRole == UserRole.renter && location.startsWith('/o/')) {
        return '/r/explore';
      }

      return null;
    },
    routes: <RouteBase>[
      // SHELL KHÁCH THUÊ (/r/*)
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return RenterShellScaffold(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/r/explore',
                name: 'renter-explore',
                builder: (context, state) => const ExploreScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/r/trips',
                name: 'renter-trips',
                builder: (context, state) => const ModulePlaceholderView(
                  title: 'Chuyến đi của tôi',
                  subtitle: 'Quản lý đơn đặt xe, biên bản bàn giao 16+ điểm offline, gia hạn chuyến & nút SOS 24/7.',
                  phaseLabel: 'MVP · Sprint 4–6',
                  highlights: <String>[
                    'Thanh toán 100% online qua TGTT (30% đặt cọc + 70% tự động T-24h)',
                    'Bàn giao ảnh dẫn hướng + hash + giờ server + upload nền',
                    'Bảo hiểm vật chất theo chuyến kích hoạt tự động',
                  ],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/r/inbox',
                name: 'renter-inbox',
                builder: (context, state) => const ModulePlaceholderView(
                  title: 'Tin nhắn Khách thuê',
                  subtitle: 'Chat có cấu trúc, che SĐT ở máy chủ và gọi qua số ảo trong chuyến.',
                  phaseLabel: 'MVP · Sprint 6',
                  highlights: <String>[
                    'Kiểm duyệt nội dung ở Server trước khi gửi',
                    'Không hiển thị SĐT thật kể cả sau thanh toán',
                    'Tách hộp thư độc lập theo vai trò đang chọn',
                  ],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/r/account',
                name: 'renter-account',
                builder: (context, state) => const ModulePlaceholderView(
                  title: 'Tài khoản & Định danh',
                  subtitle: 'eKYC NFC CCCD + Liveness, GPLX, người lái phụ, quản lý đồng ý dữ liệu (Luật 91/2025) & xóa tài khoản.',
                  phaseLabel: 'MVP · Sprint 1–2',
                  highlights: <String>[
                    'Đọc chip CCCD qua SDK native đối tác (plugin drivo_ekyc)',
                    'Đồng ý tách lớp theo từng mục đích xử lý dữ liệu',
                    'Hỗ trợ xóa tài khoản trực tiếp trong ứng dụng',
                  ],
                ),
              ),
            ],
          ),
        ],
      ),

      // SHELL CHỦ XE (/o/*)
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return OwnerShellScaffold(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/o/dashboard',
                name: 'owner-dashboard',
                builder: (context, state) => const OwnerDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/o/calendar',
                name: 'owner-calendar',
                builder: (context, state) => const ModulePlaceholderView(
                  title: 'Lịch xe (Mini-SaaS)',
                  subtitle: 'Quản lý lịch bận/trống tập trung, nhập lịch ngoài sàn trong 2 chạm và theo dõi sức khỏe lịch.',
                  phaseLabel: 'MVP · Sprint 4',
                  highlights: <String>[
                    'Lưu nháp & xem lịch offline bằng Drift (SQLite)',
                    'Chỉ bật Instant Book khi xe đạt chuẩn sức khỏe lịch',
                    'Chống double-booking bằng ràng buộc CSDL ở Backend',
                  ],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/o/requests',
                name: 'owner-requests',
                builder: (context, state) => const ModulePlaceholderView(
                  title: 'Yêu cầu đặt xe',
                  subtitle: 'Duyệt Request-to-Book, theo dõi đơn Instant Book và hợp đồng điện tử.',
                  phaseLabel: 'MVP · Sprint 4–5',
                  highlights: <String>[
                    'Request-to-Book 1 xe/lần ở MVP (tránh giữ lịch ảo)',
                    'Hợp đồng điện tử có chữ ký số/xác thực theo Luật GDĐT 2023',
                    'Xác thực lại khuôn mặt người lái khi bàn giao xe',
                  ],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/o/fleet',
                name: 'owner-fleet',
                builder: (context, state) => const ModulePlaceholderView(
                  title: 'Đội xe & Hồ sơ pháp lý',
                  subtitle: 'Đăng tải hồ sơ xe, giấy tờ ủy quyền/trả góp, nhắc hạn đăng kiểm & phân quyền nhân viên giao nhận.',
                  phaseLabel: 'MVP · Sprint 2 & 4',
                  highlights: <String>[
                    'Tự động ẩn xe khi hết hạn đăng kiểm hoặc TNDS bắt buộc',
                    'Hỗ trợ thực thể Tổ chức/Đội xe (Chủ bãi + Nhân viên giao nhận)',
                    'Cảnh báo cam kết sạc V-Green đối với xe điện VinFast',
                  ],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/o/earnings',
                name: 'owner-earnings',
                builder: (context, state) => const ModulePlaceholderView(
                  title: 'Thu nhập & Thuế khấu trừ',
                  subtitle: 'Số dư đối soát tại đối tác TGTT (không phải ví của sàn), chi trả T+1, rolling reserve và chứng từ khấu trừ thuế.',
                  phaseLabel: 'MVP · Sprint 6',
                  highlights: <String>[
                    'Tách rõ: Doanh thu – Hoa hồng – Thuế GTGT/TNCN (NĐ 117/2025) – Thực nhận',
                    'Chi trả T+1 sau cửa sổ khiếu nại hư hại 24h về tài khoản chính chủ',
                    'Ký quỹ cam kết Lễ Tết quản lý tại đối tác TGTT',
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

final class _SessionRefreshListenable extends ChangeNotifier {
  _SessionRefreshListenable(Ref ref) {
    _subscription = ref.listen<SessionState>(
      sessionProvider,
      (previous, next) => notifyListeners(),
    );
  }

  late final ProviderSubscription<SessionState> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}
