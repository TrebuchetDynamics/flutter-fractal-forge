import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/palette/built_in_palette_names.dart';
import 'package:flutter_fractals/core/modules/common_params.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';

void main() {
  group('CommonFractalParams', () {
    test(
        'builds standard escape-time iteration parameter without changing schema',
        () {
      final parameter = CommonFractalParams.iterations(defaultValue: 160);

      expect(parameter.id, 'iterations');
      expect(parameter.type, FractalParamType.integer);
      expect(parameter.min, 20);
      expect(parameter.max, 5000);
      expect(parameter.step, 1);
      expect(parameter.defaultValue, 160);
    });

    test(
        'builds standard escape-time bailout parameter without changing schema',
        () {
      final parameter = CommonFractalParams.bailout(defaultValue: 4.0);

      expect(parameter.id, 'bailout');
      expect(parameter.type, FractalParamType.float);
      expect(parameter.min, 2.0);
      expect(parameter.max, 8.0);
      expect(parameter.step, 0.1);
      expect(parameter.defaultValue, 4.0);
    });

    test(
        'builds four-palette 3D color scheme parameter without changing options',
        () {
      final parameter = CommonFractalParams.colorScheme4(defaultValue: 0);

      expect(parameter.id, 'colorScheme');
      expect(parameter.type, FractalParamType.enumeration);
      expect(parameter.min, 0);
      expect(parameter.max, 3);
      expect(parameter.step, 1);
      expect(parameter.defaultValue, 0);
      expect(parameter.options.map((option) => option.value), [0, 1, 2, 3]);
    });

    test('builds color count parameter for palette sampler modules', () {
      final parameter = CommonFractalParams.colorCount();

      expect(parameter.id, 'colorCount');
      expect(parameter.type, FractalParamType.integer);
      expect(parameter.min, 2);
      expect(parameter.max, 64);
      expect(parameter.defaultValue, 64);
    });

    test('builds descriptive labels for all 64 color scheme options', () {
      final parameter = CommonFractalParams.colorScheme64(defaultValue: 0);
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(parameter.options, hasLength(64));
      expect(parameter.options[4].label(l10n), 'Phoenix');
      expect(parameter.options[5].label(l10n), 'Viridis Depth');
      expect(parameter.options[7].label(l10n), 'Cividis');
      expect(parameter.options[8].label(l10n), 'Rainbow');
      expect(parameter.options[12].label(l10n), 'Blue / Orange / Yellow');
      expect(parameter.options[49].label(l10n), 'Green / Blue (50)');
      expect(parameter.options.map((option) => option.value),
          List.generate(64, (index) => index));
      expect(parameter.options[50].label(l10n), 'Fire relief 1');
      expect(parameter.options[63].label(l10n), 'Ocean relief 4');
      expect(
        parameter.options.map((option) => option.label(l10n)),
        isNot(contains(startsWith('Palette '))),
      );
    });

    test('localizes relief color scheme options in Spanish', () {
      final parameter = CommonFractalParams.colorScheme64(defaultValue: 0);
      final l10n = lookupAppLocalizations(const Locale('es'));

      expect(parameter.options[50].label(l10n), 'Relieve Fuego 1');
      expect(parameter.options[63].label(l10n), 'Relieve Océano 4');
    });
  });

  group('BuiltInPaletteNames', () {
    for (final locale in [const Locale('en'), const Locale('es')]) {
      test('all 64 labels are distinct and angle-free in $locale', () {
        final l10n = lookupAppLocalizations(locale);
        final labels = List.generate(
          64,
          (index) => BuiltInPaletteNames.name(index, l10n: l10n),
        );

        expect(labels.toSet(), hasLength(64));
        expect(labels, everyElement(isNot(contains('°'))));
      });
    }

    test('counts relief palettes per base and defaults to English', () {
      expect(BuiltInPaletteNames.name(50), 'Fire relief 1');
      expect(BuiltInPaletteNames.name(52), 'Psychedelic relief 1');
      expect(BuiltInPaletteNames.name(53), 'Grayscale relief 1');
      expect(BuiltInPaletteNames.name(54), 'Fire relief 2');
      expect(BuiltInPaletteNames.name(58), 'Fire relief 3');
      expect(BuiltInPaletteNames.name(62), 'Fire relief 4');
      expect(BuiltInPaletteNames.name(63), 'Ocean relief 4');
    });

    test('preserves the legacy names used in persisted palette IDs', () {
      expect(BuiltInPaletteNames.legacyName(50), 'Relief 0° Fire');
      expect(BuiltInPaletteNames.legacyName(63), 'Relief 180° Ocean');
    });
  });
}
