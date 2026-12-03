import 'dart:typed_data';

import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/renderer/policy/backend_policy.dart';
import 'package:flutter_fractals/features/viewer/diagnostics/gpu_health_probe.dart';
import 'package:flutter_test/flutter_test.dart';

// RGBA frame helpers — blackThreshold=8, so R>8 || G>8 || B>8 = non-black.

Uint8List _makeFrame(int width, int height, {int r = 0, int g = 0, int b = 0}) {
  final bytes = Uint8List(width * height * 4);
  for (var i = 0; i < bytes.length; i += 4) {
    bytes[i] = r;
    bytes[i + 1] = g;
    bytes[i + 2] = b;
    bytes[i + 3] = 255;
  }
  return bytes;
}

// 4x4 all-black → centerNonBlack=false, histogramSane=false
final Uint8List _blackFrame = _makeFrame(4, 4);

// 4x4 colorful → centerNonBlack=true, histogramSane=true
final Uint8List _healthyFrame = _makeFrame(4, 4, r: 128, g: 100, b: 150);

Uint8List _healthyFrameWithBlackCenter() {
  final frame = _makeFrame(4, 4, r: 128, g: 100, b: 150);
  final center = ((2 * 4) + 2) * 4;
  frame.fillRange(center, center + 3, 0);
  return frame;
}

// 40x90 mostly interior, with 20 colored pixels in a single boundary row.
final Uint8List _boundaryBandFrame = _makeFrame(40, 90)
  ..setRange(0, 20 * 4, _makeFrame(20, 1, r: 128, g: 100, b: 150));

void main() {
  group('GpuHealthProbe.evaluateFrame', () {
    test('healthy frame keeps streak at 0 and healthFailed=false', () {
      final probe = GpuHealthProbe();
      probe.beginProbe();
      final result = probe.evaluateFrame(
        frameData: _healthyFrame,
        width: 4,
        height: 4,
      );
      probe.endProbe();

      expect(result.probeFailed, isFalse);
      expect(result.failureStreak, 0);
      expect(result.healthFailed, isFalse);
      expect(probe.gpuHealthFailed, isFalse);
      expect(probe.lastGpuNonBlackRatio, 1.0);
      expect(probe.lastGpuCenterNonBlack, isTrue);
      expect(probe.lastGpuHistogramSane, isTrue);
      expect(probe.lastGpuSampleCount, 16);
    });

    test('black center does not fail an otherwise healthy fractal frame', () {
      final probe = GpuHealthProbe();
      probe.beginProbe();
      final result = probe.evaluateFrame(
        frameData: _healthyFrameWithBlackCenter(),
        width: 4,
        height: 4,
      );
      probe.endProbe();

      expect(result.centerNonBlack, isFalse);
      expect(result.nonBlackRatio, 15 / 16);
      expect(result.histogramSane, isTrue);
      expect(result.probeFailed, isFalse);
      expect(result.failureStreak, 0);
      expect(result.healthFailed, isFalse);
    });

    test('a thin boundary band passes without changing the histogram', () {
      final probe = GpuHealthProbe();
      for (var i = 0; i < 2; i++) {
        probe.beginProbe();
        final result = probe.evaluateFrame(
          frameData: _boundaryBandFrame,
          width: 40,
          height: 90,
        );
        probe.endProbe();

        expect(result.histogramSane, isFalse);
        expect(result.nonBlackRatio, closeTo(20 / 3600, 1e-9));
        expect(probe.lastGpuHistogramSane, isFalse);
        expect(result.probeFailed, isFalse);
        expect(result.failureStreak, 0);
        expect(result.healthFailed, isFalse);
        expect(probe.gpuHealthFailed, isFalse);
        expect(probe.needsConfirmationProbe, isFalse);
      }
    });

    test('single black frame: streak=1, healthFailed=false (needs 2)', () {
      final probe = GpuHealthProbe();
      probe.beginProbe();
      final result = probe.evaluateFrame(
        frameData: _blackFrame,
        width: 4,
        height: 4,
      );
      probe.endProbe();

      expect(result.probeFailed, isTrue);
      expect(result.failureStreak, 1);
      expect(result.healthFailed, isFalse);
      expect(probe.gpuHealthFailed, isFalse);
    });

    test('confirmation probe is needed only for an unconfirmed failure', () {
      final probe = GpuHealthProbe();
      expect(probe.needsConfirmationProbe, isFalse);

      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      expect(probe.needsConfirmationProbe, isTrue);

      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      expect(probe.gpuHealthFailed, isTrue);
      expect(probe.needsConfirmationProbe, isFalse);

      probe.resetHealth();
      expect(probe.needsConfirmationProbe, isFalse);
    });

    test('two consecutive black frames: streak=2, healthFailed=true', () {
      final probe = GpuHealthProbe();

      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();

      probe.beginProbe();
      final result =
          probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();

      expect(result.failureStreak, 2);
      expect(result.healthFailed, isTrue);
      expect(probe.gpuHealthFailed, isTrue);
    });

    test('healthy frame after two failures resets streak to 0', () {
      final probe = GpuHealthProbe();

      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();
      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();

      // Probe is now failed. A healthy frame recovers it.
      probe.beginProbe();
      final result =
          probe.evaluateFrame(frameData: _healthyFrame, width: 4, height: 4);
      probe.endProbe();

      expect(result.probeFailed, isFalse);
      expect(result.failureStreak, 0);
      expect(result.healthFailed, isFalse);
      expect(probe.gpuHealthFailed, isFalse);
    });

    test('forceProbeFailure=true: single frame triggers healthFailed', () {
      final probe = GpuHealthProbe(forceProbeFailure: true);
      probe.beginProbe();
      final result = probe.evaluateFrame(
        frameData: _healthyFrame, // healthy pixels, but forced to fail
        width: 4,
        height: 4,
      );
      probe.endProbe();

      expect(result.probeFailed, isTrue);
      expect(result.failureStreak, 1);
      expect(result.healthFailed, isTrue); // required=1 in forced mode
      expect(probe.gpuHealthFailed, isTrue);
    });
  });

  group('GpuHealthProbe.resetHealth', () {
    test('clears gpuHealthFailed and failureStreak', () {
      final probe = GpuHealthProbe();

      // Drive to failed state.
      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();
      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();

      expect(probe.gpuHealthFailed, isTrue);

      probe.resetHealth();

      expect(probe.gpuHealthFailed, isFalse);

      // Confirm next single failure no longer trips healthFailed (streak reset).
      probe.beginProbe();
      final result =
          probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();

      expect(result.failureStreak, 1);
      expect(result.healthFailed, isFalse);
    });
  });

  group('GpuHealthProbe.recordProbeError', () {
    test('stores the error in lastGpuHealthError', () {
      final probe = GpuHealthProbe();
      expect(probe.lastGpuHealthError, isNull);

      final err = Exception('simulated capture timeout');
      probe.recordProbeError(err);

      expect(probe.lastGpuHealthError, err);
    });
  });

  group('GpuHealthProbe.beginProbe / endProbe', () {
    test('beginProbe resets gpuProbeBackendSwitches counter', () {
      final probe = GpuHealthProbe();

      // First probe cycle.
      probe.beginProbe();
      expect(probe.gpuProbeBackendSwitches, 0);
      probe.endProbe();

      // Second probe cycle resets even if first left a count > 0 somehow.
      probe.beginProbe();
      expect(probe.gpuProbeBackendSwitches, 0);
      probe.endProbe();
    });
  });

  group('GpuHealthProbe.decide', () {
    late FractalController controller;

    setUp(() {
      controller = FractalController(ModuleRegistry());
    });

    tearDown(() {
      controller.dispose();
    });

    test('no backend change returns GpuBackendUpdate.none', () {
      final probe = GpuHealthProbe();

      final update = probe.decide(
        mode: RendererBackendMode.auto,
        moduleId: controller.module.id,
        isAndroid: false,
        isWeb: false,
        controller: controller,
      );

      expect(update.captureSnapshot, isFalse);
      expect(probe.backendDecision.backend, RendererBackend.gpu);
    });

    test('two mostly interior frames keep the GPU backend', () {
      final probe = GpuHealthProbe();
      for (var i = 0; i < 2; i++) {
        probe.beginProbe();
        probe.evaluateFrame(
          frameData: _boundaryBandFrame,
          width: 40,
          height: 90,
        );
        probe.endProbe();
      }

      probe.decide(
        mode: RendererBackendMode.auto,
        moduleId: controller.module.id,
        isAndroid: false,
        isWeb: false,
        controller: controller,
      );

      expect(probe.backendDecision.backend, RendererBackend.gpu);
    });

    test('GPU→CPU transition after health failure: captureSnapshot=true', () {
      final probe = GpuHealthProbe();
      final blackFrame = _makeFrame(40, 90);

      probe.beginProbe();
      final first =
          probe.evaluateFrame(frameData: blackFrame, width: 40, height: 90);
      probe.endProbe();
      expect(first.probeFailed, isTrue);
      expect(first.healthFailed, isFalse);

      probe.beginProbe();
      final second =
          probe.evaluateFrame(frameData: blackFrame, width: 40, height: 90);
      probe.endProbe();
      expect(second.healthFailed, isTrue);
      expect(probe.gpuHealthFailed, isTrue);

      final update = probe.decide(
        mode: RendererBackendMode.auto,
        moduleId: controller.module.id,
        isAndroid: false,
        isWeb: false,
        controller: controller,
      );

      expect(update.captureSnapshot, isTrue);
      expect(probe.backendDecision.backend, RendererBackend.cpu);
      expect(probe.backendDecision.reasonCode,
          FallbackReasonCode.gpuHealthCheckFailed);
    });

    test('a switch refused inside the 500 ms window reports when to retry',
        () {
      var now = DateTime(2026, 1, 1, 12);
      final probe = GpuHealthProbe(clock: () => now);
      final moduleId = controller.module.id;
      GpuBackendUpdate decide() => probe.decide(
            mode: RendererBackendMode.auto,
            moduleId: moduleId,
            isAndroid: false,
            isWeb: false,
            controller: controller,
          );
      expect(decide().retryAfter, isNull);

      // GPU -> CPU after a health failure.
      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();
      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();
      now = now.add(const Duration(seconds: 1));
      expect(decide().captureSnapshot, isTrue);
      expect(probe.backendDecision.backend, RendererBackend.cpu);

      // Policy says GPU again 100 ms later on the same module: refused.
      probe.resetHealth();
      now = now.add(const Duration(milliseconds: 100));
      final refused = decide();
      expect(probe.backendDecision.backend, RendererBackend.cpu);
      expect(refused.retryAfter, const Duration(milliseconds: 400));

      // Retrying when the window ends applies the switch.
      now = now.add(refused.retryAfter!);
      final applied = decide();
      expect(probe.backendDecision.backend, RendererBackend.gpu);
      expect(applied.retryAfter, isNull);
    });

    test('resetHealth after failure allows GPU on next decide', () {
      final probe = GpuHealthProbe();

      // Drive to failed state and commit the CPU switch.
      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();
      probe.beginProbe();
      probe.evaluateFrame(frameData: _blackFrame, width: 4, height: 4);
      probe.endProbe();
      probe.decide(
        mode: RendererBackendMode.auto,
        moduleId: controller.module.id,
        isAndroid: false,
        isWeb: false,
        controller: controller,
      );
      expect(probe.backendDecision.backend, RendererBackend.cpu);

      // User resets health and switches to a new module (bypasses hysteresis).
      probe.resetHealth();
      const newModuleId = 'julia';

      final update = probe.decide(
        mode: RendererBackendMode.auto,
        moduleId: newModuleId,
        isAndroid: false,
        isWeb: false,
        controller: controller,
      );

      expect(update.captureSnapshot, isFalse);
      expect(probe.backendDecision.backend, RendererBackend.gpu);
    });
  });
}
