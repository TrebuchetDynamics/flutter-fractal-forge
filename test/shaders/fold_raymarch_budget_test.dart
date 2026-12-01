import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

enum _Fold { tgladFormula, hartverdrahtet, amazingBox }

void main() {
  final registry = ModuleRegistry();
  for (final (id, fold) in [
    ('tglad_formula', _Fold.tgladFormula),
    ('hartverdrahtet', _Fold.hartverdrahtet),
    ('amazing_box', _Fold.amazingBox),
  ]) {
    final module = registry.byId(id);
    group(id, () {
      late _MarchSpec march;
      setUpAll(() {
        final shader = File(module.shaderAsset).readAsStringSync();
        march = _MarchSpec(shader);
      });

      final defaults = module.defaultPreset;
      final maxima = {
        for (final param in module.parameters) param.id: param.max
      };
      if (fold == _Fold.hartverdrahtet) {
        test('march uses the full iteration slider range', () {
          expect(march.iterationLimits.$2, maxima['iterations']);
        });
      }
      final cases = [
        ('Default', defaults.params, defaults.view, true),
        for (final preset in module.builtInPresets)
          (
            preset.name,
            {...defaults.params, ...preset.params},
            preset.view,
            true
          ),
        ('Slider maxima', maxima, defaults.view, false),
        for (final parameter in ['power', 'iterations', 'steps'])
          (
            '$parameter maximum',
            {...defaults.params, parameter: maxima[parameter]!},
            defaults.view,
            false
          ),
        for (final preset in module.builtInPresets)
          ('${preset.name} view / slider maxima', maxima, preset.view, false),
      ];
      for (final (name, params, view, checkHits) in cases) {
        test('$name fold budget', () {
          final kernel = _Kernel(fold, params, march);
          final camera = _Camera(view);
          const size = 64;
          final costs = <int>[];
          var hits = 0;
          for (var y = 0; y < size; y++) {
            for (var x = 0; x < size; x++) {
              final rd = camera.ray(
                  (x + 0.5) * 2 / size - 1, (y + 0.5) * 2 / size - 1);
              final (folds, hit) = kernel.cost(camera.origin, rd);
              costs.add(folds);
              if (hit) hits++;
            }
          }
          costs.sort();
          final mean = costs.reduce((a, b) => a + b) / costs.length;
          final p99 = costs[(0.99 * costs.length).ceil() - 1];
          final report =
              '$id / $name folds/px: mean=${mean.toStringAsFixed(1)}, '
              'p99=$p99, max=${costs.last}, hits=$hits';
          // ignore: avoid_print
          print(report);
          expect([
            mean,
            costs.last
          ], [
            lessThanOrEqualTo(150),
            lessThanOrEqualTo(400)
          ], reason: report);
          // A blank preset must not pass just because it does very little work.
          if (checkHits) expect(hits, greaterThan(size), reason: report);
        });
      }
    });
  }
}

// Read the tuned budget/geometry constants and guard the control-flow
// assumptions of the CPU port. This is a fold counter, not a GLSL interpreter.
class _MarchSpec {
  _MarchSpec(String shader) {
    RegExpMatch capture(String pattern) {
      final match = RegExp(pattern).firstMatch(shader);
      expect(match, isNotNull, reason: 'CPU replica requires $pattern');
      return match!;
    }

    (double, double) limits(String uniform) {
      final match = capture('clamp\\($uniform, ([\\d.]+), ([\\d.]+)\\)');
      return (double.parse(match[1]!), double.parse(match[2]!));
    }

    radius = double.parse(capture(r'const float SCENE_RADIUS = ([\d.]+);')[1]!);
    budget = int.parse(capture(r'const int FOLD_BUDGET = (\d+);')[1]!);
    hitSlope =
        double.parse(capture(r'if \(d < max\(([\d.]+) \* t, 2e-4\)\)')[1]!);
    powerLimits = limits('uPower');
    iterationLimits = limits('uIterations');
    final foldLoop = capture(
        r'for \(int i = 0; i < (\d+); i\+\+\) \{\s*if \(i >= maxIter\) break;');
    expect(int.parse(foldLoop[1]!), greaterThanOrEqualTo(iterationLimits.$2));
    stepLimits = limits('uSteps');
    final normalLimit =
        RegExp(r'const int NORMAL_FOLD_LIMIT = (\d+);').firstMatch(shader);
    normalFoldLimit = normalLimit == null ? null : int.parse(normalLimit[1]!);
    expect(budget, lessThanOrEqualTo(400));
    for (final line in [
      'float h = b * b - (dot(ro, ro) - SCENE_RADIUS * SCENE_RADIUS);',
      'if (h < 0.0) return vec4(0.0, 0.0, 0.0, -1.0);',
      'h = sqrt(h);',
      'float t = max(-b - h, 0.0);',
      'float tExit = -b + h;',
      if (normalFoldLimit == null) ...[
        'int budgetSteps = FOLD_BUDGET / maxIter - 4;',
        'vec4 hit = rayMarch(ro, rd, maxIter);',
        'vec3 n = getNormal(hit.xyz, maxIter);',
      ] else ...[
        'int normalIter = maxIter > NORMAL_FOLD_LIMIT ? NORMAL_FOLD_LIMIT : maxIter;',
        'int budgetSteps = (FOLD_BUDGET - 4 * normalIter) / maxIter;',
        'vec4 hit = rayMarch(ro, rd, maxIter, normalIter);',
        'vec3 n = getNormal(hit.xyz, normalIter);',
      ],
      'if (budgetSteps < maxSteps) maxSteps = budgetSteps;',
      'if (i >= maxSteps || t > tExit) break;',
      't += d;',
      'float d = sceneDE(p, maxIter);',
      'if (hit.w >= 0.0) {',
      'return max(fractalDE(p, maxIter), 0.0001);',
    ]) {
      expect(shader, contains(line));
    }
    // Two definitions, one wrapper call, one march tap and four normal taps.
    expect(RegExp(r'(?:sceneDE|fractalDE)\(').allMatches(shader), hasLength(8));
    expect('getNormal('.allMatches(shader), hasLength(2));
  }

  late final double radius;
  late final int budget;
  late final int? normalFoldLimit;
  late final double hitSlope;
  late final (double, double) powerLimits, iterationLimits, stepLimits;
}

// Same column-major rotation, target, lens and pixel centers as the shaders.
class _Camera {
  _Camera(FractalViewState view) {
    final a = view.rotation;
    final cx = math.cos(a.x), sx = math.sin(a.x);
    final cy = math.cos(a.y), sy = math.sin(a.y);
    final cz = math.cos(a.z), sz = math.sin(a.z);
    rotation = Matrix3(
      cy * cz,
      sx * sy * cz - cx * sz,
      cx * sy * cz + sx * sz,
      cy * sz,
      sx * sy * sz + cx * cz,
      cx * sy * sz - sx * cz,
      -sy,
      sx * cy,
      cx * cy,
    );
    origin = Vector3(view.pan.x, view.pan.y, 0) +
        rotation.transform(Vector3(0, 0, 3.2 / math.max(view.zoom, 0.1)));
  }

  late final Matrix3 rotation;
  late final Vector3 origin;

  Vector3 ray(double x, double y) =>
      rotation.transform(Vector3(x, y, -1.5)).normalized();
}

class _Kernel {
  _Kernel(this.fold, Map<String, Object> params, this.march) {
    num param(String key, (double, double) range) =>
        (params[key]! as num).clamp(range.$1, range.$2);
    scale = param('power', march.powerLimits).toDouble();
    iterations = param('iterations', march.iterationLimits).toInt();
    steps = param('steps', march.stepLimits).toInt();
  }

  final _Fold fold;
  final _MarchSpec march;
  late final double scale;
  late final int iterations;
  late final int steps;

  (int, bool) cost(Vector3 ro, Vector3 rd) {
    final b = ro.dot(rd);
    final h = b * b - (ro.length2 - march.radius * march.radius);
    if (h < 0) return (0, false);
    var t = math.max(-b - math.sqrt(h), 0.0);
    final end = -b + math.sqrt(h);
    final normalFolds =
        math.min(iterations, march.normalFoldLimit ?? iterations) * 4;
    final maxSteps =
        math.min(steps, (march.budget - normalFolds) ~/ iterations);
    var calls = 0;
    for (var i = 0; i < maxSteps && t <= end; i++) {
      final d = math.max(_distance(ro + rd * t), 0.0001);
      calls++;
      if (d < math.max(march.hitSlope * t, 2e-4)) {
        return (calls * iterations + normalFolds, true);
      }
      t += d;
    }
    return (calls * iterations, false);
  }

  double _distance(Vector3 p) {
    var x = p.x, y = p.y, z = p.z;
    var dr = 1.0;
    for (var i = 0; i < iterations; i++) {
      switch (fold) {
        case _Fold.tgladFormula:
          x = (x + 0.08).abs() - 0.72;
          y = (y - 0.04).abs() - 0.58;
          z = (z + 0.02).abs() - 0.66;
          if (x < y) (x, y) = (y, x);
          if (x < z) (x, z) = (z, x);
          final r2 = x * x + y * y + z * z;
          final inv = (1.2 / math.max(r2, 0.20)).clamp(0.75, 3.2);
          x = x * inv * scale + p.x * 0.42;
          y = y * inv * scale + p.y * 0.42;
          z = z * inv * scale + p.z * 0.42;
          dr = dr * (scale * inv).abs() + 1.0;
        case _Fold.hartverdrahtet:
          x = x.abs();
          y = y.abs();
          z = z.abs();
          if (x < y) (x, y) = (y, x);
          if (x < z) (x, z) = (z, x);
          x = x * scale - (scale - 1.0);
          y = y * scale - 0.82 * (scale - 1.0);
          z = z * scale - 0.68 * (scale - 1.0);
          (x, y) = (0.866 * x + 0.5 * y, -0.5 * x + 0.866 * y);
          final r2 = x * x + y * y + z * z;
          final k = (1.4 / math.max(r2, 0.18)).clamp(0.65, 2.8);
          x *= k;
          y *= k;
          z *= k;
          dr = dr * (scale * k).abs() + 1.0;
        case _Fold.amazingBox:
          x = x.clamp(-1.0, 1.0) * 2.0 - x;
          y = y.clamp(-1.0, 1.0) * 2.0 - y;
          z = z.clamp(-1.0, 1.0) * 2.0 - z;
          final r2 = x * x + y * y + z * z;
          final k = (1.0 / math.max(r2, 0.22)).clamp(1.0, 4.5);
          x = x * k * scale + p.x;
          y = y * k * scale + p.y;
          z = z * k * scale + p.z;
          dr = dr * k * scale.abs() + 1.0;
      }
    }
    final r = math.sqrt(x * x + y * y + z * z);
    switch (fold) {
      case _Fold.tgladFormula:
        final bx = x.abs() - 0.55, by = y.abs() - 0.38, bz = z.abs() - 0.30;
        final ox = math.max(bx, 0), oy = math.max(by, 0), oz = math.max(bz, 0);
        final cell = math.sqrt(ox * ox + oy * oy + oz * oz) +
            math.min(math.max(bx, math.max(by, bz)), 0);
        return math.min((r - 0.62).abs(), cell) / math.max(dr, 0.0001);
      case _Fold.hartverdrahtet:
        final wire = math.min(
          math.sqrt(x * x + y * y) - 0.18,
          math.min(
              math.sqrt(y * y + z * z) - 0.16, math.sqrt(x * x + z * z) - 0.14),
        );
        return math.min(r, wire.abs()) / math.max(dr, 0.0001);
      case _Fold.amazingBox:
        return r / dr.abs();
    }
  }
}
