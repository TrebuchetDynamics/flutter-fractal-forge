import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_fractals/core/models/deep_point.dart';

/// Recurrence to use for a deep reference orbit.
enum DeepOrbitFormula {
  /// `Z² + c`, with a nonzero initial value for Julia.
  mandelbrot,
  burningShip,
  buffalo,
  tricorn,
  celtic,
  multibrot3,
  multibrot4,
  multibrot5,
  phoenix,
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

/// Computes a reference orbit asynchronously on the grid at [c].bits.
/// Flutter runs the computation on a worker isolate on native targets.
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
  double phoenixP = 0,
}) =>
    compute(_computeOrbit, (c, z0, maxIterations, formula, bailout, phoenixP));

DeepReferenceOrbit _computeOrbit(
  (DeepPoint, DeepPoint?, int, DeepOrbitFormula, double, double) request,
) {
  final (c, z0, maxIterations, formula, bailout, phoenixP) = request;
  final samples = <double>[];
  var escaped = false;
  for (final (x, y, outside) in _fixedOrbit(
    c,
    z0,
    maxIterations,
    formula,
    bailout,
    phoenixP: phoenixP,
  )) {
    samples.add(roundDeepOrbitComponent(x, c.bits));
    samples.add(roundDeepOrbitComponent(y, c.bits));
    escaped = outside;
  }
  return DeepReferenceOrbit._(Float32List.fromList(samples), escaped);
}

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
    samples.add(roundDeepOrbitComponent(x, c.bits, binary32: false));
    samples.add(roundDeepOrbitComponent(y, c.bits, binary32: false));
  }
  return Float64List.fromList(samples);
}

Iterable<(BigInt, BigInt, bool)> _fixedOrbit(
  DeepPoint c,
  DeepPoint? z0,
  int maxIterations,
  DeepOrbitFormula formula,
  double bailout, {
  double phoenixP = 0,
}) sync* {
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
  var prevX = BigInt.zero, prevY = BigInt.zero;
  final p = DeepPoint.fromDouble(phoenixP, 0, c.bits);
  for (var n = 0; ; n++) {
    final xx = x * x, yy = y * y;
    final escaped = ((xx + yy) << magShift) > threshold;
    yield (x, y, escaped);
    if (escaped || n == maxIterations) return;
    // Evaluate the full polynomial before flooring to the orbit grid.
    final re = xx - yy, im = (x * y) << 1;
    final (nx, ny, shift) = switch (formula) {
      DeepOrbitFormula.mandelbrot => (re, im, c.bits),
      DeepOrbitFormula.burningShip => (re, im.abs(), c.bits),
      DeepOrbitFormula.buffalo => (re.abs(), im.abs(), c.bits),
      DeepOrbitFormula.tricorn => (re, -im, c.bits),
      DeepOrbitFormula.celtic => (re.abs(), im, c.bits),
      DeepOrbitFormula.multibrot3 => (
        re * x - im * y,
        re * y + im * x,
        2 * c.bits,
      ),
      DeepOrbitFormula.multibrot4 => (
        re * re - im * im,
        (re * im) << 1,
        3 * c.bits,
      ),
      DeepOrbitFormula.multibrot5 => (
        (re * re - im * im) * x - ((re * im * y) << 1),
        (re * re - im * im) * y + ((re * im * x) << 1),
        4 * c.bits,
      ),
      DeepOrbitFormula.phoenix => (
        (re << (p.bits - c.bits)) + p.mx * prevX,
        (im << (p.bits - c.bits)) + p.mx * prevY,
        p.bits,
      ),
    };
    (prevX, prevY) = (x, y);
    (x, y) = (c.mx + (nx >> shift), c.my + (ny >> shift));
  }
}

/// Rounds a fixed-point orbit component or reference delta directly to the
/// target IEEE grid (binary32 for GPU uniforms, binary64 for host math).
double roundDeepOrbitComponent(BigInt m, int bits, {bool binary32 = true}) {
  final precision = binary32 ? 24 : 53;
  final minPower = binary32 ? -149 : -1074;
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
