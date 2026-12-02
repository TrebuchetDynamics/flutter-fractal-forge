import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_fractals/core/modules/builders/escape_time_catalog.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guards the Curved Chaos Games: identity, the curvature slider, a Dart
/// mirror of the shader's gyrovector step, and render health of each default.
const _shader = 'shaders/ifs_and_geometric/curved_chaos_game_gpu.frag';
const _ids = {
  'curved_chaos_game_hyperbolic',
  'curved_chaos_game_spherical',
  'curved_chaos_game_curvature',
};

// Mirror of tanK / atanK / mobiusAdd in the shader (points as (x, y)).
double _tanK(double u, double k) => k > 1e-4
    ? math.tan(math.sqrt(k) * u) / math.sqrt(k)
    : k < -1e-4
        ? _tanh(math.sqrt(-k) * u) / math.sqrt(-k)
        : u;
double _atanK(double u, double k) => k > 1e-4
    ? math.atan(math.sqrt(k) * u) / math.sqrt(k)
    : k < -1e-4
        ? _atanh(math.sqrt(-k) * u) / math.sqrt(-k)
        : u;
double _tanh(double x) => (math.exp(2 * x) - 1) / (math.exp(2 * x) + 1);
double _atanh(double x) => 0.5 * math.log((1 + x) / (1 - x));

(double, double) _add((double, double) x, (double, double) y, double k) {
  final xy = x.$1 * y.$1 + x.$2 * y.$2;
  final x2 = x.$1 * x.$1 + x.$2 * x.$2;
  final y2 = y.$1 * y.$1 + y.$2 * y.$2;
  final a = 1 - 2 * k * xy - k * y2, b = 1 + k * x2;
  final den = 1 - 2 * k * xy + k * k * x2 * y2;
  return ((a * x.$1 + b * y.$1) / den, (a * x.$2 + b * y.$2) / den);
}

(double, double) _scale(double s, (double, double) w, double k) {
  final r = math.sqrt(w.$1 * w.$1 + w.$2 * w.$2);
  if (r < 1e-12) return w;
  final f = _tanK(s * _atanK(r, k), k) / r;
  return (w.$1 * f, w.$2 * f);
}

/// The forward chaos-game jump: `jump` of the way from [x] toward [v].
(double, double) _jump((double, double) x, (double, double) v, double jump,
        double k) =>
    _add(v, _scale(1 - jump, _add((-v.$1, -v.$2), x, k), k), k);

/// The shader's inverse step: scale the distance from [v] by 1 / (1 - jump).
(double, double) _undo((double, double) z, (double, double) v, double jump,
        double k) =>
    _add(v, _scale(1 / (1 - jump), _add((-v.$1, -v.$2), z, k), k), k);

double _dist((double, double) a, (double, double) b, double k) {
  final w = _add((-a.$1, -a.$2), b, k);
  return 2 * _atanK(math.sqrt(w.$1 * w.$1 + w.$2 * w.$2), k);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final registry = ModuleRegistry();
  final entries =
      escapeTimeCatalog.where((e) => e.shaderAsset == _shader).toList();

  test('exactly the three chaos games use the shared shader', () {
    expect(entries.map((e) => e.id).toSet(), _ids);
    expect(File('pubspec.yaml').readAsStringSync(), contains('- $_shader'));
    for (final e in entries) {
      final params = e.extraParams.map((p) => p.id).toList();
      expect(params.take(3), ['chaosVertices', 'chaosJump', 'chaosSpread']);
      expect(params.contains('chaosCurvature'),
          e.id == 'curved_chaos_game_curvature',
          reason: 'only the curvature entry exposes curvature');
    }
  });

  group('gyrovector step mirror', () {
    for (final k in [-1.0, -0.4, 0.0, 0.5, 1.0]) {
      test('jump then undo returns the point (kappa $k)', () {
        const v = (0.0, 0.45), x = (0.2, -0.1);
        final y = _jump(x, v, 0.6, k);
        final back = _undo(y, v, 0.6, k);
        expect(back.$1, closeTo(x.$1, 1e-9));
        expect(back.$2, closeTo(x.$2, 1e-9));
        // The jump lands on the geodesic: distances add up and shrink by 0.4.
        expect(_dist(y, v, k), closeTo(0.4 * _dist(x, v, k), 1e-9));
        expect(_dist(x, y, k) + _dist(y, v, k), closeTo(_dist(x, v, k), 1e-9));
      });
    }

    test('flat curvature is the classic midpoint game', () {
      final y = _jump((0.3, -0.2), (-0.5, 0.4), 0.5, 0);
      expect(y.$1, closeTo(-0.1, 1e-12));
      expect(y.$2, closeTo(0.1, 1e-12));
    });
  });

  group('render health of every default view', () {
    Future<Uint8List> render(FractalModule module, int size) async {
      final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
      final shader = program.fragmentShader();
      ui.Picture? picture;
      ui.Image? image;
      try {
        final s = ui.Size(size.toDouble(), size.toDouble());
        module.setUniforms(
          shader,
          FractalRenderState(
            params: module.defaultPreset.params,
            view: module.defaultPreset.view,
            transparentBackground: false,
          ),
          s,
          0,
        );
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder)
            .drawRect(ui.Offset.zero & s, ui.Paint()..shader = shader);
        picture = recorder.endRecording();
        image = await picture.toImage(size, size);
        final bytes =
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        return Uint8List.fromList(bytes.buffer.asUint8List());
      } finally {
        image?.dispose();
        picture?.dispose();
        shader.dispose();
      }
    }

    final signatures = <String, String>{};
    for (final id in _ids) {
      test(id, () async {
        final rgba = await render(registry.byId(id), 48);
        final pixels = rgba.length ~/ 4;
        var lit = 0;
        final colours = <int>{};
        for (var i = 0; i < rgba.length; i += 4) {
          final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
          if (r + g + b > 60) lit++;
          colours.add(((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4));
        }
        expect(lit / pixels, greaterThan(0.05), reason: '$id coverage');
        expect(colours.length, greaterThan(8), reason: '$id colour variety');
        signatures[id] = rgba.toString();
      });
    }

    test('the three entries render distinct images', () {
      expect(signatures.values.toSet().length, signatures.length);
    });
  });
}
