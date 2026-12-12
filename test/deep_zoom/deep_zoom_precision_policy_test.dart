import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/features/renderer/policy/precision_ladder_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = PrecisionLadderPolicy();

  group('PrecisionLadderPolicy deep-zoom routing', () {
    test('routes Mandelbrot through contiguous DF2 and perturbation bands', () {
      for (final (zoom, path) in [
        (1e4, PrecisionLadderRenderPath.gpuDoubleFloat),
        (5e6, PrecisionLadderRenderPath.gpuDoubleFloat),
        (9.9e9, PrecisionLadderRenderPath.gpuDoubleFloat),
        (1e10, PrecisionLadderRenderPath.gpuPerturbation),
        (1e12, PrecisionLadderRenderPath.gpuPerturbation),
        (1e29, PrecisionLadderRenderPath.gpuPerturbation),
        (1e30, PrecisionLadderRenderPath.cpu),
      ]) {
        final decision = policy.decide(
          moduleId: 'mandelbrot',
          dimension: FractalDimension.twoD,
          zoom: zoom,
        );
        expect(decision.renderPath, path, reason: 'Mandelbrot at $zoom');
      }
    });

    test('routes native default deep zoom to CPU without exposing thresholds',
        () {
      final below = policy.decide(
        moduleId: 'householder',
        dimension: FractalDimension.twoD,
        zoom: 9.9e6,
      );
      final cpu = policy.decide(
        moduleId: 'householder',
        dimension: FractalDimension.twoD,
        zoom: 1e7,
      );

      expect(below.renderPath, PrecisionLadderRenderPath.gpuFloat);
      expect(cpu.renderPath, PrecisionLadderRenderPath.cpu);
      expect(policy.gpuRenderableCeilingZoom('householder'), 1e7);
    });

    test('keeps unknown synthetic CPU fallback off CPU Precision', () {
      final decision = policy.decide(
        moduleId: 'unknown_fractal',
        dimension: FractalDimension.twoD,
        zoom: 1e7,
      );

      expect(decision.renderPath, PrecisionLadderRenderPath.gpuFloat);
      expect(policy.gpuRenderableCeilingZoom('unknown_fractal'), 1e7);
    });

    test('keeps invalid zoom samples below precision routing thresholds', () {
      for (final zoom in [double.nan, double.negativeInfinity]) {
        final decision = policy.decide(
          moduleId: 'mandelbrot',
          dimension: FractalDimension.twoD,
          zoom: zoom,
        );

        expect(decision.renderPath, PrecisionLadderRenderPath.gpuFloat);
      }
    });
  });
}
