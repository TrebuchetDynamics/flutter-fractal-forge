import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/renderer/cpu/cpu_fractal_renderer.dart';
import 'package:flutter_fractals/features/renderer/cpu/pipeline/cpu_render_isolate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  testWidgets('equal parameter snapshots keep the completed slow-mode image',
      (tester) async {
    final module = ModuleRegistry().byId('fibonacci_complex_julia');
    final params = Map<String, Object>.unmodifiable({
      ...module.defaultPreset.params,
      'iterations': 4,
      'juliaCReal': .1,
    });
    var partials = 0;
    final slowMode = <bool>[];

    // This module allows a small render at every quality level, with a real
    // tile isolate and image decoder. Keep their work and timers in real time.
    await tester.runAsync(() async {
      Future<void> pumpRenderer(Map<String, Object> params) =>
          tester.pumpWidget(MaterialApp(
            home: CpuFractalRenderer(
              module: module,
              state: FractalRenderState(
                params: params,
                view: module.defaultPreset.view,
                transparentBackground: false,
              ),
              width: 16,
              height: 12,
              onPartial: () => partials++,
              onSlowModeActiveChanged: slowMode.add,
            ),
          ));

      try {
        await pumpRenderer(params);
        await pumpUntil(
            tester, () => slowMode.contains(false), 'slow mode to finish');
        expect(slowMode, [true, false]);
        final imageFinder = find.byType(RawImage);
        final fullImage = tester.widget<RawImage>(imageFinder).image!;
        expect([fullImage.width, fullImage.height], [32, 24]);
        final completedPartials = partials;

        final equalParams = Map<String, Object>.unmodifiable(params);
        expect(equalParams, isNot(same(params)));
        await pumpRenderer(equalParams);
        // Observe beyond both the preview debounce and the refine delay.
        await Future<void>.delayed(const Duration(milliseconds: 350));
        await tester.pump();
        expect(partials, completedPartials,
            reason: 'equal params must not publish a new preview');
        expect(slowMode, [true, false]);
        final retainedImage = tester.widget<RawImage>(imageFinder).image!;
        expect(retainedImage, same(fullImage));
        expect([retainedImage.width, retainedImage.height], [32, 24]);

        await pumpRenderer(Map<String, Object>.unmodifiable({
          ...params,
          'juliaCReal': .6,
        }));
        await pumpUntil(tester, () => partials > completedPartials,
            'a preview for the edited parameter');
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });

  testWidgets('a change that leaves the preview equal still refines',
      (tester) async {
    final module = ModuleRegistry().byId('mandelbrot');
    final params = Map<String, Object>.unmodifiable(
        {...module.defaultPreset.params, 'iterations': 60});
    // Far outside the set every pixel escapes at once, so the preview does
    // not depend on the iteration limit: a stable region.
    final view = module.defaultPreset.view.copyWith(pan: Vector2(50, 50));
    // Above the 200 px interactive minimum, so the 0.8 preview scale gives a
    // smaller image (240 px wide) than the widget.
    final slowMode = <bool>[];

    await tester.runAsync(() async {
      Future<void> pumpRenderer(Map<String, Object> params) =>
          tester.pumpWidget(MaterialApp(
            home: CpuFractalRenderer(
              module: module,
              state: FractalRenderState(
                params: params,
                view: view,
                transparentBackground: false,
              ),
              width: 300,
              height: 260,
              onSlowModeActiveChanged: slowMode.add,
            ),
          ));

      try {
        await pumpRenderer(params);
        await pumpUntil(
            tester, () => slowMode.contains(false), 'slow mode to finish');
        final imageFinder = find.byType(RawImage);
        expect(tester.widget<RawImage>(imageFinder).image!.width,
            greaterThanOrEqualTo(300));

        await pumpRenderer(
            Map<String, Object>.unmodifiable({...params, 'iterations': 61}));
        // Longer than the preview debounce, the refine delay and both passes.
        await Future<void>.delayed(const Duration(seconds: 2));
        await tester.pump();
        expect(tester.widget<RawImage>(imageFinder).image!.width,
            greaterThanOrEqualTo(300),
            reason: 'the 0.8-scale preview must not be the final image');
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });
  testWidgets('slow mode publishes on a throttle and ends on the full image',
      (tester) async {
    final module = ModuleRegistry().byId('fibonacci_complex_julia');
    final params = Map<String, Object>.unmodifiable({
      ...module.defaultPreset.params,
      'iterations': 4,
      'juliaCReal': .1,
    });
    var partials = 0;
    int? partialsAtStart;
    int? partialsAtEnd;

    await tester.runAsync(() async {
      // This module renders slow mode at exactly 2x: 8x1800 here.
      await tester.pumpWidget(MaterialApp(
        home: CpuFractalRenderer(
          module: module,
          state: FractalRenderState(
            params: params,
            view: module.defaultPreset.view,
            transparentBackground: false,
          ),
          width: 4,
          height: 900,
          onPartial: () => partials++,
          onSlowModeActiveChanged: (active) {
            if (active) {
              partialsAtStart ??= partials;
            } else {
              partialsAtEnd ??= partials;
            }
          },
        ),
      ));
      try {
        final deadline = Stopwatch()..start();
        while (partialsAtEnd == null &&
            deadline.elapsed < const Duration(seconds: 60)) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
        expect(partialsAtEnd, isNotNull, reason: 'slow mode finished');
        expect(partialsAtEnd! - partialsAtStart!, lessThanOrEqualTo(30),
            reason: 'one decode and upload for each throttle window, '
                'not one for each batch of 8 rows');

        final image = tester.widget<RawImage>(find.byType(RawImage)).image!;
        expect([image.width, image.height], [8, 1800]);
        final bytes = (await image.toByteData())!;
        for (var row = 1792; row < 1800; row++) {
          for (var x = 0; x < 8; x++) {
            final i = (row * 8 + x) * 4;
            expect(
                bytes.getUint8(i) +
                    bytes.getUint8(i + 1) +
                    bytes.getUint8(i + 2),
                greaterThan(0),
                reason: 'row $row, x $x holds a rendered pixel');
          }
        }
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });
  group('multibrot10 with an all-black user view', () {
    // At pan (0, 0), zoom 20 the whole frame is inside the set, and this
    // formula returns pure black there.
    bool fullFrame(CpuTileRenderRequest r) =>
        r.x0 == 0 && r.y0 == 0 && r.w == r.fullWidth && r.h == r.fullHeight;

    Future<List<CpuTileRenderRequest>> run(
        WidgetTester tester, List<double> zooms) async {
      final module = ModuleRegistry().byId('multibrot10');
      final requests = <CpuTileRenderRequest>[];
      CpuFractalRenderer.debugOnTileRequest = requests.add;
      addTearDown(() => CpuFractalRenderer.debugOnTileRequest = null);
      final slowMode = <bool>[];

      await tester.runAsync(() async {
        Future<void> pumpRenderer(double zoom) => tester.pumpWidget(MaterialApp(
              home: CpuFractalRenderer(
                module: module,
                state: FractalRenderState(
                  params: module.defaultPreset.params,
                  view: module.defaultPreset.view
                      .copyWith(pan: Vector2.zero(), zoom: zoom),
                  transparentBackground: false,
                ),
                width: 240,
                height: 240,
                onSlowModeActiveChanged: slowMode.add,
              ),
            ));
        try {
          await pumpRenderer(zooms.first);
          for (final zoom in zooms.skip(1)) {
            await pumpUntil(
                tester, () => requests.isNotEmpty, 'the first tile request');
            await pumpRenderer(zoom);
          }
          final deadline = Stopwatch()..start();
          while (!slowMode.contains(false) &&
              deadline.elapsed < const Duration(seconds: 60)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
          expect(slowMode, contains(false), reason: 'slow mode finished');
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
      return requests;
    }

    testWidgets('every request uses the user view', (tester) async {
      final requests = await run(tester, [20]);
      expect(requests, isNotEmpty);
      expect(requests.where(fullFrame), isEmpty,
          reason: 'no full-frame fallback render');
      for (final r in requests) {
        expect([r.panX, r.panY, r.zoom], [0, 0, 20]);
      }
    });

    testWidgets('a cancelled pass starts no fallback render', (tester) async {
      final requests = await run(tester, [20, 21]);
      expect(requests.where(fullFrame), isEmpty,
          reason: 'no full-frame fallback render');
      for (final r in requests) {
        expect([r.panX, r.panY], [0, 0]);
        expect([20, 21], contains(r.zoom));
      }
    });
  });
}

Future<void> pumpUntil(
    WidgetTester tester, bool Function() ready, String outcome) async {
  final deadline = Stopwatch()..start();
  while (!ready() && deadline.elapsed < const Duration(seconds: 5)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await tester.pump();
    expect(find.textContaining('CPU render failed:'), findsNothing);
  }
  expect(ready(), isTrue, reason: 'Timed out waiting for $outcome');
}
