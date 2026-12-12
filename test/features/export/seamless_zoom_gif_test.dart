import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/export/video_export_service.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

img.Image stripes(int x) {
  final image = img.Image(width: 64, height: 64)
    ..clear(img.ColorRgb8(16, 16, 16));
  return img.fillRect(
    image,
    x1: x,
    y1: 0,
    x2: x + 7,
    y2: 63,
    color: img.ColorRgb8(240, 240, 240),
  );
}

void main() {
  test('similarity is 64×64 greyscale MAD on the 0–255 scale', () {
    final start = stripes(0);
    expect(VideoExportService.loopFrameDifference(start, start.clone()), 0);
    expect(VideoExportService.loopFrameDifference(start, stripes(8)), 56);
  });

  test(
    'the seam compositor returns the exact start pixels at full opacity',
    () {
      final start = stripes(0);
      final deep = stripes(8);
      expect(VideoExportService.blendLoopFrame(deep, start, 0), same(deep));
      final middle = VideoExportService.blendLoopFrame(deep, start, 0.5);
      expect(middle.getPixel(0, 0).r, 128);
      expect(middle.getPixel(8, 0).r, 128);
      expect(
        VideoExportService.blendLoopFrame(deep, start, 1).toUint8List(),
        orderedEquals(start.toUint8List()),
      );
    },
  );

  test('a one-second GIF samples the default fade before wrapping', () {
    final a = FractalViewState.initial();
    final plan = LooperPlan(
      module: ModuleRegistry().byId('mandelbrot'),
      points: [
        LooperPoint(view: a, params: {}),
        LooperPoint(view: a.copyWith(zoom: 8), params: {}),
      ],
      duration: const Duration(seconds: 1),
      kind: LooperKind.seamlessZoom,
    );
    Uint8List solid(int level) => img.encodePng(
      img.Image(width: 64, height: 64)
        ..clear(img.ColorRgb8(level, level, level)),
    );
    final start = solid(0);
    final deep = solid(255);
    final bytes = VideoExportService.encodeLoopGif((
      frames: [
        for (var i = 0; i < plan.frameCount; i++)
          (
            i == 0 ? start : deep,
            plan.startOpacityAtPhase(plan.phaseAtFrame(i)),
            plan.phaseAtFrame(i),
            start,
          ),
      ],
      fps: LooperPlan.exportFps,
      seamlessDuration: plan.duration,
    ));
    final gif = img.decodeGif(bytes)!;
    expect(gif.frames.fold(0, (sum, frame) => sum + frame.frameDuration), 1000);
    expect(gif.frames.every((frame) => frame.frameDuration >= 20), isTrue);
    for (var i = 2; i < gif.numFrames; i++) {
      expect(
        VideoExportService.loopFrameDifference(
          gif.frames[i - 1],
          gif.frames[i],
        ),
        lessThan(135),
        reason: 'the fade must not jump to A at the final sample',
      );
    }
  });

  test('the encoded fade uses the aligned start raster, not frame zero', () {
    Uint8List solid(int level) => img.encodePng(
      img.Image(width: 2, height: 2)..clear(img.ColorRgb8(level, level, level)),
    );
    final start = solid(0);
    final deep = solid(200);
    final gif = img.decodeGif(
      VideoExportService.encodeLoopGif((
        frames: [
          (start, 0.0, 0.0, null),
          (deep, 0.5, 0.9, solid(100)),
          (deep, 1.0, 1.0, null),
        ],
        fps: LooperPlan.exportFps,
        seamlessDuration: const Duration(seconds: 1),
      )),
    )!;
    expect(gif.frames[1].getPixel(0, 0).r, closeTo(150, 2));
    expect(gif.frames.last.getPixel(0, 0).r, gif.frames.first.getPixel(0, 0).r);
  });

  test('exported GIF plays forever and closes with no pixel jump', () {
    final plan = LooperPlan(
      module: ModuleRegistry().byId('mandelbrot'),
      points: [
        LooperPoint(view: FractalViewState.initial(), params: {}),
        LooperPoint(
          view: FractalViewState.initial().copyWith(zoom: 8),
          params: {},
        ),
      ],
      duration: const Duration(milliseconds: 2030),
      kind: LooperKind.seamlessZoom,
    );
    final frames = <(Uint8List, double, double, Uint8List?)>[
      for (var i = 0; i < plan.frameCount; i++)
        (
          img.encodePng(stripes(i * 3)),
          plan.startOpacityAtPhase(plan.phaseAtFrame(i)),
          plan.phaseAtFrame(i),
          img.encodePng(stripes(2)),
        ),
    ];
    final bytes = VideoExportService.encodeLoopGif((
      frames: frames,
      fps: LooperPlan.exportFps,
      seamlessDuration: plan.duration,
    ));
    // The NETSCAPE2.0 extension is present and explicitly specifies infinite
    // looping, not merely a decoder default for an absent extension.
    final app = latin1.decode(bytes).indexOf('NETSCAPE2.0');
    expect(app, greaterThan(0));
    expect(bytes.sublist(app + 11, app + 16), [3, 1, 0, 0, 0]);
    final gif = img.decodeGif(bytes)!;
    expect(gif.numFrames, plan.frameCount);
    expect(
      gif.frames.fold(0, (sum, frame) => sum + frame.frameDuration),
      plan.duration.inMilliseconds,
    );
    final halfPeriodMs = plan.duration.inMilliseconds / 2;
    expect(
      gif.frames.first.frameDuration,
      closeTo(halfPeriodMs * plan.phaseAtFrame(1), 10),
      reason: 'A is held for only half its neighboring interval',
    );
    final phaseBeforeEnd = plan.phaseAtFrame(gif.numFrames - 2);
    expect(
      gif.frames.last.frameDuration,
      closeTo(halfPeriodMs * (1 - phaseBeforeEnd), 10),
      reason: 'the seam is held for only half its neighboring interval',
    );
    final seam = VideoExportService.loopFrameDifference(
      gif.frames.first,
      gif.frames.last,
    );
    expect(seam, 0);
    for (var i = 1; i < gif.numFrames * 0.85; i++) {
      final step = VideoExportService.loopFrameDifference(
        gif.frames[i - 1],
        gif.frames[i],
      );
      expect(step, greaterThan(seam));
    }
    final lateBlend = VideoExportService.loopFrameDifference(
      gif.frames[gif.numFrames - 2],
      gif.frames.first,
    );
    expect(lateBlend, greaterThan(0));
  });
}
