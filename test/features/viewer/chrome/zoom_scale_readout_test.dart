import 'dart:math' as math;

import 'package:flutter_fractals/features/viewer/chrome/zoom_scale_readout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses floor at and between decimal thresholds', () {
    expect(zoomScaleReadout(1)?.exponent, 0);
    expect(zoomScaleReadout(1000)?.exponent, 3);
    expect(zoomScaleReadout(1e9)?.exponent, 9);
    expect(zoomScaleReadout(1e12)?.exponent, 12);
    expect(zoomScaleReadout(999.9999999999999)?.exponent, 2);
    expect(zoomScaleReadout(999999999999.9999)?.exponent, 11);
  });

  test('each decade has a distinct, progressively smaller comparison', () {
    final comparisons = <ZoomScaleComparison>{};
    for (var exponent = 0; exponent <= 12; exponent++) {
      final scale = zoomScaleReadout(math.pow(10, exponent).toDouble())!;
      expect(scale.exponent, exponent);
      expect(scale.comparison.widthInMetres,
          closeTo(math.pow(10, -exponent), 1e-16));
      expect(comparisons.add(scale.comparison), isTrue);
    }
  });

  test('does not read out zoomed-out or invalid values', () {
    for (final zoom in [
      0.99,
      0.0,
      -1.0,
      double.nan,
      double.infinity,
      double.negativeInfinity
    ]) {
      expect(zoomScaleReadout(zoom), isNull);
    }
  });
}
