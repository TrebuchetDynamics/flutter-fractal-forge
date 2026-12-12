import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/features/settings/third_party_credits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Flutter bundles the native audio licence texts for About', () async {
    final notices = {
      'SoLoud engine bundled in flutter_soloud 5.5.2':
          'Copyright (c) 2013-2018 Jari Komppa',
      'PFFFT': 'Redistributions in binary form must reproduce',
      'Signalsmith Stretch': 'Copyright (c) 2022 Geraint Luff',
      'Signalsmith Linear': 'Copyright (c) 2025 Signalsmith Audio',
      'Ooura FFT': 'Please refer to this package',
      'smbPitchShift': 'notice and this license appear in all source copies',
    };
    // The test binding disables the SDK's default licence collector. Read
    // the build-generated asset that ServicesBinding registers in the app.
    final asset = await rootBundle.load('NOTICES.Z');
    final bytes = asset.buffer.asUint8List(
      asset.offsetInBytes,
      asset.lengthInBytes,
    );
    final entries = utf8.decode(gzip.decode(bytes)).split('\n${'-' * 80}\n');
    // A package-level NOTICES takes precedence over its LICENSE in Flutter.
    final appLicence = File('LICENSE').readAsStringSync().trimRight();
    final appEntry = entries.singleWhere(
      (entry) =>
          entry.split('\n\n').first.split('\n').contains('flutter_fractals'),
    );
    expect(
      appEntry.substring(appEntry.indexOf('\n\n') + 2).trimRight(),
      appLicence,
    );
    for (final MapEntry(key: work, value: notice) in notices.entries) {
      final match = entries.where((entry) => entry.startsWith('$work\n\n'));
      expect(match, hasLength(1), reason: work);
      expect(match.single, contains(notice), reason: work);
    }
  });

  test('registers exactly one complete credit per bundled notices row', () async {
    final registry = File('THIRD_PARTY_NOTICES.md')
        .readAsStringSync()
        .split('<!-- registry:start -->')[1]
        .split('<!-- registry:end -->')[0];
    final rows = RegExp(
      r'^\| ([a-z][a-z0-9-]+) \| ([^\n]+) \| ([^\n]+) \| ([^\n]+) \| ([^\n]+) \| ([^\n]+) \| ([^\n]+) \|$',
      multiLine: true,
    ).allMatches(registry).toList();
    expect(rows, isNotEmpty);

    final originalCount = await LicenseRegistry.licenses.length;
    await registerThirdPartyCredits();
    await registerThirdPartyCredits(); // Reopening the page must not duplicate credits.
    final entries = await LicenseRegistry.licenses.toList();
    expect(entries, hasLength(originalCount + rows.length));

    for (final row in rows) {
      final title = row[3]!;
      final credit = entries.singleWhere(
        (entry) => entry.packages.contains(title),
      );
      expect(credit, isA<LicenseEntryWithLineBreaks>());
      expect(credit.packages, [title]);
      final paragraph = credit.paragraphs.single.text;
      for (var field = 4; field <= 7; field++) {
        expect(paragraph, contains(row[field]!), reason: row[1]);
      }
      if (row[1] == 'flutter-ink-sparkle') {
        expect(paragraph, contains('The Flutter Authors'));
        expect(paragraph, contains('BSD-3-Clause'));
      }
    }
  });
}
