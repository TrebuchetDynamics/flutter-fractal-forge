import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const directory = 'docs/store_listing';
  for (final name in ['play-promo.mp4', 'play-promo-first-frame.png']) {
    test('$name matches the Play promo provenance', () async {
      final file = File('$directory/$name');
      expect(file.existsSync(), isTrue, reason: 'Missing Play asset: $name');
      if (name.endsWith('.mp4')) {
        expect(await file.length(), lessThanOrEqualTo(10000000),
            reason: 'A larger video must be kept out of Git.');
      }
      final provenance = await File('$directory/PLAY_PROMO.md').readAsLines();
      final row =
          provenance.singleWhere((line) => line.startsWith('| `$name`'));
      final digest = await sha256.bind(file.openRead()).first;
      expect(row, contains('`$digest`'));
    });
  }
}
