import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_fractals/core/models/deep_point.dart';

/// Recurrence to use for a deep reference orbit.
enum DeepOrbitFormula {
  /// `Z² + c`, with a nonzero initial value for Julia.
  mandelbrot,
}

/// The binary32 samples of a fixed-point reference orbit.
final class DeepReferenceOrbit {
  /// Packed real/imaginary pairs `Z0 ... Zn`, rounded once, ties to even.
  final Float32List zs;

  /// Number of complex samples, including `Z0` and the final state.
  int get length => zs.length ~/ 2;

  /// Whether the final sample exceeded the reference escape radius.
  final bool escaped;

  DeepReferenceOrbit._(this.zs, this.escaped);
}

/// Computes a reference orbit on a worker isolate, on the grid at [c].bits.
///
/// [z0] defaults to the critical point (zero); it is rescaled to the same
/// grid for Julia. The result includes the first state with `|Z| > 2*bailout`,
/// or ends after [maxIterations] applications of the recurrence.
Future<DeepReferenceOrbit> computeDeepReferenceOrbit({
  required DeepPoint c,
  DeepPoint? z0,
  required int maxIterations,
  required DeepOrbitFormula formula,
  double bailout = 4,
}) => Isolate.run(() {
  final samples = <double>[];
  var escaped = false;
  for (final (x, y, outside) in _fixedOrbit(
    c,
    z0,
    maxIterations,
    formula,
    bailout,
  )) {
    samples.add(_component(x, c.bits, 24, -149));
    samples.add(_component(y, c.bits, 24, -149));
    escaped = outside;
  }
  return DeepReferenceOrbit._(Float32List.fromList(samples), escaped);
});

/// Samples the same fixed-point recurrence in binary64 for the synchronous
/// host oracle, which must not inherit binary32 texture quantization error.
Float64List sampleDeepReferenceOrbit({
  required DeepPoint c,
  DeepPoint? z0,
  required int maxIterations,
  required DeepOrbitFormula formula,
}) {
  final samples = <double>[];
  for (final (x, y, _) in _fixedOrbit(c, z0, maxIterations, formula, 4)) {
    samples.add(_component(x, c.bits, 53, -1074));
    samples.add(_component(y, c.bits, 53, -1074));
  }
  return Float64List.fromList(samples);
}

Iterable<(BigInt, BigInt, bool)> _fixedOrbit(
  DeepPoint c,
  DeepPoint? z0,
  int maxIterations,
  DeepOrbitFormula formula,
  double bailout,
) sync* {
  RangeError.checkNotNegative(maxIterations, 'maxIterations');
  if (!bailout.isFinite || bailout <= 0) {
    throw ArgumentError.value(
      bailout,
      'bailout',
      'Expected a finite positive radius',
    );
  }
  final radius = DeepPoint.fromDouble(bailout, 0, 0);
  // Compare squared magnitudes without rounding either side to the orbit grid.
  final commonBits = math.max(radius.bits, c.bits);
  final threshold = radius.mx.pow(2) << (2 * (commonBits - radius.bits) + 2);
  final magShift = 2 * (commonBits - c.bits);
  final start = z0?.withBits(c.bits);
  var x = start?.mx ?? BigInt.zero;
  var y = start?.my ?? BigInt.zero;
  for (var n = 0; ; n++) {
    final xx = x * x, yy = y * y;
    final escaped = ((xx + yy) << magShift) > threshold;
    yield (x, y, escaped);
    if (escaped || n == maxIterations) return;
    // Each full quadratic component is floored to the fixed-point grid.
    (x, y) = switch (formula) {
      DeepOrbitFormula.mandelbrot => (
        c.mx + ((xx - yy) >> c.bits),
        c.my + (((x * y) << 1) >> c.bits),
      ),
    };
  }
}

double _component(BigInt m, int bits, int precision, int minPower) {
  if (m == BigInt.zero) return 0;
  final mag = m.abs();
  // Round the integer on the destination grid before converting to double,
  // avoiding binary64 -> binary32 double rounding (even on very wide grids).
  final power = math.max(minPower, mag.bitLength - bits - precision);
  final shift = power + bits;
  final BigInt significand;
  if (shift <= 0) {
    significand = mag << -shift;
  } else {
    final truncated = mag >> shift;
    final remainder = mag - (truncated << shift);
    final half = BigInt.one << (shift - 1);
    significand = remainder > half || (remainder == half && truncated.isOdd)
        ? truncated + BigInt.one
        : truncated;
  }
  final value = significand.toDouble() * math.pow(2.0, power);
  return m.isNegative ? -value : value;
}
