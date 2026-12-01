import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  final module = ModuleRegistry().byId('coral_growth_3d');
  final defaults = module.defaultPreset;
  final iterationsMax =
      module.parameters.singleWhere((p) => p.id == 'iterations').max;

  for (final (name, iterations, budget) in [
    ('default view', defaults.params['iterations']! as num, 43),
    ('maximum particles', iterationsMax, 56),
  ]) {
    test('Coral Growth (3D) $name builds each particle once per pixel', () {
      final shader = File(module.shaderAsset).readAsStringSync();
      expect(shader, contains('int(clamp(uIterations * 2.4, 12.0, 56.0))'));
      final pointCount = (iterations * 2.4).clamp(12.0, 56.0).toInt();
      final distance = shader
          .split('float coralDistance(')[1]
          .split('vec3 surfaceNormal(')
          .first;
      final normal = shader
          .split('vec3 surfaceNormal(')[1]
          .split('vec3 coralPalette(')
          .first;
      final main = shader.split('void main()')[1];
      final parts = main.split('for (int stepIndex');
      final (prepare, march) = (parts[0], parts[1]);
      final particleCall = RegExp(r'\bparticlePosition3D\(');
      expect(
          particleCall.allMatches(shader).length,
          1 +
              particleCall.allMatches(prepare).length +
              particleCall.allMatches(distance).length,
          reason: 'account for all position calls, including any new helpers');
      expect('coralDistance('.allMatches(march), hasLength(1));
      expect('surfaceNormal('.allMatches(march), hasLength(1));
      final normalTaps = 'coralDistance('.allMatches(normal).length;
      expect(normalTaps, 4);

      // Model the shader's two call paths from source, rather than counting
      // CPU cache lookups as if they were calls in the fragment shader.
      var positionCallsBeforeMarch = 0;
      var positionCallsPerDistance = 0;
      if (particleCall.hasMatch(distance)) {
        expect(distance, contains('if (i >= pointCount) break;'));
        expect(particleCall.allMatches(distance), hasLength(3));
        expect(distance, contains('particlePosition3D(0)'));
        expect(distance, contains('particlePosition3D(i)'));
        expect(distance, contains('particlePosition3D((i - 1) / 3)'));
        positionCallsPerDistance = 1 + 2 * (pointCount - 1);
      }
      if (particleCall.hasMatch(prepare)) {
        expect(particleCall.allMatches(prepare), hasLength(2));
        expect(prepare, contains('particlePosition3D(0)'));
        final fill = RegExp(
          r'for \(int i = 0; i < (\d+); i\+\+\) \{\s*'
          r'for \(int j = 0; j < 3; j\+\+\) \{\s*'
          r'int particleId = 3 \* i \+ j \+ 1;\s*'
          r'if \(particleId >= pointCount\) break;\s*'
          r'vec3 point = particlePosition3D\(particleId\);',
        ).firstMatch(prepare);
        expect(fill, isNotNull, reason: 'one bounded fill before the march');
        final parentLimit = int.parse(fill![1]!);
        positionCallsBeforeMarch = 1; // root
        for (var i = 0; i < parentLimit; i++) {
          for (var j = 0; j < 3; j++) {
            if (3 * i + j + 1 >= pointCount) break;
            positionCallsBeforeMarch++;
          }
        }
      }

      double param(String name) => (defaults.params[name]! as num).toDouble();
      final spread = param('power').clamp(0.65, 2.2);
      final positions = List.generate(
          pointCount, (id) => _particlePosition(id, param('seed'), spread));
      final zoom = defaults.view.zoom;
      final r = defaults.view.rotation;
      final (cx, sx) = (math.cos(r.x), math.sin(r.x));
      final (cy, sy) = (math.cos(r.y), math.sin(r.y));
      final (cz, sz) = (math.cos(r.z), math.sin(r.z));
      final rotation = Matrix3(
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
      final origin = rotation * Vector3(0, 0, -2.5 / zoom) as Vector3;
      const width = 64, height = 36;
      var totalCalls = 0;
      var maxCalls = 0;
      var hits = 0;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final direction = (rotation *
              Vector3(
                (2 * x + 1 - width) / height,
                (2 * y + 1 - height) / height,
                1.55,
              ) as Vector3)
            ..normalize();
          var calls = positionCallsBeforeMarch;
          var travelled = 0.0;
          for (var step = 0; step < param('steps').clamp(24, 128); step++) {
            final d =
                _distance(origin + direction * travelled, positions, spread);
            calls += positionCallsPerDistance;
            if (d < 0.0015 / zoom) {
              hits++;
              calls += normalTaps * positionCallsPerDistance;
              break;
            }
            travelled += math.max(d * 0.72, 0.001);
            if (travelled > math.max(param('bailout'), 6.0)) break;
          }
          totalCalls += calls;
          maxCalls = math.max(maxCalls, calls);
        }
      }
      final mean = totalCalls / (width * height);
      final report = '$name particlePosition3D calls/px: '
          'mean=${mean.toStringAsFixed(1)}, max=$maxCalls, hits=$hits';
      // ignore: avoid_print
      print(report);
      expect(hits, greaterThan(0), reason: report);
      expect(hits, lessThan(width * height), reason: report);
      expect([mean, maxCalls], [budget, budget], reason: report);
    });
  }
}

Vector3 _particlePosition(int id, double seed, double spread) {
  double hash(double n) {
    final x = math.sin((n + seed * 17.71) * 127.1 + 311.7) * 43758.5453123;
    return x - x.floorToDouble();
  }

  final path = <int>[];
  for (var node = id + 1; node > 1; node = (node - 2) ~/ 3 + 1) {
    path.add(node);
  }
  final position = Vector3.zero();
  var level = 0;
  for (final node in path.reversed) {
    final n = node * 13.0 + level;
    final z = 2 * hash(n + 37) - 1;
    final angle = 6.2831853 * hash(n + 71);
    final radius = math.sqrt(math.max(0, 1 - z * z));
    final randomStep =
        Vector3(radius * math.cos(angle), radius * math.sin(angle), z);
    final radial =
        position.length2 > 0.0001 ? position.normalized() : randomStep;
    final drift = (randomStep * 0.82 + radial * 0.42)..normalize();
    final spacing =
        (0.13 + 0.14 * hash(node + 29.0)) * (1 - 0.06 * level) * spread;
    position.add(drift * spacing);
    level++;
  }
  return position;
}

// Only distance and hit/miss decisions affect the cost; no color/age replica.
double _distance(Vector3 p, List<Vector3> positions, double spread) {
  var distance = p.length - 0.04 * spread;
  for (var i = 1; i < positions.length; i++) {
    final point = positions[i];
    final parent = positions[(i - 1) ~/ 3];
    final pa = p - parent;
    final ba = point - parent;
    final h = (pa.dot(ba) / math.max(ba.length2, 0.0001)).clamp(0.0, 1.0);
    final branch = (pa - ba * h).length - 0.024 * spread;
    final radius = 0.018 * spread * (1 - 0.18 * i / positions.length);
    distance =
        math.min(distance, math.min(branch, (p - point).length - radius));
  }
  return distance;
}
