import 'dart:convert';
import 'dart:io';

import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

File _locateArb(String filename) {
  final candidates = <String>[
    'lib/l10n/$filename',
    'packages/drivo_l10n/lib/l10n/$filename',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      return file;
    }
  }
  throw StateError('Cannot locate $filename from ${Directory.current.path}');
}

Map<String, Object?> _loadArbMap(String filename) {
  final raw = jsonDecode(_locateArb(filename).readAsStringSync());
  return (raw as Map<Object?, Object?>).map<String, Object?>(
    (key, value) => MapEntry(key.toString(), value),
  );
}

Set<String> _messageKeys(Map<String, Object?> arb) {
  return arb.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  group('drivo_l10n ARB parity & compliance (vi <-> en)', () {
    test('app_vi.arb and app_en.arb have identical key sets (0 missing keys, 0 empty values)', () {
      final viMap = _loadArbMap('app_vi.arb');
      final enMap = _loadArbMap('app_en.arb');

      expect(viMap['@@locale'], 'vi');
      expect(enMap['@@locale'], 'en');

      final viKeys = _messageKeys(viMap);
      final enKeys = _messageKeys(enMap);

      final missingInEn = viKeys.difference(enKeys);
      final missingInVi = enKeys.difference(viKeys);

      expect(
        missingInEn,
        isEmpty,
        reason: 'Missing keys in app_en.arb: ${missingInEn.join(', ')}',
      );
      expect(
        missingInVi,
        isEmpty,
        reason: 'Missing keys in app_vi.arb: ${missingInVi.join(', ')}',
      );
      expect(viKeys.length, greaterThanOrEqualTo(110));

      for (final key in viKeys) {
        final viVal = viMap[key];
        final enVal = enMap[key];
        expect(
          viVal,
          isA<String>(),
          reason: 'Key $key in app_vi.arb must be a String',
        );
        expect(
          enVal,
          isA<String>(),
          reason: 'Key $key in app_en.arb must be a String',
        );
        expect(
          (viVal! as String).trim(),
          isNotEmpty,
          reason: 'Key $key in app_vi.arb must not be empty',
        );
        expect(
          (enVal! as String).trim(),
          isNotEmpty,
          reason: 'Key $key in app_en.arb must not be empty',
        );
      }
    });

    test('ARB files contain zero banned marketing, wallet, motorbike, or free V-Green terms', () {
      final viRaw = _locateArb('app_vi.arb').readAsStringSync().toLowerCase();
      final enRaw = _locateArb('app_en.arb').readAsStringSync().toLowerCase();

      const forbiddenVi = <String>[
        'giá cuối',
        'tuyệt đối',
        '0 rủi ro',
        'ví chủ xe',
        'nạp ví',
        'ví drivo',
        'sạc miễn phí v-green',
        'miễn phí sạc v-green',
        'xe máy',
        'mô tô',
      ];
      for (final term in forbiddenVi) {
        expect(
          viRaw.contains(term),
          isFalse,
          reason: 'Forbidden Vietnamese term "$term" found in app_vi.arb',
        );
      }

      const forbiddenEn = <String>[
        'wallet',
        'motorbike',
        'scooter',
        'free v-green',
        'zero risk',
      ];
      for (final term in forbiddenEn) {
        expect(
          enRaw.contains(term),
          isFalse,
          reason: 'Forbidden English term "$term" found in app_en.arb',
        );
      }
    });

    test(
      'DrivoL10n and generated DrivoAppLocalizations resolve both vi and en',
      () {
        final viL10n = DrivoL10n.forLocale(DrivoLocales.vi);
        final enL10n = DrivoL10n.forLocale(DrivoLocales.en);

        expect(viL10n.appTitle, 'Drivo');
        expect(enL10n.appTitle, 'Drivo');
        expect(viL10n.digitalKeyTitle, contains('Chìa khóa số'));
        expect(enL10n.digitalKeyTitle, contains('Digital Key'));
        expect(viL10n.passportBookChauffeurCta, isNotEmpty);
        expect(enL10n.passportBookChauffeurCta, 'Book Chauffeur Service');
        expect(viL10n.contractTemplateTitle, isNotEmpty);
        expect(enL10n.contractTemplateTitle, isNotEmpty);
        expect(viL10n.handoverTemplateTitle, isNotEmpty);
        expect(enL10n.handoverTemplateTitle, isNotEmpty);
        expect(viL10n.insuranceExclusionsTemplateTitle, isNotEmpty);
        expect(enL10n.insuranceExclusionsTemplateTitle, isNotEmpty);

        final genVi = lookupDrivoAppLocalizations(const Locale('vi'));
        final genEn = lookupDrivoAppLocalizations(const Locale('en'));
        expect(genVi.digitalKeyTitle, viL10n.digitalKeyTitle);
        expect(genEn.digitalKeyTitle, enL10n.digitalKeyTitle);
      },
    );
  });
}
