import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/features/settings/third_party_credits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('registers exactly one complete credit per bundled notices row',
      () async {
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
      final credit =
          entries.singleWhere((entry) => entry.packages.contains(title));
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
