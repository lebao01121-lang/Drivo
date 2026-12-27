import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../domain/guarantee_entities.dart';

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

/// Triển khai kho Bảo đảm chuyến & Pre-auth Hosted 3DS2 (`PCI DSS SAQ-A`).
final class GuaranteeRepositoryImpl implements GuaranteeRepository {
  GuaranteeRepositoryImpl({ExternalUrlLauncher? urlLauncher})
    : _urlLauncher = urlLauncher ?? _defaultLaunchInAppBrowser;

  static const Uuid _uuid = Uuid();
  final ExternalUrlLauncher _urlLauncher;

  static Future<bool> _defaultLaunchInAppBrowser(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Result<PreauthSessionEntity>> createHostedPreauthSession({
    required String bookingId,
    required int holdAmountVnd,
    required int maxHoldDays,
    required String mitConsentId,
  }) async {
    const policy = GuaranteePolicyUseCase();
    final pciCheck = policy.validatePciSaqA(<String, Object?>{
      'bookingId': bookingId,
      'holdAmountVnd': holdAmountVnd,
      'maxHoldDays': maxHoldDays,
      'mitConsentId': mitConsentId,
    });
    if (pciCheck is FailureResult<void>) {
      return FailureResult<PreauthSessionEntity>(pciCheck.error);
    }

    final now = DateTime.now().toUtc();
    final id = 'preauth_${_uuid.v4().substring(0, 8)}';
    final hostedUrl =
        'https://psp-sandbox.drivo.vn/hosted-3ds2/$id?bookingId=$bookingId&return=drivo://payment/preauth-return';

    return Success<PreauthSessionEntity>(
      PreauthSessionEntity(
        preauthId: id,
        bookingId: bookingId,
        hosted3ds2Url: hostedUrl,
        holdAmountVnd: holdAmountVnd,
        maxHoldDays: maxHoldDays,
        status: PreauthLifecycleStatus.hostedPending,
        createdAtUtc: now,
        expiresAtUtc: now.add(Duration(days: maxHoldDays)),
        mitConsentId: mitConsentId,
        mitConsentedAtUtc: now,
        timeline: <PreauthTimelineEvent>[
          PreauthTimelineEvent(
            status: PreauthLifecycleStatus.hostedPending,
            timestampUtc: now,
            descriptionVi:
                'Đã tạo phiên Hosted 3DS2 (PCI SAQ-A) kèm mã đồng ý MIT $mitConsentId.',
          ),
        ],
      ),
    );
  }

  @override
  Future<Result<PreauthSessionEntity>> refreshPreauthStatus({
    required PreauthSessionEntity current,
    required PreauthLifecycleStatus simulatedTargetStatus,
    int captureAmountVnd = 0,
  }) async {
    final now = DateTime.now().toUtc();
    final description = switch (simulatedTargetStatus) {
      PreauthLifecycleStatus.authorizedHold =>
        'PSP xác nhận phong tỏa ${Money.vnd(current.holdAmountVnd).format()} qua 3DS2 (hạn <= ${current.maxHoldDays} ngày).',
      PreauthLifecycleStatus.expiryWarning =>
        'Sắp hết hạn phong tỏa ${current.maxHoldDays} ngày — nhắc gia hạn hoặc chuyển đổi cọc TGTT.',
      PreauthLifecycleStatus.captured =>
        'Khấu trừ phụ phí hợp lệ ${Money.vnd(captureAmountVnd).format()} theo đồng ý MIT ${current.mitConsentId}.',
      PreauthLifecycleStatus.voidedReleased =>
        'Đã giải tỏa toàn bộ hạn mức phong tỏa thẻ sau khi tất toán chuyến.',
      _ => 'Cập nhật trạng thái phiên Pre-auth.',
    };

    return Success<PreauthSessionEntity>(
      current.copyWith(
        status: simulatedTargetStatus,
        cardTokenMasked: current.cardTokenMasked ?? 'VISA **** 4242 (Token)',
        capturedAmountVnd:
            simulatedTargetStatus == PreauthLifecycleStatus.captured
            ? captureAmountVnd
            : current.capturedAmountVnd,
        timeline: <PreauthTimelineEvent>[
          ...current.timeline,
          PreauthTimelineEvent(
            status: simulatedTargetStatus,
            timestampUtc: now,
            descriptionVi: description,
          ),
        ],
      ),
    );
  }

  @override
  Future<bool> launchHosted3ds2Url(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return false;
    }
    return _urlLauncher(uri);
  }
}

final guaranteeRepositoryProvider = Provider<GuaranteeRepository>(
  (ref) => GuaranteeRepositoryImpl(),
);
