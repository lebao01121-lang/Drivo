import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_screen.dart';
import '../../features/b2b_driver/b2b_driver_feature_exports.dart';
import '../../features/chat/presentation/trip_chat_screen.dart';
import '../../features/chauffeur/chauffeur_feature_exports.dart';
import '../../features/consent_privacy/presentation/consent_screen.dart';
import '../../features/dev_poc_lab/poc_lab_screen.dart';
import '../../features/disputes/presentation/dispute_center_screen.dart';
import '../../features/ekyc/presentation/ekyc_screen.dart';
import '../../features/ev/presentation/ev_soc_settlement_widget.dart';
import '../../features/growth/presentation/growth_hub_screen.dart';
import '../../features/handover/presentation/handover_check_in_screen.dart';
import '../../features/handover/presentation/handover_check_out_screen.dart';
import '../../features/key_access/presentation/digital_key_tier2_screen.dart';
import '../../features/key_access/presentation/tier1_keybox_screen.dart';
import '../../features/micro_claim/presentation/micro_claim_screen.dart';
import '../../features/offer/presentation/offer_screen.dart';
import '../../features/owner/owner_feature_exports.dart';
import '../../features/passport_kyc/presentation/passport_kyc_screen.dart';
import '../../features/payment/presentation/cancellation_screen.dart';
import '../../features/payment/presentation/electronic_contract_screen.dart';
import '../../features/payment/presentation/insurance_certificate_screen.dart';
import '../../features/payment/presentation/payment_checkout_screen.dart';
import '../../features/profile_settings/presentation/chat_inbox_screen.dart';
import '../../features/profile_settings/presentation/notification_center_screen.dart';
import '../../features/profile_settings/presentation/profile_settings_screen.dart';
import '../../features/profile_settings/presentation/saved_vehicles_screen.dart';
import '../../features/renter/booking/presentation/booking_creation_screen.dart';
import '../../features/renter/discovery/presentation/explore_screen.dart';
import '../../features/renter/discovery/presentation/renter_home_screen.dart';
import '../../features/renter/discovery/presentation/renter_map_discovery_screen.dart';
import '../../features/renter/discovery/presentation/vehicle_search_list_screen.dart';
import '../../features/renter/guarantee/presentation/guarantee_checkout_screen.dart';
import '../../features/renter/trips/presentation/renter_trips_screen.dart';
import '../../features/renter/trips/presentation/trip_detail_screen.dart';
import '../../features/renter/vehicle_detail/presentation/vehicle_detail_screen.dart';
import '../../features/reviews/presentation/trip_review_screen.dart';
import '../../features/role_switch/presentation/become_owner_screen.dart';
import '../../features/trip_support/presentation/early_return_screen.dart';
import '../../features/trip_support/presentation/trip_extension_screen.dart';
import '../../features/trip_support/presentation/trip_sos_screen.dart';
import '../../features/trust/presentation/trust_profile_screen.dart';
import '../../shared/domain/session_state.dart';
import '../env/app_env.dart';
import 'owner_shell.dart';
import 'renter_shell.dart';

/// Cấu hình điều hướng Dual-Role hoàn chỉnh Phase 1 MVP (Sprints 1–9):
/// - Xác thực & Pháp lý: `/splash`, `/auth`, `/consent`, `/ekyc`, `/role/*`
/// - Shell Khách thuê (`/r/*`): Trang chủ · Bản đồ · Chuyến đi · Ưu đãi · Cá nhân + Chi tiết/Đặt xe
/// - Shell Chủ xe (`/o/*`): Tổng quan · Lịch xe · Yêu cầu · Đội xe · Thu nhập + VNeID/Giá/Lễ Tết/Phạt nguội
/// - Vòng đời chuyến dùng chung (`/trips/:bookingId/*`): Thanh toán, Hủy, Hợp đồng, Bảo hiểm,
///   Bàn giao Check-in/Check-out 16+ điểm, Chat số ảo, SOS 24/7, Gia hạn, Trả sớm, Tranh chấp 24h,
///   Đánh giá ẩn 7 ngày, Đối soát pin EV.
/// - PoC Lab Phase 0 (`/dev/poc-lab`): CHỈ khả dụng khi `env.isDev`.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _SessionRefreshListenable(ref);
  ref.onDispose(refreshNotifier.dispose);

  final router = GoRouter(
    initialLocation: '/r/explore',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final env = ref.read(appEnvProvider);
      final session = ref.read(sessionProvider);
      final location = state.matchedLocation;

      // 1. Chặn tuyệt đối Phase 0 PoC Lab ở môi trường staging & prod.
      if (location.startsWith('/dev/') && !env.isDev) {
        return session.activeRole.homePath;
      }
      if (location.startsWith('/dev/')) {
        return null;
      }

      final isPublicAuthRoute =
          location == '/splash' ||
          location == '/auth' ||
          location == '/auth/login' ||
          location == '/auth/register';
      final isConsentRoute = location == '/consent';

      // 2. Bảo vệ tài khoản chưa đăng nhập.
      if (!session.isAuthenticated) {
        if (location == '/auth') {
          return '/auth/login';
        }
        return isPublicAuthRoute ? null : '/auth/login';
      }

      // 3. Bắt buộc đồng ý tách lớp theo Luật BVDLCN 91/2025 trước khi dùng app.
      if (!session.hasRequiredConsents) {
        return (isConsentRoute || isPublicAuthRoute) ? null : '/consent';
      }

      // 4. Cho phép mở các màn hình đăng ký/chờ duyệt Chủ xe từ mọi vai trò.
      final isOwnerOnboardingRoute =
          location == '/o/onboarding' ||
          location == '/o/onboarding-vneid' ||
          location == '/role/become-owner' ||
          location == '/role/owner-pending';
      if (isOwnerOnboardingRoute) {
        return null;
      }

      // 5. Bảo vệ shell Chủ xe nếu tài khoản chưa được duyệt / chưa xác thực VNeID.
      if (location.startsWith('/o/') && !session.canAccessOwnerShell) {
        if (session.ownerStatus == OwnerStatus.pendingReview ||
            session.ownerStatus == OwnerStatus.suspended) {
          return '/role/owner-pending';
        }
        return '/role/become-owner';
      }

      // 6. Đồng bộ đường dẫn với vai trò đang hoạt động khi chuyển vai trò
      // (giữ nguyên các tuyến dùng chung `/trips/*`, `/ekyc`, `/auth`, `/consent`).
      if (session.activeRole == UserRole.owner && location.startsWith('/r/')) {
        return '/o/dashboard';
      }
      if (session.activeRole == UserRole.renter && location.startsWith('/o/')) {
        return '/r/explore';
      }

      return null;
    },
    routes: <RouteBase>[
      // TUYẾN KHỞI ĐỘNG, ĐĂNG NHẬP, ĐỒNG Ý DỮ LIỆU, eKYC & CHUYỂN VAI TRÒ
      GoRoute(
        path: '/splash',
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/auth',
        name: 'auth',
        redirect: (context, state) => '/auth/login',
      ),
      GoRoute(
        path: '/auth/login',
        name: 'auth-login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/auth/register',
        name: 'auth-register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/consent',
        name: 'consent',
        builder: (context, state) => const ConsentPrivacyScreen(),
      ),
      GoRoute(
        path: '/ekyc',
        name: 'ekyc',
        builder: (context, state) => const EkycScreen(),
      ),
      GoRoute(
        path: '/ekyc/passport',
        name: 'ekyc-passport',
        builder: (context, state) => const PassportKycScreen(),
      ),
      GoRoute(
        path: '/role/become-owner',
        name: 'role-become-owner',
        builder: (context, state) => const BecomeOwnerScreen(),
      ),
      GoRoute(
        path: '/role/owner-pending',
        name: 'role-owner-pending',
        builder: (context, state) => const OwnerPendingScreen(),
      ),

      // SHELL KHÁCH THUÊ 5 TAB (/r/*)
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
                builder: (context, state) => const RenterHomeScreen(),
              ),
              GoRoute(
                path: '/r/search',
                name: 'renter-search-list',
                builder: (context, state) => const VehicleSearchListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/r/map',
                name: 'renter-map',
                builder: (context, state) => const RenterMapDiscoveryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/r/trips',
                name: 'renter-trips',
                builder: (context, state) => const RenterTripsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/r/growth',
                name: 'renter-growth-hub',
                builder: (context, state) => const GrowthHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/r/account',
                name: 'renter-account',
                builder: (context, state) => const ProfileSettingsScreen(),
              ),
            ],
          ),
        ],
      ),

      // CHI TIẾT XE, DANH MỤC, INBOX & TẠO ĐƠN KHÁCH THUÊ (ngoài Shell để tập trung chuyển đổi)
      GoRoute(
        path: '/r/vehicles/:vehicleId',
        name: 'renter-vehicle-detail-v2',
        builder: (context, state) =>
            VehicleDetailScreen(vehicleId: state.pathParameters['vehicleId']!),
      ),
      GoRoute(
        path: '/r/vehicle/:vehicleId',
        name: 'renter-vehicle-detail',
        builder: (context, state) =>
            VehicleDetailScreen(vehicleId: state.pathParameters['vehicleId']!),
      ),
      GoRoute(
        path: '/r/catalog',
        name: 'renter-catalog',
        builder: (context, state) => const RenterCatalogScreen(),
      ),
      GoRoute(
        path: '/r/inbox',
        name: 'renter-inbox',
        builder: (context, state) => const ChatInboxScreen(),
      ),
      GoRoute(
        path: '/r/notifications',
        name: 'renter-notifications',
        builder: (context, state) => const NotificationCenterScreen(),
      ),
      GoRoute(
        path: '/r/saved',
        name: 'renter-saved-vehicles',
        builder: (context, state) => const SavedVehiclesScreen(),
      ),
      GoRoute(
        path: '/r/booking/checkout',
        name: 'renter-booking-checkout',
        builder: (context, state) {
          final extraMap = state.extra is Map<String, Object?>
              ? state.extra! as Map<String, Object?>
              : const <String, Object?>{};
          final queryVehicleId = state.uri.queryParameters['vehicleId']?.trim();
          final extraVehicleId = (extraMap['vehicleId'] as String?)?.trim();
          final resolvedVehicleId =
              (queryVehicleId != null && queryVehicleId.isNotEmpty)
              ? queryVehicleId
              : (extraVehicleId != null && extraVehicleId.isNotEmpty)
              ? extraVehicleId
              : 'veh_hcmc_vf6_01';
          return BookingCreationScreen(vehicleId: resolvedVehicleId);
        },
      ),
      GoRoute(
        path: '/r/booking/:vehicleId',
        name: 'renter-booking-create',
        builder: (context, state) => BookingCreationScreen(
          vehicleId: state.pathParameters['vehicleId']!,
        ),
      ),
      GoRoute(
        path: '/r/trust',
        name: 'renter-trust-profile',
        builder: (context, state) => const TrustProfileScreen(),
      ),
      GoRoute(
        path: '/r/chauffeur',
        name: 'renter-chauffeur',
        builder: (context, state) => const ChauffeurBookingScreen(),
      ),
      GoRoute(
        path: '/r/empty-leg',
        name: 'renter-empty-leg',
        builder: (context, state) => const EmptyLegScreen(),
      ),
      GoRoute(
        path: '/r/rfq',
        name: 'renter-rfq',
        builder: (context, state) => const RfqEventsScreen(),
      ),
      GoRoute(
        path: '/b2b/driver',
        name: 'b2b-driver-hub',
        builder: (context, state) => B2bDriverHubScreen(
          onNavigateHandover: (bookingId) =>
              context.push('/trips/$bookingId/check-in'),
          onNavigateDigitalKey: (bookingId) =>
              context.push('/trips/$bookingId/digital-key'),
        ),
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
                builder: (context, state) => const OwnerCalendarScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/o/requests',
                name: 'owner-requests',
                builder: (context, state) => const OwnerRequestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/o/fleet',
                name: 'owner-fleet',
                builder: (context, state) => const OwnerFleetScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/o/earnings',
                name: 'owner-earnings',
                builder: (context, state) => const OwnerEarningsTaxScreen(),
              ),
            ],
          ),
        ],
      ),

      // TUYẾN PHỤ CHỦ XE (VNeID/Ngân hàng, Giá Preset, Ký quỹ Lễ Tết, Phạt nguội)
      GoRoute(
        path: '/o/onboarding',
        name: 'owner-onboarding',
        builder: (context, state) => const OwnerOnboardingVneidScreen(),
      ),
      GoRoute(
        path: '/o/onboarding-vneid',
        name: 'owner-onboarding-vneid',
        builder: (context, state) => const OwnerOnboardingVneidScreen(),
      ),
      GoRoute(
        path: '/o/pricing',
        name: 'owner-pricing',
        builder: (context, state) => const OwnerPricingScreen(),
      ),
      GoRoute(
        path: '/o/holiday-deposit',
        name: 'owner-holiday-deposit',
        builder: (context, state) => const OwnerHolidayDepositScreen(),
      ),
      GoRoute(
        path: '/o/fines',
        name: 'owner-fines',
        builder: (context, state) => const OwnerFinesCenterScreen(),
      ),
      GoRoute(
        path: '/o/team',
        name: 'owner-team',
        builder: (context, state) => const OwnerTeamScreen(),
      ),
      GoRoute(
        path: '/o/pnl',
        name: 'owner-pnl',
        builder: (context, state) => const OwnerPnlSaasScreen(),
      ),
      GoRoute(
        path: '/o/tracking',
        name: 'owner-tracking',
        builder: (context, state) => const OwnerTrackingScreen(),
      ),
      GoRoute(
        path: '/o/driver-dispatch',
        name: 'owner-driver-dispatch',
        builder: (context, state) => const ChauffeurDriverDispatchScreen(),
      ),

      // VÒNG ĐỜI CHUYẾN DÙNG CHUNG (/trips/:bookingId/*)
      GoRoute(
        path: '/trips/:bookingId',
        name: 'trip-detail',
        builder: (context, state) =>
            TripDetailScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/guarantee',
        name: 'trip-guarantee',
        builder: (context, state) {
          final id = state.pathParameters['bookingId']!;
          return GuaranteeCheckoutScreen(
            bookingId: id,
            onProceedToPayment: () => context.push('/trips/$id/payment'),
          );
        },
      ),
      GoRoute(
        path: '/trips/:bookingId/keybox',
        name: 'trip-keybox',
        builder: (context, state) =>
            Tier1KeyboxScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/digital-key',
        name: 'trip-digital-key',
        builder: (context, state) => DigitalKeyTier2Screen(
          bookingId: state.pathParameters['bookingId']!,
        ),
      ),
      GoRoute(
        path: '/trips/:bookingId/offer',
        name: 'trip-offer',
        builder: (context, state) =>
            OfferScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/micro-claim',
        name: 'trip-micro-claim',
        builder: (context, state) {
          final id = state.pathParameters['bookingId']!;
          return MicroClaimScreen(
            bookingId: id,
            onNavigateToDisputeCenter: () => context.push('/trips/$id/dispute'),
          );
        },
      ),
      GoRoute(
        path: '/trips/:bookingId/payment',
        name: 'trip-payment',
        builder: (context, state) {
          final id = state.pathParameters['bookingId']!;
          return PaymentCheckoutScreen(
            bookingId: id,
            onOpenCheckIn: () => context.push('/trips/$id/check-in'),
            onOpenContract: () => context.push('/trips/$id/contract'),
            onOpenInsurance: () => context.push('/trips/$id/insurance'),
          );
        },
      ),
      GoRoute(
        path: '/trips/:bookingId/cancel',
        name: 'trip-cancel',
        builder: (context, state) =>
            CancellationScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/contract',
        name: 'trip-contract',
        builder: (context, state) => ElectronicContractScreen(
          bookingId: state.pathParameters['bookingId']!,
        ),
      ),
      GoRoute(
        path: '/trips/:bookingId/insurance',
        name: 'trip-insurance',
        builder: (context, state) => InsuranceCertificateScreen(
          bookingId: state.pathParameters['bookingId']!,
        ),
      ),
      GoRoute(
        path: '/trips/:bookingId/check-in',
        name: 'trip-check-in',
        builder: (context, state) => HandoverCheckInScreen(
          bookingId: state.pathParameters['bookingId']!,
        ),
      ),
      GoRoute(
        path: '/trips/:bookingId/check-out',
        name: 'trip-check-out',
        builder: (context, state) => HandoverCheckOutScreen(
          bookingId: state.pathParameters['bookingId']!,
        ),
      ),
      GoRoute(
        path: '/trips/:bookingId/chat',
        name: 'trip-chat',
        builder: (context, state) =>
            TripChatScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/sos',
        name: 'trip-sos',
        builder: (context, state) =>
            TripSosScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/extend',
        name: 'trip-extend',
        builder: (context, state) =>
            TripExtensionScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/early-return',
        name: 'trip-early-return',
        builder: (context, state) =>
            EarlyReturnScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/dispute',
        name: 'trip-dispute',
        builder: (context, state) =>
            DisputeCenterScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/review',
        name: 'trip-review',
        builder: (context, state) =>
            TripReviewScreen(bookingId: state.pathParameters['bookingId']!),
      ),
      GoRoute(
        path: '/trips/:bookingId/ev',
        name: 'trip-ev',
        builder: (context, state) =>
            EvSettlementScreen(bookingId: state.pathParameters['bookingId']!),
      ),

      // PHASE 0 POC LAB — CHỈ KHẢ DỤNG Ở FLAVOR DEV (/dev/poc-lab)
      GoRoute(
        path: '/dev/poc-lab',
        name: 'dev-poc-lab',
        builder: (context, state) {
          final rawTab = state.uri.queryParameters['tab'];
          final initialTab = int.tryParse(rawTab ?? '') ?? 0;
          return PocLabScreen(initialTabIndex: initialTab);
        },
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
