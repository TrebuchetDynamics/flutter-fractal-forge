import 'dart:async';

import 'package:fractal_engine_bridge/fractal_engine_bridge.dart'
    show MandelbrotCopy;

import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/auto_explore/auto_explore_service.dart';
import 'package:flutter_fractals/features/viewer/export/viewer_export_session.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

/// Captures the first changed zoom, not whichever phase is active after a sleep.
Future<double> nextZoomChange(FractalController controller) {
  final initialZoom = controller.view.zoom;
  final changed = Completer<double>();
  void listener() {
    if (controller.view.zoom == initialZoom) return;
    controller.removeListener(listener);
    changed.complete(controller.view.zoom);
  }

  controller.addListener(listener);
  addTearDown(() => controller.removeListener(listener));
  return changed.future.timeout(const Duration(seconds: 2));
}

void main() {
  final detailed = AutoExploreFrameSample(
    width: 32,
    height: 32,
    brightness: List.generate(32 * 32, (i) {
      final x = i % 32;
      final y = i ~/ 32;
      return x >= 20 && x < 28 && y >= 4 && y < 12
          ? ((x + y) % 2).toDouble()
          : 0.5;
    }),
  );
  final uniform = AutoExploreFrameSample(
    width: 32,
    height: 32,
    brightness: List.filled(32 * 32, 0.5),
  );

  group('mini-copy dives', () {
    const copy =
        MandelbrotCopy(x: -1.7548776662466927, y: 0, period: 3, size: 0.019);

    testWidgets('stops on the nucleus and reports exactly one continuous dive',
        (tester) async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry)
        ..selectModule(registry.byId('mandelbrot'), animate: false);
      var dives = 0;
      var currentAtCompletion = false;
      final service = AutoExploreService(
        controller: controller,
        config:
            const AutoExploreConfig(travelDuration: Duration(milliseconds: 1)),
        miniCopyCandidates: () async => [copy],
        miniCopyEnabled: () => true,
        frameSampler: () =>
            fail('Mini-copy dives must not sample for discovery'),
        onDiveComplete: (isCurrent) {
          currentAtCompletion = isCurrent();
          dives++;
        },
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();
      await tester.pump(const Duration(milliseconds: 1));
      // Playback measures wall time, not the widget test's fake timer.
      await tester.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 10),
          ));
      await tester.pump(const Duration(milliseconds: 16));
      expect(service.isExploring, isFalse);
      expect(controller.view.pan, Vector2(copy.x, copy.y));
      final finalZoom = controller.view.zoom;
      await tester.pump(const Duration(minutes: 4));
      expect(controller.view.zoom, finalZoom);
      expect(dives, 1);
      expect(currentAtCompletion, isTrue);
    });

    testWidgets('a declined tour handoff leaves the finished copy framed',
        (tester) async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry)
        ..selectModule(registry.byId('mandelbrot'), animate: false);
      final handoff = Completer<void>();
      var plans = 0;
      var dives = 0;
      final service = AutoExploreService(
        controller: controller,
        config:
            const AutoExploreConfig(travelDuration: Duration(milliseconds: 1)),
        miniCopyCandidates: () async {
          plans++;
          return [
            copy,
            const MandelbrotCopy(x: -1.9408, y: 0, period: 4, size: 0.001),
          ];
        },
        miniCopyEnabled: () => true,
        onDiveComplete: (_) {
          dives++;
          return handoff.future;
        },
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 10),
          ));
      await tester.pump(const Duration(milliseconds: 16));
      expect(dives, 1);
      expect(service.isExploring, isTrue);
      final finished = controller.view;
      expect(finished.pan, Vector2(copy.x, copy.y));

      // For example, navigation became blocked while the tour was fading.
      handoff.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(service.isExploring, isFalse);
      expect(plans, 1);
      expect(dives, 1);
      expect(controller.view.pan, finished.pan);
      expect(controller.view.zoom, finished.zoom);
    });

    testWidgets('pausing discards an in-flight nucleus search', (tester) async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry)
        ..selectModule(registry.byId('mandelbrot'), animate: false);
      final pending = Completer<List<MandelbrotCopy>>();
      final service = AutoExploreService(
        controller: controller,
        miniCopyCandidates: () => pending.future,
        miniCopyEnabled: () => true,
        onDiveComplete: (_) => fail('A cancelled search is not a dive'),
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      final initial = controller.view;
      service.start();
      await tester.pump();
      service.pause();
      pending.complete([copy]);
      await tester.pump(const Duration(seconds: 1));
      expect(service.isPaused, isTrue);
      expect(controller.view.pan, initial.pan);
      expect(controller.view.zoom, initial.zoom);
    });
  });

  group('AutoExploreService detail seeking', () {
    testWidgets('zooms and moves toward the sampled world point',
        (tester) async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry)
        ..selectModule(registry.byId('apollonian_gasket'), animate: false);
      final service = AutoExploreService(
        controller: controller,
        frameSampler: () => detailed,
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      final start = controller.view;
      final target = detailed.detailTarget()!;
      final world = start.pan + Vector2(target.x, target.y) / start.zoom;

      service.start();
      await tester.pump(const Duration(seconds: 2));
      expect(controller.view.zoom, greaterThan(start.zoom));
      expect((controller.view.pan - world).length,
          lessThan((start.pan - world).length));
      service.stop();
    });

    testWidgets('backs out without changing pan when initially flat',
        (tester) async {
      final controller = FractalController(ModuleRegistry())..updateZoom(4);
      final service = AutoExploreService(
          controller: controller, frameSampler: () => uniform);
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      final start = controller.view;
      controller.addListener(() {
        expectSync(controller.view.zoom, lessThanOrEqualTo(start.zoom));
        expectSync(controller.view.pan, start.pan);
      });

      service.start();
      await tester.pump(const Duration(seconds: 2));
      expect(controller.view.zoom, lessThan(start.zoom));
      service.stop();
    });

    testWidgets('a flat view below the explore floor stays still',
        (tester) async {
      final controller = FractalController(ModuleRegistry())..updateZoom(0.1);
      var samples = 0;
      final service = AutoExploreService(
        controller: controller,
        frameSampler: () {
          samples++;
          return uniform;
        },
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      var writes = 0;
      controller.addListener(() => writes++);

      service.start();
      await tester.pump(const Duration(milliseconds: 999));
      expect(samples, 1);
      await tester.pump(const Duration(milliseconds: 1));
      expect(samples, 2);
      expect(writes, 0);
      service.stop();
    });

    for (final mode in ['no sampler', 'missing frame', 'failed read', '3D']) {
      testWidgets('$mode keeps zoom-only behaviour', (tester) async {
        final registry = ModuleRegistry();
        final controller = FractalController(registry);
        if (mode == '3D') {
          controller.selectModule(registry.byId('mandelbulb'), animate: false);
        }
        var samples = 0;
        final service = AutoExploreService(
          controller: controller,
          frameSampler: mode == 'no sampler'
              ? null
              : () {
                  samples++;
                  if (mode == 'failed read') throw StateError('read failed');
                  return mode == '3D' ? detailed : null;
                },
        );
        addTearDown(controller.dispose);
        addTearDown(service.dispose);
        final start = controller.view;
        controller
            .addListener(() => expectSync(controller.view.pan, start.pan));

        service.start();
        await tester.pump(const Duration(seconds: 2));
        expect(controller.view.zoom, greaterThan(start.zoom));
        if (mode == '3D') expect(samples, 0);
        service.stop();
      });
    }

    testWidgets(
        'samples at one-second intervals and backs out when detail is lost',
        (tester) async {
      final controller = FractalController(ModuleRegistry())..updateZoom(4);
      var samples = 0;
      final service = AutoExploreService(
        controller: controller,
        frameSampler: () async {
          if (++samples == 2) throw StateError('read failed');
          return samples < 3 ? detailed : uniform;
        },
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();
      await tester.pump(const Duration(milliseconds: 999));
      expect(samples, 1);
      await tester.pump(const Duration(milliseconds: 1));
      expect(samples, 2);
      await tester.pump(const Duration(seconds: 1));
      expect(samples, 3);
      final turn = controller.view;
      await tester.pump(const Duration(seconds: 1));
      expect(samples, 3);
      expect(controller.view.zoom, lessThan(turn.zoom));
      expect(controller.view.pan, turn.pan);
      service.stop();
    });

    AutoExploreFrameSample withContrast(double contrast) =>
        AutoExploreFrameSample(
          width: detailed.width,
          height: detailed.height,
          brightness: [
            for (final value in detailed.brightness)
              0.5 + (value - 0.5) * contrast,
          ],
        );
    final gradient = AutoExploreFrameSample(
      width: 32,
      height: 32,
      brightness: List.generate(32 * 32, (i) => 0.425 + 0.15 * (i % 32) / 31),
    );
    final faintLines = AutoExploreFrameSample(
      width: 32,
      height: 32,
      brightness: List.generate(
          32 * 32,
          (i) => switch (i ~/ 32) {
                8 => 0.39,
                24 => 0.61,
                _ => 0.5,
              }),
    );
    const plannedPeak = 8.0;
    const detailLeg = AutoExploreConfig(
      maxZoom: plannedPeak,
      travelDuration: Duration(seconds: 1),
      maxDurationScale: 1,
    );

    for (final (name, framesBeforeTurn) in [
      (
        'large drop from the best in-leg detail',
        [
          withContrast(
              0.5), // 0.00390625; the gradient retains over 25% of this.
          detailed, // 0.015625; the gradient retains only 13% of this peak.
          gradient, // ~0.001996, above the absolute floor.
        ]
      ),
      (
        'detail below the absolute floor',
        [
          withContrast(0.4), // 0.0025; faint lines still retain 30% of this.
          faintLines, // 0.00075625, above the old uniform threshold.
        ]
      ),
    ]) {
      testWidgets('turns back from $name', (tester) async {
        final controller = FractalController(ModuleRegistry())..updateZoom(4);
        final frames = [...framesBeforeTurn, faintLines];
        final sampledZooms = <double>[];
        final zooms = <double>[];
        final completions = <double>[];
        controller.addListener(() => zooms.add(controller.view.zoom));
        final service = AutoExploreService(
          controller: controller,
          config: detailLeg,
          onDiveComplete: (_) => completions.add(controller.view.zoom),
          frameSampler: () {
            sampledZooms.add(controller.view.zoom);
            final index = sampledZooms.length - 1;
            return index < frames.length ? frames[index] : null;
          },
        );
        addTearDown(controller.dispose);
        addTearDown(service.dispose);

        service.start();
        await tester.pump();
        // Timers use fake time, but the camera's Stopwatch uses wall time.
        await tester.runAsync(() => Future<void>.delayed(
              const Duration(milliseconds: 30),
            ));
        for (final _ in framesBeforeTurn.skip(1)) {
          await tester.pump(const Duration(seconds: 1));
        }
        expect(sampledZooms, hasLength(framesBeforeTurn.length));
        final turnZoom = controller.view.zoom;
        expect(turnZoom, inExclusiveRange(4, plannedPeak));
        zooms.clear();
        await tester.runAsync(() => Future<void>.delayed(
              const Duration(milliseconds: 30),
            ));
        await tester.pump(const Duration(seconds: 1));

        expect(sampledZooms, hasLength(framesBeforeTurn.length),
            reason: 'Must turn before the next faint-lines sample');
        expect(zooms, isNotEmpty);
        expect(zooms, everyElement(lessThan(turnZoom)),
            reason: 'Camera must back out from zoom $turnZoom');
        expect(completions, isEmpty,
            reason: 'Continuation must wait for the outward leg');

        await tester.runAsync(() => Future<void>.delayed(
              detailLeg.travelDuration,
            ));
        await tester.pump(const Duration(milliseconds: 17));
        service.stop();
        expect(controller.view.zoom, AutoExploreConfig.defaultMinZoom);
        expect(completions, [AutoExploreConfig.defaultMinZoom],
            reason: 'A deliberate turn still completes a dive at the floor');
      });
    }

    for (final missingInitialSample in [false, true]) {
      testWidgets(
          'turns at the first mostly black frame despite its variance '
          '(${missingInitialSample ? 'no initial sample' : 'structured start'})',
          (tester) async {
        const side = 20;
        AutoExploreFrameSample frame(
                double Function(int x, int y) brightness) =>
            AutoExploreFrameSample(
              width: side,
              height: side,
              brightness: List.generate(
                side * side,
                (i) => brightness(i % side, i ~/ side),
              ),
            );
        final frames = [
          frame((x, y) => (x + y).isEven ? 0.25 : 0.75),
          frame((x, y) => x < 6 && y < 6 ? 0.548 : 0), // 91% black
          frame((x, y) => x < 4 && y < 3 ? 0.181 : 0), // 97% black
        ];
        expect(frames[0].brightnessVariance, closeTo(0.0625, 1e-9));
        expect(frames[1].brightnessVariance, closeTo(0.0246, 1e-5));
        expect(frames[2].brightnessVariance, closeTo(0.00095, 1e-5));

        final registry = ModuleRegistry();
        final controller = FractalController(registry)
          ..selectModule(registry.byId('mandelbrot'), animate: false)
          ..updateZoom(4);
        final sampledZooms = <double>[];
        final service = AutoExploreService(
          controller: controller,
          frameSampler: () {
            final index = sampledZooms.length;
            sampledZooms.add(controller.view.zoom);
            if (missingInitialSample && index == 0) return null;
            return index < frames.length ? frames[index] : null;
          },
        );
        addTearDown(controller.dispose);
        addTearDown(service.dispose);

        Future<void> advance(Duration fakeTime) async {
          // The sampling timers use fake time; the camera uses wall time.
          await tester.runAsync(() => Future<void>.delayed(
                const Duration(milliseconds: 30),
              ));
          await tester.pump(fakeTime);
        }

        service.start();
        await tester.pump();
        await advance(const Duration(seconds: 1));
        expect(sampledZooms, hasLength(2));
        final firstMostlyBlackZoom = controller.view.zoom;
        await advance(const Duration(milliseconds: 500));
        final nextZoom = controller.view.zoom;
        await advance(const Duration(milliseconds: 500));
        await advance(const Duration(milliseconds: 500));
        final laterZoom = controller.view.zoom;
        service.stop();

        expect(firstMostlyBlackZoom, greaterThan(4));
        expect(nextZoom, lessThan(firstMostlyBlackZoom),
            reason: 'Expected to back out after the 91% black sample; '
                'sampled at $sampledZooms, then zoomed to $nextZoom after the '
                'second sample and $laterZoom after the third sample was due.');
        expect(sampledZooms, hasLength(2),
            reason: 'The 97% black frame is too late to start backing out.');
      });
    }

    testWidgets('sustained structure reaches the planned peak', (tester) async {
      final controller = FractalController(ModuleRegistry())..updateZoom(4);
      final frames = [withContrast(0.5), detailed, withContrast(0.8)];
      final sampledZooms = <double>[];
      final service = AutoExploreService(
        controller: controller,
        config: detailLeg,
        frameSampler: () {
          sampledZooms.add(controller.view.zoom);
          return frames[sampledZooms.length - 1];
        },
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      final start = controller.view;
      final target = frames.first.detailTarget()!;
      final world = start.pan + Vector2(target.x, target.y) / start.zoom;

      service.start();
      await tester.pump(const Duration(seconds: 2));
      expect(sampledZooms, hasLength(frames.length));
      await tester.runAsync(() => Future<void>.delayed(
            detailLeg.travelDuration,
          ));
      await tester.pump(const Duration(milliseconds: 17));
      expect(controller.view.zoom, plannedPeak);
      expect(controller.view.pan, world);
      service.stop();
    });

    for (final (name, interrupt)
        in <(String, void Function(AutoExploreService))>[
      ('pause', (service) => service.pause()),
      ('gesture', (service) => service.onUserInteractionStart()),
      ('hidden', (service) => service.setAppVisible(false)),
    ]) {
      testWidgets(
          '$name cancels detail seeking and ignores an in-flight sample',
          (tester) async {
        final controller = FractalController(ModuleRegistry());
        final pending = Completer<AutoExploreFrameSample>();
        var samples = 0;
        final service = AutoExploreService(
          controller: controller,
          frameSampler: () async {
            if (++samples == 1) return detailed;
            return pending.future;
          },
        );
        addTearDown(controller.dispose);
        addTearDown(service.dispose);
        service.start();
        await tester.pump(const Duration(seconds: 1));
        expect(samples, 2);
        expect(service.debugHasPendingAnimation, isTrue);
        var writes = 0;
        controller.addListener(() => writes++);

        interrupt(service);
        pending.complete(uniform);
        await tester.pump(const Duration(milliseconds: 16));
        expect(service.debugHasPendingAnimation, isFalse);
        await tester.pump(const Duration(seconds: 2));
        expect(writes, 0);
        expect(samples, 2);
        service.stop();
      });
    }
  });

  group('discovery', () {
    AutoExploreFrameSample frame(double high) => AutoExploreFrameSample(
          width: 2,
          height: 2,
          brightness: [0, high, high, 0],
        );

    testWidgets('subthreshold samples and small improvements stay quiet',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      // Half black, half high: population variance is high² / 4.
      final samples = [0.2, 0.26, 0.28, 0.29, 0.30, 0.33, 1.0];
      var sampled = 0;
      final discoveries = <int>[];
      final service = AutoExploreService(
        controller: controller,
        frameSampler: () => frame(samples[sampled++]),
        onDiscovery: () => discoveries.add(sampled),
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();
      await tester.pump(const Duration(milliseconds: 1));
      for (var i = 1; i <= 4; i++) {
        expect(sampled, i);
        expect(discoveries, isEmpty);
        await tester.pump(const Duration(seconds: 1));
      }
      // The first above-threshold frame (0.021025) only improves by 7.3%;
      // the next (0.0225) must beat that best, not just the below-floor best.
      expect(sampled, 5);
      expect(discoveries, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(discoveries, [6]);
      await tester.pump(const Duration(seconds: 1));
      expect(sampled, 7);
      expect(discoveries, [6]);
      service.stop();
    });

    testWidgets(
        'an inward sample can qualify during the same dive on the way out',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      final pending = Completer<AutoExploreFrameSample>();
      var sampled = 0;
      var discoveries = 0;
      final service = AutoExploreService(
        controller: controller,
        config: const AutoExploreConfig(
          travelDuration: Duration(milliseconds: 250),
          maxDurationScale: 1,
        ),
        frameSampler: () {
          if (++sampled == 1) return frame(0.2);
          return pending.future;
        },
        onDiscovery: () => discoveries++,
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();
      // Fire the in-leg sample timer without completing the wall-clock leg.
      await tester.pump(const Duration(seconds: 1));
      expect(sampled, 2);
      expect(discoveries, 0);
      await tester.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 275),
          ));
      // The timer reaches peak zoom and starts the outward leg. A discovery
      // from the pending read must not cancel or redirect that leg.
      await tester.pump(const Duration(milliseconds: 17));
      final peak = controller.view.zoom;
      pending.complete(frame(1));
      await tester.pump();
      expect(discoveries, 1);
      expect(controller.view.zoom, peak);
      await tester.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 30),
          ));
      await tester.pump(const Duration(milliseconds: 17));
      expect(controller.view.zoom, lessThan(peak));
      service.stop();
    });

    testWidgets('a failed discovery notification does not stall motion',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      final service = AutoExploreService(
        controller: controller,
        frameSampler: () => frame(1),
        onDiscovery: () => throw StateError('notification failed'),
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();
      final startZoom = controller.view.zoom;
      await tester.pump(const Duration(seconds: 1));
      expect(controller.view.zoom, greaterThan(startZoom));
      service.stop();
    });

    for (final reportCompletion in [true, false]) {
      testWidgets(
          'a completed dive resets discovery (report=$reportCompletion)',
          (tester) async {
        final controller = FractalController(ModuleRegistry());
        final events = <String>[];
        final thresholdFrame = AutoExploreFrameSample(
          width: 3,
          height: 1,
          brightness: const [0, 0, 0.3],
        );
        expect(thresholdFrame.brightnessVariance, 0.02);
        final service = AutoExploreService(
          controller: controller,
          config: const AutoExploreConfig(
              travelDuration: Duration(milliseconds: 1)),
          frameSampler: () => thresholdFrame,
          onDiscovery: () => events.add('discovery'),
          onDiveComplete: (_) => events.add('complete'),
        )..diveReportingEnabled = reportCompletion;
        addTearDown(controller.dispose);
        addTearDown(service.dispose);
        service.start();
        await tester.pump(const Duration(milliseconds: 1));
        expect(events, ['discovery']);
        for (var leg = 0; leg < 2; leg++) {
          await tester.runAsync(() => Future<void>.delayed(
                const Duration(milliseconds: 10),
              ));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(events, ['discovery', if (reportCompletion) 'complete']);
        await tester.pump(const Duration(seconds: 1));
        expect(events,
            ['discovery', if (reportCompletion) 'complete', 'discovery']);
        service.stop();
      });
    }
  });

  group('AutoExploreService', () {
    testWidgets('export during a gesture stays paused until explicit Resume',
        (tester) async {
      final controller = FractalController(ModuleRegistry());
      final service = AutoExploreService(controller: controller);
      addTearDown(() {
        service.dispose();
        controller.dispose();
      });

      service.start();
      await tester.pump(const Duration(milliseconds: 32));
      service.onUserInteractionStart();
      expect(service.pausedByUserCorrection, isTrue);
      expect(service.isPaused, isFalse);

      final plan = ViewerExportAutoExplorePausePlan.fromPlayback(
        ViewerExportAutoExplorePlayback(
          isExploring: service.isExploring,
          isPaused: service.isPaused,
          pausedByUserCorrection: service.pausedByUserCorrection,
        ),
      );
      if (plan.pauseService) service.pause();
      expect(plan.resumeWhenFinished, isFalse);
      final zoom = controller.view.zoom;
      var writes = 0;
      controller.addListener(() => writes++);

      service.onUserInteractionEnd();
      await tester.pump(const Duration(seconds: 1));
      expect(writes, 0);
      expect(controller.view.zoom, zoom);
      expect(service.isPaused, isTrue);
      expect(service.debugHasPendingAnimation, isFalse);

      service.toggle();
      await tester.pump(const Duration(milliseconds: 32));
      expect(service.isPaused, isFalse);
      expect(controller.view.zoom, isNot(zoom));
      expect(writes, greaterThan(0));
      service.stop();
    });

    testWidgets('visibility suspension requires an explicit visible resume',
        (tester) async {
      for (final playback in ['active', 'paused', 'corrected', 'idle']) {
        final controller = FractalController(ModuleRegistry());
        final service = AutoExploreService(controller: controller);
        service.speed = 2;
        if (playback != 'idle') service.start();
        await tester.pump(const Duration(milliseconds: 32));
        if (playback == 'paused') service.pause();
        if (playback == 'corrected') {
          service.onUserInteractionStart();
          controller.updateZoom(8);
        }
        final view = controller.view;
        var writes = 0;
        controller.addListener(() => writes++);

        service.setAppVisible(false);
        service.start();
        service.resume();
        service.toggle();
        service.onUserInteractionEnd();
        service.onUserCorrection();
        await tester.pump(const Duration(seconds: 1));
        expect(writes, 0, reason: playback);
        expect(controller.view.zoom, view.zoom);
        expect(controller.view.pan, view.pan);
        expect(controller.view.rotation, view.rotation);
        expect(service.debugHasPendingAnimation, isFalse);
        expect(service.speed, 2);
        expect(service.isExploring, playback != 'idle');
        expect(service.isPaused, playback != 'idle');

        service.setAppVisible(true);
        service.onUserInteractionEnd();
        service.onUserCorrection();
        await tester.pump(const Duration(seconds: 1));
        expect(writes, 0);
        service.resume();
        await tester.pump(const Duration(milliseconds: 32));
        expect(writes, greaterThan(0));
        service.dispose();
        service.resume();
        service.start();
        service.setAppVisible(true);
        final writesAtDisposal = writes;
        await tester.pump(const Duration(seconds: 1));
        expect(writes, writesAtDisposal);
        expect(service.debugHasPendingAnimation, isFalse);
        controller.dispose();
      }
    });

    test('unchanged normalized speed does not rebuild playback controls', () {
      final controller = FractalController(ModuleRegistry());
      final service = AutoExploreService(controller: controller);
      addTearDown(() {
        service.dispose();
        controller.dispose();
      });
      var notifications = 0;
      service.addListener(() => notifications++);

      service.speed = 1;
      service.speed = double.nan;
      expect(notifications, 0);
      service.speed = 3;
      service.speed = 4;
      expect(notifications, 1);
    });

    test('changing speed preserves pause and manual interaction states',
        () async {
      final controller = FractalController(ModuleRegistry());
      final service = AutoExploreService(controller: controller);
      addTearDown(() {
        service.dispose();
        controller.dispose();
      });

      service.speed = 2;
      expect(service.isExploring, isFalse);
      service.start();
      service.pause();
      final pausedZoom = controller.view.zoom;
      service.speed = 3;
      await Future<void>.delayed(const Duration(milliseconds: 32));
      expect(service.isPaused, isTrue);
      expect(controller.view.zoom, pausedZoom);
      expect(service.debugHasPendingAnimation, isFalse);

      service.resume();
      service.onUserInteractionStart();
      service.speed = 0.5;
      await Future<void>.delayed(const Duration(milliseconds: 32));
      expect(service.pausedByUserCorrection, isTrue);
      expect(controller.view.zoom, pausedZoom);
      expect(service.debugHasPendingAnimation, isFalse);
    });

    for (final speeds in [(0.5, 3.0), (3.0, 0.5)]) {
      test('applies ${speeds.$1}x to ${speeds.$2}x during a running leg',
          () async {
        final registry = ModuleRegistry();
        final controllers = [
          FractalController(registry),
          FractalController(registry),
        ];
        final services = [
          for (final controller in controllers)
            AutoExploreService(
              controller: controller,
              config: const AutoExploreConfig(
                travelDuration: Duration(seconds: 2),
                maxDurationScale: 1,
              ),
            ),
        ];
        addTearDown(() {
          for (final service in services) {
            service.dispose();
          }
          for (final controller in controllers) {
            controller.dispose();
          }
        });
        for (var i = 0; i < services.length; i++) {
          controllers[i].updateZoom(1);
          services[i].speed = speeds.$1;
          services[i].start();
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final zoomBeforeChange = controllers.first.view.zoom;
        services.first.speed = speeds.$2;
        expect(controllers.first.view.zoom, zoomBeforeChange,
            reason: 'moving the speed slider must not jump the camera');

        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(
          controllers.first.view.zoom,
          speeds.$2 > speeds.$1
              ? greaterThan(controllers.last.view.zoom * 1.5)
              : lessThan(controllers.last.view.zoom / 1.5),
          reason: 'speed must affect this leg, without waiting for its end',
        );
      });
    }

    test('dispose cancels without sending a playback update', () {
      final controller = FractalController(ModuleRegistry());
      final service = AutoExploreService(controller: controller);
      addTearDown(controller.dispose);

      var notifications = 0;
      service.addListener(() => notifications++);

      service.dispose();

      expect(notifications, 0);
    });

    test('ignores one-shot corrections during continuous user interaction',
        () async {
      final controller = FractalController(ModuleRegistry());
      controller.resetView();
      controller.updateZoom(1.0);

      final service = AutoExploreService(
        controller: controller,
        config: const AutoExploreConfig(
          travelDuration: Duration(milliseconds: 1),
        ),
      );
      addTearDown(service.dispose);
      addTearDown(controller.dispose);

      service.start();
      await Future<void>.delayed(Duration.zero);
      service.onUserInteractionStart();

      expect(service.pausedByUserCorrection, isTrue);

      controller.updateZoom(2.0);
      service.onUserCorrection();

      expect(service.pausedByUserCorrection, isTrue);
      expect(service.isPaused, isFalse);

      service.onUserInteractionEnd();

      expect(service.pausedByUserCorrection, isFalse);
    });

    test('toggle resumes from temporary user yield instead of pausing',
        () async {
      final controller = FractalController(ModuleRegistry());
      controller.resetView();
      controller.updateZoom(1.0);

      final service = AutoExploreService(
        controller: controller,
        config: const AutoExploreConfig(
          travelDuration: Duration(milliseconds: 1),
        ),
      );
      addTearDown(service.dispose);
      addTearDown(controller.dispose);

      service.start();
      await Future<void>.delayed(Duration.zero);
      service.onUserInteractionStart();

      expect(service.pausedByUserCorrection, isTrue);
      expect(service.isPaused, isFalse);

      service.toggle();

      expect(service.isExploring, isTrue);
      expect(service.isPaused, isFalse);
      expect(service.pausedByUserCorrection, isFalse);
    });

    test('resume replans from a zoom changed while paused', () async {
      final controller = FractalController(ModuleRegistry());
      controller.resetView();
      controller.updateZoom(1.0);

      final service = AutoExploreService(
        controller: controller,
        config: const AutoExploreConfig(
          travelDuration: Duration(milliseconds: 1),
        ),
      );
      addTearDown(service.dispose);
      addTearDown(controller.dispose);

      service.start();
      await Future<void>.delayed(Duration.zero);
      service.pause();

      controller.updateZoom(10.0);
      service.resume();

      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(controller.view.zoom, 1200.0);
    });

    test('module switch cancels an in-flight zoom-out and replans inward',
        () async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry);
      controller.selectModule(registry.byId('mandelbrot'),
          animate: false, resetView: true);
      controller.updateZoom(1.0);
      final service = AutoExploreService(
        controller: controller,
        config: const AutoExploreConfig(
          travelDuration: Duration(milliseconds: 1),
        ),
      );
      addTearDown(() {
        service.dispose();
        controller.dispose();
      });

      service.start();
      controller.updateZoom(0.5);
      service.onUserCorrection(); // Plan a zoom-out from the user's correction.
      // Drain the zero-delay scheduling timer, before its first animation frame.
      await Future<void>.delayed(Duration.zero);
      expect(service.debugHasPendingAnimation, isTrue);
      expect(controller.view.zoom, 0.5);

      controller.selectModule(registry.byId('burning_ship'),
          animate: false, resetView: true);
      final resetZoom = controller.view.zoom;
      expect(service.debugHasPendingAnimation, isFalse,
          reason: 'switching modules must resolve the cancelled animation');

      expect(await nextZoomChange(controller), greaterThan(resetZoom));
    });

    test('module switch between legs ignores the completed leg continuation',
        () async {
      final registry = ModuleRegistry();
      final controller = FractalController(registry);
      controller.selectModule(registry.byId('mandelbrot'),
          animate: false, resetView: true);
      controller.updateZoom(1.0);
      final service = AutoExploreService(
        controller: controller,
        config: const AutoExploreConfig(
          travelDuration: Duration(milliseconds: 1),
        ),
      );
      addTearDown(() {
        service.dispose();
        controller.dispose();
      });

      final firstZoomAfterSwitch = Completer<double>();
      late double peakZoom;
      late double resetZoom;
      late bool animationPendingAtSwitch;
      void switchAfterPeak() {
        if (controller.view.zoom == 1.0) return;
        peakZoom = controller.view.zoom;
        controller.removeListener(switchAfterPeak);
        // The frame finishes before this microtask, but its awaiting leg
        // continuation has not yet run. It must not flip the new direction.
        scheduleMicrotask(() {
          animationPendingAtSwitch = service.debugHasPendingAnimation;
          controller.selectModule(registry.byId('burning_ship'),
              animate: false, resetView: true);
          resetZoom = controller.view.zoom;
          firstZoomAfterSwitch.complete(nextZoomChange(controller));
        });
      }

      controller.addListener(switchAfterPeak);
      addTearDown(() => controller.removeListener(switchAfterPeak));
      service.start();
      final nextZoom =
          await firstZoomAfterSwitch.future.timeout(const Duration(seconds: 2));

      expect(peakZoom, 120.0);
      expect(animationPendingAtSwitch, isFalse);
      expect(nextZoom, greaterThan(resetZoom));
    });

    test('ignores unmatched continuous interaction end callbacks', () async {
      final controller = FractalController(ModuleRegistry());
      controller.resetView();
      controller.updateZoom(1.0);

      final service = AutoExploreService(
        controller: controller,
        config: const AutoExploreConfig(
          travelDuration: Duration(milliseconds: 1),
        ),
      );
      addTearDown(service.dispose);
      addTearDown(controller.dispose);

      final firstLeg = nextZoomChange(controller);
      service.start();
      expect(await firstLeg, 120.0);

      var notifications = 0;
      service.addListener(() => notifications++);
      final nextLeg = nextZoomChange(controller);
      service.onUserInteractionEnd();
      expect(notifications, 0,
          reason:
              'an unmatched end must not adopt or restart the current view');
      expect(controller.view.zoom, 120.0);
      // Observe the next changed zoom, not whichever leg a wall-clock sleep
      // happens to sample while the continuous animation is looping.
      expect(await nextLeg, AutoExploreConfig.defaultMinZoom);
    });
  });

  group('dive completion', () {
    const shortLegs =
        AutoExploreConfig(travelDuration: Duration(milliseconds: 1));

    Future<void> finishLeg(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 1)); // Start the leg.
      // Zoom legs use monotonic wall time; the fallback uses a fake timer.
      await tester.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 10),
          ));
      await tester.pump(const Duration(milliseconds: 16));
    }

    testWidgets('completes repeated legs without notifying when opted out',
        (tester) async {
      final controller = FractalController(ModuleRegistry())..updateZoom(1);
      final initialModule = controller.module;
      var completions = 0;
      final service = AutoExploreService(
        controller: controller,
        config: shortLegs,
        onDiveComplete: (_) => completions++,
      )..diveReportingEnabled = false;
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();

      for (var dive = 0; dive < 3; dive++) {
        await finishLeg(tester);
        expect(controller.view.zoom, 120);
        await finishLeg(tester);
        expect(controller.view.zoom, AutoExploreConfig.defaultMinZoom);
        expect(controller.module, same(initialModule));
        expect(completions, 0);
      }
      service.stop();
    });

    testWidgets('reports each in/out pair without selecting a module',
        (tester) async {
      final controller = FractalController(ModuleRegistry())..updateZoom(1);
      final initialModule = controller.module;
      final completions = <double>[];
      final service = AutoExploreService(
        controller: controller,
        config: shortLegs,
        onDiveComplete: (_) => completions.add(controller.view.zoom),
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();

      for (var dive = 0; dive < 3; dive++) {
        await finishLeg(tester);
        expect(completions, hasLength(dive));
        await finishLeg(tester);
        expect(completions, hasLength(dive + 1));
      }
      expect(completions, everyElement(AutoExploreConfig.defaultMinZoom));
      expect(controller.module, same(initialModule));
      service.stop();
    });

    for (final (name, interrupt)
        in <(String, void Function(AutoExploreService))>[
      ('pause', (service) => service.pause()),
      ('stop', (service) => service.stop()),
      ('gesture', (service) => service.onUserInteractionStart()),
    ]) {
      testWidgets('$name invalidates a partial dive and its fallback',
          (tester) async {
        final controller = FractalController(ModuleRegistry())..updateZoom(1);
        var completions = 0;
        final service = AutoExploreService(
          controller: controller,
          config: shortLegs,
          onDiveComplete: (_) => completions++,
        );
        addTearDown(controller.dispose);
        addTearDown(service.dispose);
        service.start();
        await finishLeg(tester); // Inward target reached; outward leg pending.
        expect(controller.view.zoom, 120);
        interrupt(service);
        await tester.pump(const Duration(minutes: 3));
        expect(completions, 0);

        // A remaining outward leg is not a full dive after an interruption.
        service.resume();
        await finishLeg(tester);
        expect(completions, 0);
        service.stop();
      });
    }

    testWidgets('reports one fallback at three minutes with no reached target',
        (tester) async {
      final controller = FractalController(ModuleRegistry())..updateZoom(0.1);
      var completions = 0;
      final service = AutoExploreService(
        controller: controller,
        frameSampler: () => uniform,
        onDiveComplete: (_) => completions++,
      );
      addTearDown(controller.dispose);
      addTearDown(service.dispose);
      service.start();
      await tester.pump(const Duration(minutes: 2, seconds: 59));
      expect(completions, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(completions, 1);
      await tester.pump(const Duration(minutes: 3));
      expect(completions, 1);
      service.stop();
    });
  });

  _registerAnimationLeakRegression();
}

void _registerAnimationLeakRegression() {
  group('AutoExploreService animation interruption', () {
    test('interrupting a zoom leg resolves the in-flight animation future',
        () async {
      final controller = FractalController(ModuleRegistry());
      controller.resetView();
      controller.updateZoom(1.0);

      final service = AutoExploreService(
        controller: controller,
        // Long enough that the leg is still animating when we interrupt it.
        config: const AutoExploreConfig(
          travelDuration: Duration(seconds: 2),
        ),
      );
      addTearDown(service.dispose);
      addTearDown(controller.dispose);

      service.start();
      // Let the scheduled leg start its periodic animation.
      await Future<void>.delayed(const Duration(milliseconds: 16));
      expect(service.debugHasPendingAnimation, isTrue,
          reason: 'a zoom-leg animation should be in flight after start');

      // Interrupting motion cancels the periodic timer. The in-flight future
      // must be resolved (not left hanging), so no suspended async frame leaks.
      service.onUserInteractionStart();
      expect(service.debugHasPendingAnimation, isFalse,
          reason: 'interruption must resolve the animation future');

      // Service stays usable: ending the gesture resumes auto-explore.
      service.onUserInteractionEnd();
      expect(service.isExploring, isTrue);
    });

    test('pausing mid-leg resolves the animation future', () async {
      final controller = FractalController(ModuleRegistry());
      controller.resetView();
      controller.updateZoom(1.0);

      final service = AutoExploreService(
        controller: controller,
        config: const AutoExploreConfig(travelDuration: Duration(seconds: 2)),
      );
      addTearDown(service.dispose);
      addTearDown(controller.dispose);

      service.start();
      await Future<void>.delayed(const Duration(milliseconds: 16));
      expect(service.debugHasPendingAnimation, isTrue);

      service.pause();
      expect(service.debugHasPendingAnimation, isFalse);
      expect(service.isPaused, isTrue);
    });
  });
}
