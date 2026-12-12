import 'dart:typed_data';

import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_fractals/core/services/rendering/deep_reference_orbit.dart';
import 'package:flutter_test/flutter_test.dart';

const _formula = DeepOrbitFormula.mandelbrot;

void main() {
  test('exact i orbit includes Z0 and the last requested state', () async {
    final orbit = await computeDeepReferenceOrbit(
      c: DeepPoint.parse('0', '1', bits: 200),
      maxIterations: 5,
      formula: _formula,
    );
    expect(orbit.length, 6);
    expect(orbit.escaped, isFalse);
    expect(orbit.zs, [0, 0, 0, 1, -1, 1, 0, -1, -1, 1, 0, -1]);
  });

  test('escape includes the state beyond twice the bailout radius', () async {
    const bits = 200;
    final scale = BigInt.one << bits;
    var real = BigInt.zero;
    var steps = 0;
    do {
      real = real.pow(2) ~/ scale + scale ~/ BigInt.two;
      steps++;
    } while (real <= scale * BigInt.from(8));

    final orbit = await computeDeepReferenceOrbit(
      c: DeepPoint.parse('0.5', '0', bits: bits),
      maxIterations: 100,
      formula: _formula,
    );
    expect(orbit.escaped, isTrue);
    expect(orbit.length, steps + 1);
    expect(orbit.zs[2 * steps], greaterThan(8));
  });

  test(
    'Julia includes its starting point and uses a strict escape test',
    () async {
      final orbit = await computeDeepReferenceOrbit(
        z0: DeepPoint.parse('3', '0', bits: 100),
        c: DeepPoint.parse('0', '0', bits: 200),
        bailout: 1.5,
        maxIterations: 3,
        formula: _formula,
      );
      expect(orbit.escaped, isTrue);
      expect(orbit.length, 2);
      expect(orbit.zs, [3, 0, 9, 0]);
    },
  );

  test(
    'binary32 rounds once, including ties, tiny values and wide grids',
    () async {
      // The real coordinate is just above the midpoint between 1 and its next
      // binary32 neighbor. It rounds down if converted through binary64 first.
      final orbit = await computeDeepReferenceOrbit(
        c: DeepPoint.parse(
          '1.0000000596046447753906250001',
          '-1.000000059604644775390625',
          bits: 2048,
        ),
        maxIterations: 1,
        formula: _formula,
      );
      final words = Uint32List.sublistView(orbit.zs);
      expect(words, [0, 0, 0x3f800001, 0xbf800000]);

      final tiny = await computeDeepReferenceOrbit(
        c: DeepPoint.parse('1e-40', '-1e-32', bits: 2048),
        maxIterations: 1,
        formula: _formula,
      );
      expect(tiny.zs, Float32List.fromList([0, 0, 1e-40, -1e-32]));
    },
  );
}
