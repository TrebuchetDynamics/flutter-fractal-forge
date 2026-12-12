import 'dart:convert';

// Existing locked test dependency.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/l10n/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _presetIdentity(FractalPreset preset) {
  final params = {...preset.params};
  // #580 adds a zero-default slice without changing any retained values.
  if (preset.moduleId == 'quaternion_julia_3d') {
    expect(params.remove('sliceW'), 0.0);
  }
  return {
    'id': preset.id,
    'name': preset.name,
    'params': params,
    'view': preset.toJson()['view'],
  };
}

// Modules added after the capture below. They are not part of the refactor
// this test protects, so leave them out of the pinned dump.
const _addedAfterCapture = {
  // Sculpture gallery batch 4.
  'sculpture_coiled_coil',
  'sculpture_puzzle_ball',
  'sculpture_pythagoras_cube_tree',
  'sculpture_recursive_aqueduct',
  'sculpture_recursive_cube_frame',
  'sculpture_snow_crystal',
  // Curved chaos games.
  'curved_chaos_game_curvature',
  'curved_chaos_game_hyperbolic',
  'curved_chaos_game_spherical',
  // Fractal art gallery batch 5.
  'art_ford_circles',
  'art_ford_circles_disc',
  'art_fractal_spirograph',
  'art_h_tree',
  'art_hitomezashi_stitching',
  'art_hyperbolic_tiling',
  'art_modular_times_table',
  // Fourier visualization.
  'epicycles',
  // 4D visualization.
  'tesseract',
  // Viewer-local image feedback.
  'feedback_loop',
};

void main() {
  test('registry modules preserve their pre-refactor catalog identity', () {
    final l10n = AppLocalizationsEn();
    final dump = ModuleRegistry()
        .modules
        .where((module) => !_addedAfterCapture.contains(module.id))
        .map((module) {
      final defaultPreset = _presetIdentity(module.defaultPreset);
      if (module.id == 'mandelbrot') {
        // #578 supersedes only the opening palette, not the captured identity.
        final params = defaultPreset['params'] as Map<String, Object>;
        expect(params['colorScheme'], 19);
        final palette =
            module.parameters.singleWhere((p) => p.id == 'colorScheme');
        expect(palette.defaultValue, 19);
        defaultPreset['params'] = {...params, 'colorScheme': 1};
      } else if (module.id == 'barnsley_fern') {
        // #232 supersedes only these three fields. Check their new values,
        // then restore the captured values for the historical hash comparison.
        final view = defaultPreset['view'] as Map<String, Object?>;
        expect((view['panX'], view['panY'], view['zoom']), (0.016, 0.465, 0.91),
            reason: 'Barnsley Fern default framing');
        view
          ..['panX'] = 0.0
          ..['panY'] = 0.2
          ..['zoom'] = 0.7241176470588235;
      } else if (module.id == 'mandelbox') {
        // #346 changes only the default camera. Retain the historical hash.
        final view = defaultPreset['view'] as Map<String, Object?>;
        expect((view['zoom'], view['rotX'], view['rotY']), (0.162, 0.35, 0.0),
            reason: 'Mandelbox default framing');
        view
          ..['zoom'] = 0.55
          ..['rotX'] = 0.3
          ..['rotY'] = -0.4;
      } else if (module.id == 'mandelbulb') {
        // #417 supersedes only the default zoom, not the captured identity.
        final view = defaultPreset['view'] as Map<String, Object?>;
        expect(view['zoom'], 1.72, reason: 'Mandelbulb default framing');
        view['zoom'] = 1.15;
      } else if (module.id == 'sierpinski_triangle') {
        // #337 changes only the default view, not Classic or catalog identity.
        final view = defaultPreset['view'] as Map<String, Object?>;
        expect((
          view['panX'],
          view['panY'],
          view['zoom']
        ), (
          0.0,
          0.7216878364870323,
          0.9
        ), reason: 'Sierpinski Triangle default framing');
        view
          ..['panX'] = -0.7941176470588236
          ..['panY'] = 0.08078431372549018
          ..['zoom'] = 0.7947058823529412;
      }
      return jsonEncode({
        'id': module.id,
        'name': module.displayName(l10n),
        'shaderAsset': module.shaderAsset,
        'dimension': module.dimension.name,
        'parameters': [
          for (final parameter in module.parameters)
            if (!(module.id == 'quaternion_julia_3d' && parameter.id == 'sliceW'))
            {
              'id': parameter.id,
              'label': parameter.label(l10n),
              'type': parameter.type.name,
              'min': parameter.min,
              'max': parameter.max,
              'step': parameter.step,
              'defaultValue':
                  module.id == 'mandelbrot' && parameter.id == 'colorScheme'
                      ? 1
                      : parameter.defaultValue,
              'options': [for (final option in parameter.options) option.value],
            },
        ],
        'defaultPreset': defaultPreset,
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
