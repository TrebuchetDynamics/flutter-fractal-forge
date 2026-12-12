import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_test/flutter_test.dart';

import 'deep_zoom_oracle.dart';

const _bits = 256;
const _size = 128;
const _iterations = 1500;

void main() {
  test('128px deep views agree with direct BigInt iteration', () {
    final clock = Stopwatch()..start();
    final mandelbrot = DeepPoint.parse('0', '1', bits: _bits);
    final juliaC = DeepPoint.parse('-0.8', '0.156', bits: _bits);
    // The repelling fixed point (1 - sqrt(1 - 4c)) / 2, evaluated in
    // decimal with 105 significant digits before rounding to this grid.
    final juliaCenter = DeepPoint.parse(
      '-0.52750311864353461078974640244491533756674594781170816033987519700320301109745138718922408418720970362853',
      '0.0759121783522878670718141948263480463664221948479780225397325934491868915030789599073183885536208357915215',
      bits: _bits,
    );
    final paletteBytes = Uint8List.fromList([
      for (var i = 0; i < 256; i++) ...[i, (i * 3) % 256, 255 - i, 255],
    ]);
    for (final (center, zoom, formula, constant, palette) in [
      (
        mandelbrot,
        1e20,
        DeepOracleFormula.mandelbrot,
        null,
        const DeepOraclePalette.scheme0(),
      ),
      (
        mandelbrot,
        1e29,
        DeepOracleFormula.mandelbrot,
        null,
        const DeepOraclePalette.scheme0(),
      ),
      (
        juliaCenter,
        1e20,
        DeepOracleFormula.julia,
        juliaC,
        DeepOraclePalette.texture(paletteBytes),
      ),
    ]) {
      final rgba = renderDeepOracle(
        center: center,
        zoom: zoom,
        size: _size,
        iterations: _iterations,
        formula: formula,
        juliaC: constant,
        palette: palette,
      );
      final oracle = DeepOracle(
        center: center,
        zoom: zoom,
        size: _size,
        iterations: _iterations,
        formula: formula,
        juliaC: constant,
      );
      final random = math.Random(546);
      final pixels = <int>{};
      while (pixels.length < 48) {
        pixels.add(random.nextInt(_size * _size));
      }
      for (final pixel in pixels) {
        final x = pixel % _size, y = pixel ~/ _size;
        final point = center
            .translate(
              (x + 0.5 - _size / 2) / _size / zoom,
              (y + 0.5 - _size / 2) / _size / zoom,
            )
            .withBits(_bits);
        final expected = _directEscape(
          constant ?? point,
          constant == null ? null : point,
          _iterations,
        );
        expect(
          oracle.escapeAt(x, y)?.iteration,
          expected,
          reason: '${formula.name} at $zoom, pixel ($x, $y)',
        );
      }
      expect(rgba, hasLength(_size * _size * 4));
      final columns = _countColumns(rgba);
      expect(columns, greaterThanOrEqualTo(32));
      // Keep a compact numerical receipt with the test run.
      // ignore: avoid_print
      print(
        '${formula.name} at $zoom: 48 exact escape checks, $columns distinct columns',
      );
    }
    clock.stop();
    // ignore: avoid_print
    print('Deep zoom oracle: ${clock.elapsedMilliseconds} ms');
    expect(clock.elapsed, lessThan(const Duration(seconds: 60)));
  }, timeout: const Timeout(Duration(seconds: 60)));

  for (final formula in [
    DeepOracleFormula.burningShip,
    DeepOracleFormula.buffalo,
    DeepOracleFormula.celtic,
  ]) {
    test('${formula.name} folds agree with direct BigInt iteration', () {
      // Binary-exact offsets on both sides of the centre exercise changes
      // of sign in the folded terms and include escaping pixels.
      final center = DeepPoint.parse('-0.75', '0.5', bits: _bits);
      const zoom = 2.0, size = 4, iterations = 12;
      final oracle = DeepOracle(
        center: center,
        zoom: zoom,
        size: size,
        iterations: iterations,
        formula: formula,
      );
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          final point = center.translate((x - 1.5) / 8, (y - 1.5) / 8);
          expect(
            oracle.escapeAt(x, y)?.iteration,
            _directEscape(point, null, iterations, formula: formula),
            reason: '${formula.name} pixel ($x, $y)',
          );
        }
      }
    });
  }

  test(
    'Julia continues on the critical orbit when its centre reference ends',
    () {
      final c = DeepPoint.parse('0', '0', bits: _bits);
      final center = DeepPoint.parse('3', '0', bits: _bits);
      // Centre orbit is 3, 9 and stops. The middle-left pixel starts at
      // 1.75 + 0i and escapes on step two, after the centre orbit runs out.
      final oracle = DeepOracle(
        center: center,
        zoom: 4 / 15,
        size: 3,
        iterations: 5,
        formula: DeepOracleFormula.julia,
        juliaC: c,
      );
      expect(oracle.escapeAt(0, 1)?.iteration, 2);
      expect(oracle.escapeAt(2, 1)?.iteration, 1);
    },
  );

  test(
    'palette sampling follows the shader mapping and interior stays black',
    () {
      final c = DeepPoint.parse('0', '0', bits: _bits);
      final palette = DeepOraclePalette.texture(
        Uint8List.fromList([
          // At step one, z=8² -> t=(4-log2(log2(4096)))/64 < 1/4.
          128, 0, 255, 255, 0, 255, 0, 255, 255, 0, 0, 255, 0, 0, 255, 255,
        ]),
      );
      Uint8List render(String x) => renderDeepOracle(
        center: DeepPoint.parse(x, '0', bits: _bits),
        zoom: 1e20,
        size: 1,
        iterations: 5,
        formula: DeepOracleFormula.julia,
        juliaC: c,
        palette: palette,
      );
      expect(render('8'), [188, 0, 255, 255]);
      expect(render('0'), [0, 0, 0, 255]);
    },
  );
}

int? _directEscape(
  DeepPoint c,
  DeepPoint? z0,
  int iterations, {
  DeepOracleFormula formula = DeepOracleFormula.mandelbrot,
}) {
  final grid = BigInt.two.pow(c.bits);
  final limit = BigInt.from(16) * grid * grid;
  // Independent flooring via Euclidean remainder, not arithmetic shifts.
  BigInt onGrid(BigInt numerator) => (numerator - numerator % grid) ~/ grid;
  var x = z0?.mx ?? BigInt.zero, y = z0?.my ?? BigInt.zero;
  for (var step = 1; step <= iterations; step++) {
    final (re, im) = switch (formula) {
      DeepOracleFormula.burningShip => (
        x.pow(2) - y.pow(2),
        BigInt.two * x.abs() * y.abs(),
      ),
      DeepOracleFormula.buffalo => (
        (x.pow(2) - y.pow(2)).abs(),
        (BigInt.two * x * y).abs(),
      ),
      DeepOracleFormula.celtic => (
        (x.pow(2) - y.pow(2)).abs(),
        BigInt.two * x * y,
      ),
      _ => (x.pow(2) - y.pow(2), BigInt.two * x * y),
    };
    (x, y) = (onGrid(re) + c.mx, onGrid(im) + c.my);
    if (x.pow(2) + y.pow(2) > limit) return step;
  }
  return null;
}

int _countColumns(Uint8List rgba) {
  final signatures = <String>{};
  final column = Uint8List(_size * 4);
  for (var x = 0; x < _size; x++) {
    for (var y = 0; y < _size; y++) {
      column.setRange(y * 4, y * 4 + 4, rgba, (y * _size + x) * 4);
    }
    signatures.add(base64Encode(column));
  }
  return signatures.length;
}
