import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Google Play listing links carry the campaign for their source', () {
    const sources = {
      'web/landing.html': (source: 'website', medium: 'landing'),
      'README.md': (source: 'github', medium: 'readme'),
    };
    final listingUrl = RegExp(
      r'''https://play\.google\.com/store/apps/details\?[^"'<>\s)]+''',
    );

    for (final MapEntry(key: path, value: campaign) in sources.entries) {
      final links = listingUrl.allMatches(File(path).readAsStringSync());
      expect(links, isNotEmpty,
          reason: '$path has no Google Play listing link');

      for (final match in links) {
        final href = match[0]!;
        final params = Uri.parse(href.replaceAll('&amp;', '&')).queryParameters;
        expect(params['id'], 'com.trebuchetdynamics.fractal.forge',
            reason: path);
        expect(
          params['referrer'],
          'utm_source=${campaign.source}&utm_medium=${campaign.medium}'
          '&utm_campaign=get-it-on-play',
          reason: '$path: invalid or missing campaign referrer in $href',
        );
      }
    }
  });
}
