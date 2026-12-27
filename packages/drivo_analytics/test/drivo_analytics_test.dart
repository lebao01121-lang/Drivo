import 'package:drivo_analytics/drivo_analytics.dart';
import 'package:test/test.dart';

void main() {
  group('PiiRedactor (Law 91/2025)', () {
    test('che toàn bộ CCCD, SĐT, email, biển số, JWT/Bearer, OTP, PIN, TK ngân hàng và map lồng nhau', () {
      const sampleJwt =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ1c3JfMTIzNDU2In0.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';

      final redacted = PiiRedactor.sanitizeMap(<String, Object?>{
        'cccd': '079200012345',
        'passport_number': 'P88492014',
        'tax_id': '0316543210',
        'phone_number': '0901234567',
        'one_time_pin': '684921',
        'bank_account': '19036888999',
        'authorization': 'Bearer $sampleJwt',
        'summary':
            'Khách a.nguyen@drivo.vn lái xe 51K-882.19 gọi 0912345678 với $sampleJwt',
        'nested': <String, Object?>{
          'gplx': '790198001234',
          'note': 'Email phụ test@company.vn và biển số 30K-991.08',
        },
        'items': <Object?>[
          <String, Object?>{'otp': '123456', 'safe': 'booking_confirmed'},
        ],
      });

      expect(redacted['cccd'], '[REDACTED]');
      expect(redacted['passport_number'], '[REDACTED]');
      expect(redacted['tax_id'], '[REDACTED]');
      expect(redacted['phone_number'], '[REDACTED]');
      expect(redacted['one_time_pin'], '[REDACTED]');
      expect(redacted['bank_account'], '[REDACTED]');
      expect(redacted['authorization'], '[REDACTED]');

      final summary = redacted['summary']! as String;
      expect(summary, isNot(contains('a.nguyen@drivo.vn')));
      expect(summary, isNot(contains('51K-882.19')));
      expect(summary, isNot(contains('0912345678')));
      expect(summary, isNot(contains(sampleJwt)));
      expect(summary, contains('[REDACTED_EMAIL]'));
      expect(summary, contains('[REDACTED_PLATE]'));
      expect(summary, contains('[REDACTED_NUMBER]'));
      expect(summary, contains('[REDACTED_TOKEN]'));

      final nested = redacted['nested']! as Map<String, Object?>;
      expect(nested['gplx'], '[REDACTED]');
      expect(nested['note'], isNot(contains('test@company.vn')));
      expect(nested['note'], isNot(contains('30K-991.08')));

      final items = redacted['items']! as List<Object?>;
      final firstItem = items.first! as Map<String, Object?>;
      expect(firstItem['otp'], '[REDACTED]');
      expect(firstItem['safe'], 'booking_confirmed');
    });
  });

  group('DrivoSafeLogger & RedactingAnalyticsTracker', () {
    test('tắt hoàn toàn console output khi isReleaseMode == true', () {
      final emitted = <String>[];
      final releaseLogger = DrivoSafeLogger(
        tag: 'DrivoRelease',
        isReleaseMode: true,
        consoleSink: emitted.add,
      );

      releaseLogger.debug('Debug PII 0901234567');
      releaseLogger.info(
        'Info a@b.vn',
        context: <String, Object?>{'cccd': '079200012345'},
      );
      releaseLogger.warning('Warning 51K-882.19');
      releaseLogger.error('Critical error', error: StateError('079200012345'));

      expect(emitted, isEmpty);
    });

    test('ở chế độ debug vẫn che 100% PII trước khi xuất log', () {
      final emitted = <String>[];
      final debugLogger = DrivoSafeLogger(
        tag: 'DrivoDebug',
        isReleaseMode: false,
        consoleSink: emitted.add,
      );

      debugLogger.info(
        'Khách 0901234567 email khach@drivo.vn',
        context: <String, Object?>{'cccd': '079200012345', 'screen': 'EKYC'},
      );

      expect(emitted, hasLength(1));
      expect(emitted.single, isNot(contains('0901234567')));
      expect(emitted.single, isNot(contains('079200012345')));
      expect(emitted.single, isNot(contains('khach@drivo.vn')));
      expect(emitted.single, contains('EKYC'));
    });

    test('RedactingAnalyticsTracker xếp hàng và che PII 100% cho cả Event và Crashlytics Error, tắt console ở release', () async {
      final consoleLines = <String>[];
      final dispatchedEvents = <RedactedAnalyticsEvent>[];
      final dispatchedErrors = <RedactedErrorReport>[];

      final tracker = RedactingAnalyticsTracker(
        isReleaseMode: true,
        logger: DrivoSafeLogger(
          isReleaseMode: true,
          consoleSink: consoleLines.add,
        ),
        onEventDispatched: dispatchedEvents.add,
        onErrorDispatched: dispatchedErrors.add,
      );

      tracker.trackEvent(
        'payment_checkout_0901234567',
        parameters: <String, Object?>{
          'cccd': '079200012345',
          'email': 'renter@drivo.vn',
          'booking_id': 'bk_001',
        },
      );
      tracker.recordError(
        StateError('Failed for user 0901234567 email renter@drivo.vn'),
        StackTrace.fromString('at Payment(phone=0901234567)'),
        reason: 'FlutterError_079200012345',
      );

      // Chưa flush -> nằm trong hàng đợi, không chặn startup và không in console ở release.
      expect(tracker.pendingEvents, hasLength(1));
      expect(tracker.pendingErrors, hasLength(1));
      expect(dispatchedEvents, isEmpty);
      expect(consoleLines, isEmpty);

      final flushedCount = await tracker.flushPendingReports();
      expect(flushedCount, 2);
      expect(tracker.isInitialized, isTrue);
      expect(dispatchedEvents, hasLength(1));
      expect(dispatchedErrors, hasLength(1));

      final ev = dispatchedEvents.single;
      expect(ev.name, isNot(contains('0901234567')));
      expect(ev.parameters['cccd'], '[REDACTED]');
      expect(ev.parameters['email'], '[REDACTED]');
      expect(ev.parameters['booking_id'], 'bk_001');

      final err = dispatchedErrors.single;
      expect(err.errorMessage, isNot(contains('0901234567')));
      expect(err.errorMessage, isNot(contains('renter@drivo.vn')));
      expect(err.stackTrace, isNot(contains('0901234567')));
      expect(err.reason, isNot(contains('079200012345')));
      expect(consoleLines, isEmpty);
    });
  });
}
