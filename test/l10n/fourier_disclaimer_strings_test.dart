import 'package:flutter/material.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Fourier finite experiment disclaimer is localized in Spanish', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final es = lookupAppLocalizations(const Locale('es'));

    expect(es.fourierFiniteDisclaimer, isNot(en.fourierFiniteDisclaimer));
    expect(
      es.fourierFiniteDisclaimer,
      'Experimento numérico finito, no una demostración matemática.',
    );
  });
}
