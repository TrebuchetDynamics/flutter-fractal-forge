import 'package:flutter/widgets.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catalog results count pluralizes in English', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(l10n.catalogResultsCount(1), '1 result');
    expect(l10n.catalogResultsCount(5), '5 results');
  });

  test('catalog results count pluralizes in Spanish', () {
    final l10n = lookupAppLocalizations(const Locale('es'));
    expect(l10n.catalogResultsCount(1), '1 resultado');
    expect(l10n.catalogResultsCount(5), '5 resultados');
  });
}
