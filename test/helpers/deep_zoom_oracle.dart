// Third-party: deep-orbit-perturbation, deep-orbit-rebasing,
// deep-zoom-practice, see THIRD_PARTY_NOTICES.md (methods only).
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_fractals/core/services/rendering/deep_reference_orbit.dart';

/// Whether the quadratic map varies the parameter or the initial point.
enum DeepOracleFormula { mandelbrot, julia }

/// Static palette for a host oracle render; interiors are always opaque black.
final class DeepOraclePalette {
  final Uint8List? _rgba;
  final double _phase;

  /// Mandelbrot's procedural cosine palette (scheme 0).
  /// [phase] is the DF2 contour phase at the effective centre, when used.
  const DeepOraclePalette.scheme0({double phase = 0})
    : _rgba = null,
      _phase = phase;

  /// A one-row RGBA8 texture, sampled with the shader's nearest/clamp sampler.
  DeepOraclePalette.texture(Uint8List rgba) : _rgba = rgba, _phase = 0 {
    if (rgba.isEmpty || rgba.length % 4 != 0) {
      throw ArgumentError('Expected one row of RGBA palette texels');
    }
  }

  void _write(Uint8List out, int offset, int iteration, double mag2) {
    final smooth =
        iteration - 1 - math.log(math.log(mag2) / math.ln2) / math.ln2 + 4;
    final t = (smooth / 64 + _phase) % 1;
    final rgba = _rgba;
    final width = (rgba?.length ?? 0) ~/ 4;
    final texel = math.min((t * width).floor(), width - 1) * 4;
    const phase = [0.0, 0.4, 0.7];
    for (var channel = 0; channel < 3; channel++) {
      final linear = rgba == null
          ? 0.5 + 0.5 * math.cos(6.28318 * (t + phase[channel]))
          : rgba[texel + channel] / 255;
      final srgb = linear < 0.0031308
          ? 12.92 * linear
          : 1.055 * math.pow(linear, 1 / 2.4) - 0.055;
      out[offset + channel] = (255 * srgb).round();
    }
  }
}

/// Renders a square, row-major RGBA8 deep view at bailout radius 4.
Uint8List renderDeepOracle({
  required DeepPoint center,
  required double zoom,
  required int size,
  required int iterations,
  required DeepOracleFormula formula,
  DeepPoint? juliaC,
  required DeepOraclePalette palette,
}) {
  final oracle = DeepOracle(
    center: center,
    zoom: zoom,
    size: size,
    iterations: iterations,
    formula: formula,
    juliaC: juliaC,
  );
  final rgba = Uint8List(size * size * 4);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final offset = (y * size + x) * 4;
      rgba[offset + 3] = 255;
      final escape = oracle.escapeAt(x, y);
      if (escape != null)
        palette._write(rgba, offset, escape.iteration, escape.mag2);
    }
  }
  return rgba;
}

/// Prepared references for evaluating pixel escapes in a single deep view.
final class DeepOracle {
  final double _zoom;
  final int _size;
  final int _iterations;
  final bool _julia;
  final Float64List _critical;
  final Float64List _initial;

  DeepOracle._(
    this._zoom,
    this._size,
    this._iterations,
    this._julia,
    this._critical,
    this._initial,
  );

  /// Samples the same exact recurrence as the isolate worker, but converts
  /// to binary64 so the oracle is independent of float32 packing error.
  factory DeepOracle({
    required DeepPoint center,
    required double zoom,
    required int size,
    required int iterations,
    required DeepOracleFormula formula,
    DeepPoint? juliaC,
  }) {
    final julia = formula == DeepOracleFormula.julia;
    if (julia && juliaC == null) throw ArgumentError.notNull('juliaC');
    final c = julia
        ? juliaC!.withBits(math.max(juliaC.bits, center.bits))
        : center;
    const quadratic = DeepOrbitFormula.mandelbrot;
    final critical = sampleDeepReferenceOrbit(
      c: c,
      maxIterations: iterations,
      formula: quadratic,
    );
    final initial = julia
        ? sampleDeepReferenceOrbit(
            c: c,
            z0: center,
            maxIterations: iterations,
            formula: quadratic,
          )
        : critical;
    return DeepOracle._(zoom, size, iterations, julia, critical, initial);
  }

  /// Returns the one-based escape step and squared magnitude, or null for
  /// an interior pixel (including pixels that exhaust the iteration budget).
  ({int iteration, double mag2})? escapeAt(int x, int y) {
    final dx = (x + 0.5 - _size / 2) / _size / _zoom;
    final dy = (y + 0.5 - _size / 2) / _size / _zoom;
    final dcx = _julia ? 0.0 : dx, dcy = _julia ? 0.0 : dy;
    var zx = _julia ? dx : 0.0, zy = _julia ? dy : 0.0;
    var reference = _initial;
    var i = 0;
    for (var step = 1; step <= _iterations; step++) {
      if (i + 2 == reference.length) {
        // This also covers a Julia centre whose Z0 is already past the
        // reference bailout; there is no Z1 in its centre reference.
        zx += reference[i];
        zy += reference[i + 1];
        reference = _critical;
        i = 0;
      }
      final rx = reference[i], ry = reference[i + 1];
      (zx, zy) = (
        2 * (rx * zx - ry * zy) + zx * zx - zy * zy + dcx,
        2 * (rx * zy + ry * zx) + 2 * zx * zy + dcy,
      );
      i += 2;
      final x = reference[i] + zx, y = reference[i + 1] + zy;
      final mag2 = x * x + y * y;
      if (mag2 > 16) return (iteration: step, mag2: mag2);
      if (mag2 < zx * zx + zy * zy) {
        (zx, zy) = (x, y);
        reference = _critical;
        i = 0;
      }
    }
    return null;
  }
}
