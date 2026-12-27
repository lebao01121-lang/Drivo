import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'login_screen.dart';

export 'login_screen.dart';
export 'register_screen.dart';

/// Bí danh tương thích ngược của [LoginScreen] cho tuyến `/auth` và các bài kiểm thử cũ.
class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LoginScreen();
  }
}

/// Màn hình Splash khởi động nhẹ (không chặn khung hình đầu tiên, cold start < 2.5s).
/// Thiết kế đồng bộ bản sắc DRIVO: nền toàn màn hình [IceWaveHeaderBackdrop],
/// biểu trưng [DrivoLogoMark] căn giữa, nhãn `DRIVO` đậm `#0F2336`, khẩu hiệu minh bạch
/// và thanh tiến độ xanh cyan mượt mà.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoAuthTokens.surfaceWhite,
        body: IceWaveHeaderBackdrop(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 56).clamp(
                        0.0,
                        double.infinity,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 108,
                          height: 108,
                          decoration: BoxDecoration(
                            color: DrivoAuthTokens.surfaceWhite,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: DrivoCheckoutTokens.cardBorder,
                            ),
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x1400A9C6),
                                blurRadius: 24,
                                offset: Offset(0, 10),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const DrivoLogoMark(
                            key: Key('splash_logo_mark'),
                            size: 76,
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'DRIVO',
                          key: Key('splash_brand_wordmark'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.2,
                            color: DrivoAuthTokens.deepNavy,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Thuê xe tự lái & xe điện • Minh bạch',
                          key: Key('splash_tagline'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: DrivoAuthTokens.bodySlate,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: 176,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0.28, end: 1.0),
                            duration: const Duration(milliseconds: 520),
                            curve: Curves.easeOutCubic,
                            builder:
                                (
                                  BuildContext context,
                                  double value,
                                  Widget? child,
                                ) {
                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      key: const Key(
                                        'splash_progress_indicator',
                                      ),
                                      value: value,
                                      minHeight: 5,
                                      backgroundColor:
                                          DrivoCheckoutTokens.iceTintBg,
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            DrivoAuthTokens.electricTeal,
                                          ),
                                    ),
                                  );
                                },
                          ),
                        ),
                        const SizedBox(height: 22),
                        Container(
                          constraints: const BoxConstraints(maxWidth: 360),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: DrivoCheckoutTokens.emeraldSoftBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: DrivoCheckoutTokens.emeraldSoftBorder,
                            ),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.verified_user_rounded,
                                  size: 18,
                                  color: DrivoCheckoutTokens.emeraldGreen,
                                ),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  DrivoStrings.transparentPricingNote,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: DrivoAuthTokens.bodySlate,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: DrivoGradientPillButton(
                            buttonKey: const Key('splash_continue_btn'),
                            icon: Icons.arrow_forward_rounded,
                            label: 'Bắt đầu',
                            onPressed: () {
                              GoRouter.maybeOf(context)?.go('/r/explore');
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
