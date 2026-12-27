import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/onboarding_controller.dart';
import '../domain/onboarding_entities.dart';

/// Màn hình "Trở thành Chủ xe" & Đổi tài khoản ngân hàng chính chủ (`/o/onboarding`).
///
/// Bật `drivo_secure_screen` (`FLAG_SECURE`), tích hợp VNeID (Luật TMĐT 122/2025),
/// MST/Số định danh (NĐ 117/2025), kiểm tra khớp hoàn toàn tên eKYC, xác thực sinh trắc
/// `local_auth` và hiển thị rõ khóa chi trả 72 giờ khi đổi tài khoản ngân hàng.
class OwnerOnboardingVneidScreen extends ConsumerStatefulWidget {
  const OwnerOnboardingVneidScreen({super.key});

  @override
  ConsumerState<OwnerOnboardingVneidScreen> createState() =>
      _OwnerOnboardingVneidScreenState();
}

class _OwnerOnboardingVneidScreenState
    extends ConsumerState<OwnerOnboardingVneidScreen> {
  final TextEditingController _vneidTokenController = TextEditingController(
    text: 'vneid_l2_verified_token_2026',
  );
  final TextEditingController _taxIdController = TextEditingController(
    text: '079095891234',
  );
  final TextEditingController _bankAccountController = TextEditingController();
  final TextEditingController _bankHolderController = TextEditingController();

  String _selectedBankCode = 'VCB';
  String _selectedBankName = 'Vietcombank';

  static const Map<String, String> _banks = <String, String>{
    'VCB': 'Vietcombank',
    'TCB': 'Techcombank',
    'ACB': 'ACB',
    'BIDV': 'BIDV',
    'MB': 'MB Bank',
  };

  @override
  void dispose() {
    _vneidTokenController.dispose();
    _taxIdController.dispose();
    _bankAccountController.dispose();
    _bankHolderController.dispose();
    super.dispose();
  }

  PreferredSizeWidget _buildAppBar({
    required String title,
    bool showSecureBadge = false,
  }) {
    return AppBar(
      backgroundColor: DrivoOwnerTokens.surfaceWhite,
      surfaceTintColor: Colors.transparent,
      foregroundColor: DrivoOwnerTokens.deepNavy,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 16.5,
          fontWeight: FontWeight.w800,
          color: DrivoOwnerTokens.deepNavy,
        ),
      ),
      actions: showSecureBadge
          ? const <Widget>[
              Padding(
                padding: EdgeInsets.only(right: 12),
                child: Center(
                  child: DrivoSecureScreenBadge(
                    isActive: true,
                    label: 'FLAG_SECURE',
                  ),
                ),
              ),
            ]
          : null,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(
          height: 1,
          thickness: 1,
          color: DrivoOwnerTokens.cardBorder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownerOnboardingControllerProvider);
    final controller = ref.read(ownerOnboardingControllerProvider.notifier);

    if (!state.canManageBankSettings) {
      return Scaffold(
        backgroundColor: DrivoOwnerTokens.surfaceMuted,
        appBar: _buildAppBar(title: 'Định danh Chủ xe & Ngân hàng'),
        body: const FleetStaffRestrictedCard(
          moduleName: 'VNeID, Mã số thuế & Tài khoản ngân hàng chính chủ',
        ),
      );
    }

    final profile = state.profile;
    if (profile != null && _bankHolderController.text.isEmpty) {
      _bankHolderController.text = profile.ekycFullName;
    }

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: _buildAppBar(
        title: 'Trở thành Chủ xe · VNeID',
        showSecureBadge: true,
      ),
      body: OwnerSecureScreenScope(
        screenCode: 'OWNER_VNEID_BANK',
        badgeLabel: 'Bảo vệ dữ liệu nhạy cảm VNeID & Ngân hàng (FLAG_SECURE · không lưu ảnh giấy tờ trên máy)',
        child: state.isLoading && profile == null
            ? const Center(
                child: CircularProgressIndicator(
                  color: DrivoOwnerTokens.electricTeal,
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  const DrivoTrustNoticeBanner(
                    key: Key('onboarding_law122_trust_banner'),
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.verified_user_rounded,
                    title: 'Định danh người bán VNeID · Luật TMĐT 122/2025',
                    message:
                        'Xác thực VNeID mức 2 kết hợp MST/CCCD theo NĐ 117/2025 để tự động '
                        'đối soát Thu nhập chờ thanh toán & giải ngân T+1 qua TGTT.',
                  ),
                  const SizedBox(height: 12),
                  OwnerStatusMessageBanner(
                    errorMessage: state.errorMessage,
                    feedbackMessage: state.feedbackMessage,
                  ),
                  if (profile != null) ...<Widget>[
                    _OnboardingStatusCard(profile: profile),
                    const SizedBox(height: 12),
                  ],
                  if (state.payoutLockStatus.isLocked) ...<Widget>[
                    _PayoutLockAlertCard(
                      lockStatus: state.payoutLockStatus,
                      lockHoursConfig: state.policy.bankChangePayoutLockHours,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (profile?.duplicateBankFlagged ?? false) ...<Widget>[
                    const DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.danger,
                      icon: Icons.gpp_maybe_outlined,
                      title: 'Cảnh báo chống gian lận tài khoản trùng lặp',
                      message:
                          'Tài khoản ngân hàng trùng với một tài khoản khác trên hệ thống, '
                          'đang chờ Admin hậu kiểm trước khi mở chi hộ T+1.',
                    ),
                    const SizedBox(height: 12),
                  ],
                  DrivoSectionCard(
                    title: '1. Định danh Người bán VNeID & Mã số thuế',
                    subtitle: 'Tuân thủ Luật TMĐT 122/2025 & NĐ 117/2025',
                    icon: Icons.badge_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Tax Engine tự động khấu trừ – khai – nộp thay thuế GTGT & TNCN '
                          'theo tỷ lệ cấu hình động từ hệ thống.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: DrivoOwnerTokens.bodySlate,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('vneid_token_field'),
                          controller: _vneidTokenController,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText: 'Mã phiên định danh VNeID mức 2',
                                prefixIcon: const Icon(
                                  Icons.qr_code_scanner_rounded,
                                  size: 18,
                                  color: DrivoOwnerTokens.electricTealDark,
                                ),
                              ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('owner_tax_id_field'),
                          controller: _taxIdController,
                          keyboardType: TextInputType.number,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText: 'Mã số thuế (10 số) hoặc CCCD định danh (12 số)',
                                prefixIcon: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 18,
                                  color: DrivoOwnerTokens.electricTealDark,
                                ),
                              ),
                        ),
                        const SizedBox(height: 16),
                        DrivoGradientPillButton(
                          buttonKey: const Key('submit_vneid_onboarding_btn'),
                          onPressed: state.isSubmitting
                              ? null
                              : () async {
                                  await controller.submitVneidSellerOnboarding(
                                    SubmitVneidOnboardingInput(
                                      vneidSessionToken:
                                          _vneidTokenController.text,
                                      taxId: _taxIdController.text,
                                      bankCode: _selectedBankCode,
                                      bankName: _selectedBankName,
                                      bankAccountNumber:
                                          _bankAccountController.text.isEmpty
                                          ? '1020048899'
                                          : _bankAccountController.text,
                                      bankAccountHolderName:
                                          _bankHolderController.text,
                                    ),
                                  );
                                },
                          icon: Icons.verified_outlined,
                          label: 'Gửi xác thực VNeID & MST',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  DrivoSectionCard(
                    title: '2. Tài khoản ngân hàng chính chủ (TGTT)',
                    subtitle: 'Nhận chi trả T+1 từ Số dư đối soát',
                    icon: Icons.account_balance_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        DrivoTrustNoticeBanner(
                          key: const Key('bank_change_72h_policy_warning'),
                          tone: DrivoNoticeTone.warning,
                          icon: Icons.lock_clock_outlined,
                          title:
                              'Cơ chế khóa chi trả ${state.policy.bankChangePayoutLockHours} giờ khi đổi tài khoản',
                          message:
                              'Tên chủ tài khoản bắt buộc trùng khớp họ tên eKYC '
                              '(${profile?.ekycFullName ?? ''}). Mọi thay đổi đều yêu cầu '
                              'xác thực sinh trắc học (local_auth) và tự động khóa chi trả '
                              '${state.policy.bankChangePayoutLockHours} giờ để phòng chống chiếm đoạt.',
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedBankCode,
                          isExpanded: true,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText: 'Ngân hàng nhận chi hộ T+1',
                                prefixIcon: const Icon(
                                  Icons.account_balance_rounded,
                                  size: 18,
                                  color: DrivoOwnerTokens.electricTealDark,
                                ),
                              ),
                          items: _banks.entries
                              .map(
                                (entry) => DropdownMenuItem<String>(
                                  value: entry.key,
                                  child: Text(
                                    '${entry.key} · ${entry.value}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() {
                                _selectedBankCode = value;
                                _selectedBankName = _banks[value] ?? value;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('bank_account_number_field'),
                          controller: _bankAccountController,
                          keyboardType: TextInputType.number,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText: 'Số tài khoản ngân hàng mới',
                                hintText: 'VD: 19036888999',
                                prefixIcon: const Icon(
                                  Icons.credit_card_outlined,
                                  size: 18,
                                  color: DrivoOwnerTokens.electricTealDark,
                                ),
                              ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('bank_holder_name_field'),
                          controller: _bankHolderController,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText:
                                    'Tên chủ tài khoản (khớp họ tên eKYC)',
                                prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                  size: 18,
                                  color: DrivoOwnerTokens.electricTealDark,
                                ),
                              ),
                        ),
                        const SizedBox(height: 16),
                        DrivoGradientPillButton(
                          buttonKey: const Key('change_bank_biometric_btn'),
                          onPressed: state.isSubmitting
                              ? null
                              : () async {
                                  await controller.changePrimaryBankAccount(
                                    bankCode: _selectedBankCode,
                                    bankName: _selectedBankName,
                                    accountNumber: _bankAccountController.text,
                                    accountHolderName:
                                        _bankHolderController.text,
                                  );
                                },
                          icon: Icons.fingerprint_rounded,
                          label:
                              'Xác thực sinh trắc & Đổi TK (khóa ${state.policy.bankChangePayoutLockHours}h)',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _OnboardingStatusCard extends StatelessWidget {
  const _OnboardingStatusCard({required this.profile});

  final OwnerOnboardingProfile profile;

  DrivoNoticeTone _toneForVneid(VneidVerificationStatus status) {
    return switch (status) {
      VneidVerificationStatus.verified => DrivoNoticeTone.emerald,
      VneidVerificationStatus.pendingCallback => DrivoNoticeTone.warning,
      VneidVerificationStatus.failed => DrivoNoticeTone.danger,
      VneidVerificationStatus.notStarted => DrivoNoticeTone.info,
    };
  }

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      title: profile.onboardingStatus.labelVi,
      subtitle: 'Hồ sơ pháp lý & định danh Chủ xe DRIVO',
      icon: Icons.verified_user_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DrivoTripStatusPill(
            label: profile.vneidStatus.labelVi,
            tone: _toneForVneid(profile.vneidStatus),
          ),
          const SizedBox(height: 10),
          _InfoLine(label: 'Họ tên eKYC NFC', value: profile.ekycFullName),
          if (profile.taxIdMasked != null)
            _InfoLine(label: 'MST / Số định danh', value: profile.taxIdMasked!),
          if (profile.bankAccount != null)
            _InfoLine(
              label: 'TK chính chủ hiện tại',
              value:
                  '${profile.bankAccount!.bankName} · '
                  '${profile.bankAccount!.maskedAccountNumber} '
                  '(${profile.bankAccount!.accountHolderName})',
            ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: DrivoOwnerTokens.mutedGray,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: DrivoOwnerTokens.deepNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PayoutLockAlertCard extends StatelessWidget {
  const _PayoutLockAlertCard({
    required this.lockStatus,
    required this.lockHoursConfig,
  });

  final PayoutLockStatus lockStatus;
  final int lockHoursConfig;

  @override
  Widget build(BuildContext context) {
    final remainingHours = lockStatus.remaining.inHours;
    final remainingMinutes = lockStatus.remaining.inMinutes.remainder(60);
    return DrivoTrustNoticeBanner(
      key: const Key('payout_lock_72h_banner'),
      tone: DrivoNoticeTone.danger,
      icon: Icons.lock_clock_rounded,
      title: 'Khóa chi trả $lockHoursConfig giờ đang hiệu lực',
      message:
          'Còn $remainingHours giờ $remainingMinutes phút trước khi mở lại chi hộ T+1 '
          '${lockStatus.unlocksAtUtc != null ? '(mở lúc ${formatVietnamDateTime(lockStatus.unlocksAtUtc!)})' : ''}.',
    );
  }
}
