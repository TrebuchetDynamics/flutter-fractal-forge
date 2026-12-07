import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/renderer/diagnostics/render_audit_metrics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const side = 128;
  final size = ui.Size.square(side.toDouble());
  const timeSamples = [0.0, 1.3];
  final module = ModuleRegistry().byId('kaleidoscope_geometric');
  final preset = module.defaultPreset;
  late ui.FragmentProgram program;

  setUpAll(() async {
    program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
  });

  Future<img.Image> render(double time,
      {required bool transparentBackground}) async {
    final shader = program.fragmentShader();
    ui.Picture? picture;
    ui.Image? frame;
    try {
      module.setUniforms(
        shader,
        FractalRenderState(
          transparentBackground: transparentBackground,
          params: preset.params,
          view: preset.view,
        ),
        size,
        time,
      );
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        ui.Offset.zero & size,
        ui.Paint()..shader = shader,
      );
      picture = recorder.endRecording();
      frame = await picture.toImage(side, side);
      final bytes =
          (await frame.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      return img.Image.fromBytes(
        width: side,
        height: side,
        bytes: bytes.buffer,
        numChannels: 4,
      );
    } finally {
      frame?.dispose();
      picture?.dispose();
      shader.dispose();
    }
  }

  group('opaque default preset', () {
    late Map<double, img.Image> frames;
    setUpAll(() async {
      frames = {
        for (final time in timeSamples)
          time: await render(time, transparentBackground: false),
      };
    });

    for (final time in timeSamples) {
      test('shows structure across the frame at time $time', () {
        final metrics = RenderAuditMetrics.fromImage(frames[time]!);
        debugPrint(
            'time $time dominantColorRatio: ${metrics.dominantColorRatio}');
        expect(metrics.verdict, 'pass');
        expect(metrics.dominantColorRatio, lessThanOrEqualTo(0.50));
      });
    }

    test('changes between time samples', () {
      expect(
        listEquals(frames[timeSamples.first]!.getBytes(),
            frames[timeSamples.last]!.getBytes()),
        isFalse,
      );
    });
  });

  test('transparent default preset has visible coverage', () async {
    final image = await render(0, transparentBackground: true);
    final visible = image.where((pixel) => pixel.a > 0).length;
    final coverage = visible / (image.width * image.height);
    debugPrint('time 0 nonzero alpha coverage: $coverage');
    expect(coverage, greaterThanOrEqualTo(0.25));
  });
}
