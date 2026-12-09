import 'package:flutter/widgets.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('section header label pluralizes in English', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(l10n.semanticSectionHeader('Julia', 1), 'Julia section, 1 fractal');
    expect(
        l10n.semanticSectionHeader('Julia', 5), 'Julia section, 5 fractals');
  });

  test('section header label pluralizes in Spanish', () {
    final l10n = lookupAppLocalizations(const Locale('es'));
    expect(l10n.semanticSectionHeader('Julia', 1), 'Sección Julia, 1 fractal');
    expect(
        l10n.semanticSectionHeader('Julia', 5), 'Sección Julia, 5 fractales');
  });
}
