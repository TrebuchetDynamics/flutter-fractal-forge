import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_fractals/features/renderer/cpu/formulas/cpu_formulas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

const _shader = 'shaders/ifs_and_geometric/self_affine_finite_type_gpu.frag';

void main() {
  test('the tile edge is the sawtooth series g(y) = (g(frac(3y)) - y) / 2', () {
    expect(selfAffineTileEdge(0), 0);
    // frac(3 * 0.5) = 0.5, so g(0.5) = -0.5 * (1/2 + 1/4 + ...) = -0.5.
    expect(selfAffineTileEdge(0.5), closeTo(-0.5, 1e-6));
    for (final y in [0.1, 0.37, 0.8125]) {
      final next = 3 * y - (3 * y).floorToDouble();
      expect(selfAffineTileEdge(y),
          closeTo((selfAffineTileEdge(next) - y) / 2, 1e-6),
          reason: 'y=$y');
    }
  });

  test('points outside the unit-area tile are outside the set', () {
    expect(selfAffineFiniteTypeLevel(0.2, -0.01, 8), -1);
    expect(selfAffineFiniteTypeLevel(0.2, 1.0, 8), -1);
    final edge = selfAffineTileEdge(0.3);
    expect(selfAffineFiniteTypeLevel(edge - 0.01, 0.3, 8), -1);
    expect(selfAffineFiniteTypeLevel(edge + 1.01, 0.3, 8), -1);
    expect(selfAffineFiniteTypeLevel(edge + 0.5, 0.3, 0), 0);
  });

  test('five of six digits survive each level: area is (5/6)^depth', () {
    // Seeded random samples: a regular grid lines up with the base-3 digits.
    const samples = 200000;
    for (final depth in [1, 2, 4, 8]) {
      final random = math.Random(depth);
      var inside = 0;
      for (var n = 0; n < samples; n++) {
        final y = random.nextDouble();
        final x = selfAffineTileEdge(y) + random.nextDouble();
        if (selfAffineFiniteTypeLevel(x, y, depth) == depth) inside++;
      }
      expect(inside / samples, closeTo(math.pow(5 / 6, depth), 0.005),
          reason: 'depth $depth');
    }
  });

  test('the set is its own image under the six affine maps, less digit (0,1)',
      () {
    const depth = 6;
    final random = math.Random(7);
    var checked = 0;
    while (checked < 200) {
      final y = random.nextDouble();
      final x = selfAffineTileEdge(y) + random.nextDouble();
      if (selfAffineFiniteTypeLevel(x, y, depth) != depth) continue;
      checked++;
      for (var i = 0; i < 2; i++) {
        for (var j = 0; j < 3; j++) {
          // q = A^-1 (p + (i, j)) with A = [[2, 1], [0, 3]].
          final qy = (y + j) / 3;
          final qx = (x + i - qy) / 2;
          final level = selfAffineFiniteTypeLevel(qx, qy, depth + 1);
          expect(level, i == 0 && j == 1 ? 0 : depth + 1,
              reason: 'p=($x, $y) digit=($i, $j)');
        }
      }
    }
  });

  test('the CPU formula draws the carpet, not the synthetic placeholder', () {
    final formula = cpuFormulaForModuleId('self_affine_finite_type');
    (double, double, double) at(double x, double y) =>
        formula(x, y, 12, 4, Vector2.zero());
    // The shader and the CPU formula use the same frame: p = 2.1 * v + (0, 0.5).
    (double, double) viewOf(double x, double y) => (x / 2.1, (y - 0.5) / 2.1);
    double sum((double, double, double) c) => c.$1 + c.$2 + c.$3;
    final random = math.Random(11);
    var inside = 0;
    var removed = 0;
    for (var n = 0; n < 400; n++) {
      final y = random.nextDouble();
      final x = selfAffineTileEdge(y) + random.nextDouble();
      final level = selfAffineFiniteTypeLevel(x, y, 12);
      final view = viewOf(x, y);
      final colour = at(view.$1, view.$2);
      if (level == 12) {
        inside++;
        expect(sum(colour), greaterThan(300), reason: 'set point ($x, $y)');
      } else if (level == 0) {
        removed++;
        expect(sum(colour), lessThan(80), reason: 'removed point ($x, $y)');
      }
    }
    expect(inside, greaterThan(20));
    expect(removed, greaterThan(20));

    // The carpet repeats in every lattice cell; the tint alternates by cell.
    for (final (x, y) in [(0.13, 0.21), (-0.4, 0.07), (0.31, -0.33)]) {
      final here = at(x, y);
      for (final (dx, dy) in [
        (2 / 2.1, 0.0),
        (0.0, 2 / 2.1),
        (-4 / 2.1, 2 / 2.1)
      ]) {
        final there = at(x + dx, y + dy);
        expect(there.$1, closeTo(here.$1, 1e-3),
            reason: '($x, $y) + ($dx, $dy)');
        expect(there.$2, closeTo(here.$2, 1e-3),
            reason: '($x, $y) + ($dx, $dy)');
        expect(there.$3, closeTo(here.$3, 1e-3),
            reason: '($x, $y) + ($dx, $dy)');
      }
    }
  });

  test('the shader uses the depth and the colour scheme', () {
    final source = File(_shader).readAsStringSync();
    expect(source, contains('tileEdge'));
    expect('uColorScheme'.allMatches(source).length, greaterThan(1));
    expect('uDepth'.allMatches(source).length, greaterThan(1));
    expect('uTransparentBg'.allMatches(source).length, greaterThan(1));
    expect(source, isNot(contains('mat2(1.25,.35,-.18,.82)')));
  });
}
