import 'dart:convert';

// Existing locked test dependency.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/l10n/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _presetIdentity(FractalPreset preset) => {
      'id': preset.id,
      'name': preset.name,
      'params': preset.params,
      'view': preset.toJson()['view'],
    };

void main() {
  test('registry modules preserve their pre-refactor catalog identity', () {
    final l10n = AppLocalizationsEn();
    final dump = ModuleRegistry().modules.map((module) {
      return jsonEncode({
        'id': module.id,
        'name': module.displayName(l10n),
        'shaderAsset': module.shaderAsset,
        'dimension': module.dimension.name,
        'parameters': [
          for (final parameter in module.parameters)
            {
              'id': parameter.id,
              'label': parameter.label(l10n),
              'type': parameter.type.name,
              'min': parameter.min,
              'max': parameter.max,
              'step': parameter.step,
              'defaultValue': parameter.defaultValue,
              'options': [for (final option in parameter.options) option.value],
            },
        ],
        'defaultPreset': _presetIdentity(module.defaultPreset),
        'builtInPresets': module.builtInPresets.map(_presetIdentity).toList(),
      });
    }).join('\n');

    // Captured from main at 305551067808d7229f62f62d50af25d9ccd44293.
    expect(
      sha256.convert(utf8.encode(dump)).toString(),
      '4ac53ff849db3bf01a4956fbb58533a0fdd59c2db3a160f22280802c8369339e',
    );
  });
}
