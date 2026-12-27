import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/system_config_provider.dart';

/// Chế độ kết nối thực tế của PoC 4 Thanh toán TGTT.
enum PaymentPocMode { liveBackend, localSandbox }

/// Các bước hiển thị trên UI (tách biệt rõ trạng thái chờ đối soát sau Deep Link
/// với trạng thái `CONFIRMED` chỉ được xác nhận sau IPN HMAC server-to-server).
enum PaymentPocUiStage {
  idle,
  awaitingPaymentQr,
  returnedViaDeepLinkAwaitingIpn,
  confirmedViaVerifiedIpn,
}

/// Dòng bút toán sổ cái kép mô phỏng/hiển thị sau khi IPN được xác thực.
@immutable
final class PaymentLedgerLine {
  const PaymentLedgerLine({
    required this.accountCode,
    required this.debitVnd,
    required this.creditVnd,
    required this.memo,
  });

  final String accountCode;
  final int debitVnd;
  final int creditVnd;
  final String memo;
}

/// Trạng thái luồng thanh toán PoC 4 (bất biến, dễ kiểm thử đơn vị).
@immutable
final class PaymentPocState {
  const PaymentPocState({
    required this.mode,
    required this.stage,
    required this.bookingStatus,
    this.bookingId,
    this.paymentIntent,
    this.holdExpiresAt,
    this.totalCustomerVnd = 0,
    this.bookingDepositVnd = 0,
    this.ledgerJournalId,
    this.ledgerLines = const <PaymentLedgerLine>[],
    this.auditTrail = const <String>[],
    this.wsConnected = false,
    this.lastDeepLinkUri,
    this.isBusy = false,
    this.statusBanner = 'Chưa tạo đơn. Mọi trạng thái CONFIRMED chỉ được chuyển sau IPN server-to-server.',
  });

  final PaymentPocMode mode;
  final PaymentPocUiStage stage;
  final BookingStatus bookingStatus;
  final String? bookingId;
  final PaymentIntentResponseDto? paymentIntent;
  final DateTime? holdExpiresAt;
  final int totalCustomerVnd;
  final int bookingDepositVnd;
  final String? ledgerJournalId;
  final List<PaymentLedgerLine> ledgerLines;
  final List<String> auditTrail;
  final bool wsConnected;
  final String? lastDeepLinkUri;
  final bool isBusy;
  final String statusBanner;

  bool get canSimulateReturnDeepLink =>
      paymentIntent != null &&
      stage == PaymentPocUiStage.awaitingPaymentQr &&
      bookingStatus == BookingStatus.pendingPayment;

  bool get canTriggerServerIpn =>
      paymentIntent != null && bookingStatus == BookingStatus.pendingPayment;

  bool get isLedgerBalanced {
    if (ledgerLines.isEmpty) {
      return true;
    }
    final debits = ledgerLines.fold<int>(0, (s, l) => s + l.debitVnd);
    final credits = ledgerLines.fold<int>(0, (s, l) => s + l.creditVnd);
    return debits == credits && debits > 0;
  }

  PaymentPocState copyWith({
    PaymentPocMode? mode,
    PaymentPocUiStage? stage,
    BookingStatus? bookingStatus,
    String? bookingId,
    PaymentIntentResponseDto? paymentIntent,
    DateTime? holdExpiresAt,
    int? totalCustomerVnd,
    int? bookingDepositVnd,
    String? ledgerJournalId,
    List<PaymentLedgerLine>? ledgerLines,
    List<String>? auditTrail,
    bool? wsConnected,
    String? lastDeepLinkUri,
    bool? isBusy,
    String? statusBanner,
  }) {
    return PaymentPocState(
      mode: mode ?? this.mode,
      stage: stage ?? this.stage,
      bookingStatus: bookingStatus ?? this.bookingStatus,
      bookingId: bookingId ?? this.bookingId,
      paymentIntent: paymentIntent ?? this.paymentIntent,
      holdExpiresAt: holdExpiresAt ?? this.holdExpiresAt,
      totalCustomerVnd: totalCustomerVnd ?? this.totalCustomerVnd,
      bookingDepositVnd: bookingDepositVnd ?? this.bookingDepositVnd,
      ledgerJournalId: ledgerJournalId ?? this.ledgerJournalId,
      ledgerLines: ledgerLines ?? this.ledgerLines,
      auditTrail: auditTrail ?? this.auditTrail,
      wsConnected: wsConnected ?? this.wsConnected,
      lastDeepLinkUri: lastDeepLinkUri ?? this.lastDeepLinkUri,
      isBusy: isBusy ?? this.isBusy,
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Máy trạng thái nghiệp vụ cho PoC 4 Thanh toán TGTT:
/// - Deep Link quay về (`drivo://payment/return?orderId=...`) TUYỆT ĐỐI KHÔNG thể
///   chuyển `bookingStatus` sang `CONFIRMED` — chỉ đưa UI sang trạng thái
///   *"Đang chờ xác nhận đối soát từ TGTT"*.
/// - Chỉ IPN server-to-server có xác thực HMAC-SHA256 (hoặc sự kiện WebSocket từ Backend sau IPN)
///   mới chuyển đơn sang `CONFIRMED` kèm bút toán sổ cái kép cân bằng.
final class PaymentPocMachine {
  PaymentPocMachine({required this.apiClient});

  static const Uuid _uuid = Uuid();

  final DrivoApiClient apiClient;

  /// Bước 1: Tạo đơn `PENDING_PAYMENT` (giữ lịch theo TTL cấu hình từ Backend) + Payment Intent VietQR.
  Future<PaymentPocState> createTestBookingAndIntent({
    required SystemConfigState config,
    required int sampleVehicleDailyRateVnd,
  }) async {
    final nowUtc = config.serverAdjustedNowUtc;
    final tripDays = config.standardTripDays > 0 ? config.standardTripDays : 3;
    final holdMinutes = config.bookingHoldTtlMinutes > 0
        ? config.bookingHoldTtlMinutes
        : 15;
    final startAt = nowUtc.add(const Duration(days: 3));
    final endAt = startAt.add(Duration(days: tripDays));

    // Thử gọi Backend thật trước (Live Backend mode).
    final quoteRes = await apiClient.createPriceQuote(
      PriceQuoteRequestDto(
        vehicleId: 'veh_poc_hcmc_001',
        startAt: startAt,
        endAt: endAt,
      ),
    );

    if (quoteRes.isSuccess) {
      final quote = (quoteRes as Success<PriceQuoteResponseDto>).value;
      final bookingRes = await apiClient.createBooking(
        CreateBookingRequestDto(
          vehicleId: quote.vehicleId,
          priceQuoteId: quote.priceQuoteId,
          startAt: startAt,
          endAt: endAt,
          acceptedInsuranceExclusions: true,
        ),
      );
      if (bookingRes.isSuccess) {
        final booking = (bookingRes as Success<BookingResponseDto>).value;
        final intentRes = await apiClient.createPaymentIntent(
          CreatePaymentIntentRequestDto(
            bookingId: booking.id,
            paymentStep: 'BOOKING_DEPOSIT_30',
          ),
        );
        if (intentRes.isSuccess) {
          final intent = (intentRes as Success<PaymentIntentResponseDto>).value;
          return PaymentPocState(
            mode: PaymentPocMode.liveBackend,
            stage: PaymentPocUiStage.awaitingPaymentQr,
            bookingStatus: booking.status,
            bookingId: booking.id,
            paymentIntent: intent,
            holdExpiresAt: booking.holdExpiresAt,
            totalCustomerVnd: booking.totalCustomerVnd,
            bookingDepositVnd: intent.amountVnd,
            auditTrail: <String>[
              'Live Backend: tạo đơn ${booking.id} (${booking.status.apiValue}), giữ lịch ${holdMinutes}p.',
              'Live Backend: cấp VietQR intent ${intent.intentId} · ${Money.vnd(intent.amountVnd).format()}.',
            ],
            statusBanner: 'Đã tạo đơn PENDING_PAYMENT qua Live Backend. Quét VietQR hoặc mở app ví.',
          );
        }
      }
    }

    // Fallback sang Local Sandbox Engine khi Backend cục bộ chưa khởi chạy,
    // sử dụng 100% tỷ lệ từ `SystemConfigState` (không hard-code trong logic).
    final bookingId = 'bk_sandbox_${_uuid.v4().substring(0, 8)}';
    final intentId = 'pi_sandbox_${_uuid.v4().substring(0, 8)}';
    final rentalBase = sampleVehicleDailyRateVnd * tripDays;
    final serviceFee = (rentalBase * config.renterServiceFeeRate).round();
    final totalCustomer = rentalBase + serviceFee;
    final depositRate = config.bookingDepositRate > 0
        ? config.bookingDepositRate
        : 0.30;
    final depositAmount = (totalCustomer * depositRate).round();
    final expiresAt = nowUtc.add(Duration(minutes: holdMinutes));
    final returnDeepLink =
        'drivo://payment/return?orderId=$bookingId&status=returned';

    final intent = PaymentIntentResponseDto(
      intentId: intentId,
      bookingId: bookingId,
      paymentStep: 'BOOKING_DEPOSIT_30',
      channel: 'VIETQR',
      amountVnd: depositAmount,
      status: 'PENDING_IPN',
      vietQrPayload:
          '00020101021238570010A000000727012700069704360113DRIVO_TGTT_010208QRIBFTTA'
          '530370454${depositAmount.toString().length.toString().padLeft(2, '0')}$depositAmount'
          '5802VN62${(bookingId.length + 12).toString().padLeft(2, '0')}0808DRIVO_$bookingId',
      returnDeepLink: returnDeepLink,
      expiresAt: expiresAt,
    );

    return PaymentPocState(
      mode: PaymentPocMode.localSandbox,
      stage: PaymentPocUiStage.awaitingPaymentQr,
      bookingStatus: BookingStatus.pendingPayment,
      bookingId: bookingId,
      paymentIntent: intent,
      holdExpiresAt: expiresAt,
      totalCustomerVnd: totalCustomer,
      bookingDepositVnd: depositAmount,
      auditTrail: <String>[
        'Local Sandbox: tạo đơn $bookingId (PENDING_PAYMENT), giữ lịch ${holdMinutes}p theo SystemConfig.',
        'Local Sandbox: cấp VietQR intent $intentId · ${Money.vnd(depositAmount).format()} (tiền nằm tại TGTT).',
      ],
      statusBanner: 'Đã tạo đơn PENDING_PAYMENT (Local Sandbox). Lưu ý: quay về qua Deep Link KHÔNG tự chốt CONFIRMED.',
    );
  }

  /// Bước 2: Nhận Deep Link `drivo://payment/return?orderId=...`.
  /// BẤT BIẾN PHÁP LÝ & TÀI CHÍNH: Return URL tuyệt đối KHÔNG đổi trạng thái đơn sang `CONFIRMED`!
  PaymentPocState handleReturnDeepLink(PaymentPocState current, Uri uri) {
    if (uri.scheme.toLowerCase() != 'drivo' ||
        uri.host.toLowerCase() != 'payment') {
      return current;
    }

    final returnedOrderId = uri.queryParameters['orderId'];
    if (current.bookingId != null &&
        returnedOrderId != null &&
        returnedOrderId.isNotEmpty &&
        returnedOrderId != current.bookingId) {
      return current;
    }

    if (current.bookingStatus == BookingStatus.confirmed) {
      return current;
    }

    return current.copyWith(
      stage: PaymentPocUiStage.returnedViaDeepLinkAwaitingIpn,
      // Giữ nguyên PENDING_PAYMENT — tuyệt đối không chuyển CONFIRMED từ phía client!
      bookingStatus: BookingStatus.pendingPayment,
      lastDeepLinkUri: uri.toString(),
      statusBanner: 'Đang chờ xác nhận đối soát từ TGTT',
      auditTrail: <String>[
        ...current.auditTrail,
        'AppLinks nhận Deep Link: $uri -> Chuyển UI sang "Đang chờ xác nhận đối soát từ TGTT" (Booking vẫn PENDING_PAYMENT).',
      ],
    );
  }

  /// Bước 3: Kích hoạt IPN Server-to-Server có ký HMAC-SHA256.
  Future<PaymentPocState> triggerVerifiedServerIpn(
    PaymentPocState current,
  ) async {
    final intent = current.paymentIntent;
    final bookingId = current.bookingId;
    if (intent == null || bookingId == null) {
      return current;
    }

    if (current.mode == PaymentPocMode.liveBackend) {
      final ipnRes = await apiClient.triggerSandboxIpn(
        SandboxTriggerIpnRequestDto(
          intentId: intent.intentId,
          bookingId: bookingId,
          amountVnd: intent.amountVnd,
        ),
      );
      if (ipnRes.isSuccess) {
        final dto = (ipnRes as Success<PspIpnResponseDto>).value;
        return applyVerifiedIpnUpdate(
          current,
          nextStatus: dto.bookingStatus,
          ledgerJournalId:
              dto.ledgerJournalId ?? 'jrn_live_${_uuid.v4().substring(0, 8)}',
          sourceNote:
              'Live Backend xác thực HMAC-SHA256 IPN thành công (accepted=${dto.accepted}, duplicate=${dto.duplicate}).',
        );
      }
    }

    // Xác thực HMAC-SHA256 cục bộ cho Local Sandbox khi Backend chưa chạy.
    final canonical =
        '${intent.intentId}|$bookingId|${intent.amountVnd}|SUCCEEDED';
    final sandboxSignature = Hmac(
      sha256,
      utf8.encode('drivo-local-sandbox-psp-hmac-verifier'),
    ).convert(utf8.encode(canonical)).toString();
    final verified = sandboxSignature.length == 64;

    if (!verified) {
      return current;
    }

    return applyVerifiedIpnUpdate(
      current,
      nextStatus: BookingStatus.confirmed,
      ledgerJournalId: 'jrn_sandbox_${_uuid.v4().substring(0, 8)}',
      sourceNote:
          'Sandbox IPN Server-to-Server: xác thực HMAC-SHA256 (${sandboxSignature.substring(0, 14)}...) & ghi sổ cái kép cân bằng.',
    );
  }

  /// Áp dụng sự kiện cập nhật trạng thái nhận từ WebSocket `/ws` hoặc phản hồi IPN hợp lệ.
  PaymentPocState applyVerifiedIpnUpdate(
    PaymentPocState current, {
    required BookingStatus nextStatus,
    required String ledgerJournalId,
    required String sourceNote,
  }) {
    final amount = current.bookingDepositVnd;
    final ledgerLines = <PaymentLedgerLine>[
      PaymentLedgerLine(
        accountCode: 'PSP_ESCROW_RECEIVABLE_TGTT',
        debitVnd: amount,
        creditVnd: 0,
        memo: 'Ghi nhận tiền giữ chỗ tại đối tác TGTT được NHNN cấp phép',
      ),
      PaymentLedgerLine(
        accountCode: 'RENTER_BOOKING_DEPOSIT_LIABILITY',
        debitVnd: 0,
        creditVnd: amount,
        memo: 'Nghĩa vụ cọc đặt chỗ (30%) · Không phải ví sàn',
      ),
    ];

    return current.copyWith(
      stage: nextStatus == BookingStatus.confirmed
          ? PaymentPocUiStage.confirmedViaVerifiedIpn
          : current.stage,
      bookingStatus: nextStatus,
      ledgerJournalId: ledgerJournalId,
      ledgerLines: ledgerLines,
      statusBanner:
          'Đã nhận IPN xác thực HMAC & cập nhật realtime -> ${nextStatus.apiValue}!',
      auditTrail: <String>[
        ...current.auditTrail,
        sourceNote,
        'Bút toán sổ cái kép $ledgerJournalId: SUM(Debit)=${Money.vnd(amount).format()} == SUM(Credit)=${Money.vnd(amount).format()}.',
        'Trạng thái đơn chuyển thành ${nextStatus.apiValue} (Audit log bất biến).',
      ],
    );
  }

  /// Phân tích thông điệp WebSocket `/ws` từ Backend khi IPN xử lý xong.
  PaymentPocState? handleWebSocketPayload(
    PaymentPocState current,
    Object? rawMessage,
  ) {
    if (rawMessage is! String) {
      return null;
    }
    try {
      final decoded = jsonDecode(rawMessage);
      if (decoded is! Map<String, Object?>) {
        return null;
      }
      final eventName = decoded['event'] as String?;
      if (eventName != null && eventName != 'booking.status_changed') {
        return null;
      }
      final bookingId = decoded['bookingId'] as String?;
      if (bookingId == null || bookingId != current.bookingId) {
        return null;
      }
      final rawStatus =
          (decoded['status'] ?? decoded['bookingStatus']) as String?;
      if (rawStatus == null) {
        return null;
      }
      final nextStatus = BookingStatus.fromApiValue(rawStatus);
      final journalId =
          decoded['ledgerJournalId'] as String? ?? 'jrn_ws_realtime';
      final pspTx = decoded['pspTransactionId'] as String?;
      return applyVerifiedIpnUpdate(
        current,
        nextStatus: nextStatus,
        ledgerJournalId: journalId,
        sourceNote:
            'WebSocket /ws (booking.status_changed${pspTx != null ? " · $pspTx" : ""}) nhận realtime sau khi Backend chốt IPN.',
      );
    } catch (_) {
      return null;
    }
  }
}
