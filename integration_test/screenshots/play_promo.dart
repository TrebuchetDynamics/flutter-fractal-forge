// Headless Linux capture target for scripts/capture-play-promo.sh.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/export/export_service.dart';
import 'package:flutter_fractals/core/services/rendering/palette/palette_service.dart';
import 'package:flutter_fractals/features/renderer/models/fractal_render_snapshot.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _size = Size(1920, 1080);
const _frames = 720;
const _startZoom = 0.44;
const _endZoom = 2500.0;

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln('Run scripts/capture-play-promo.sh NEW_OUTPUT_DIRECTORY.');
    exit(2);
  }
  try {
    await _capture(Directory(args.single));
    exit(0);
  } catch (error, stack) {
    stderr.writeln('Promo capture failed: $error\n$stack');
    exit(1);
  }
}

Future<void> _capture(Directory output) async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Don't use workstation preferences or custom palettes.
  SharedPreferences.setMockInitialValues({});
  await PaletteService.create();
  final registry = ModuleRegistry();
  final module = registry.byId('mandelbrot');
  final preset = module.builtInPresets.singleWhere(
    (preset) => preset.id == 'mandelbrot-spiral',
  );
  final controller = FractalController(registry)
    ..selectModule(module, animate: false)
    ..applyPreset(preset)
    ..updateParam('iterations', 500);
  final boundary = GlobalKey();
  final sink = FractalRenderSnapshotSink();
  final view = controller.view;
  controller.updateView(view.copyWith(zoom: _startZoom));

  runApp(MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Center(
      child: SizedBox.fromSize(
        size: _size,
        child: ChangeNotifierProvider.value(
          value: controller,
          child: FractalRenderer(
            boundaryKey: boundary,
            gesturesEnabled: false,
            animationEnabled: false,
            showRendererIndicator: false,
            renderSnapshotSink: sink,
          ),
        ),
      ),
    ),
  ));

  await binding.endOfFrame;
  if (boundary.currentContext?.size != _size) {
    throw StateError('Wrong viewport: ${boundary.currentContext?.size}; '
        'launch with a 1920x1080 logical window at scale 1.');
  }
  final warmup = Stopwatch()..start();
  while (sink.snapshot?.module.id != module.id) {
    if (warmup.elapsed > const Duration(seconds: 30)) {
      throw StateError('No Mandelbrot shader frame within 30 seconds.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 16));
    await binding.endOfFrame;
  }

  const export = ExportService();
  final endpoints = <int, Object>{};
  for (var frame = 0; frame < _frames; frame++) {
    final zoom =
        _startZoom * math.pow(_endZoom / _startZoom, frame / (_frames - 1));
    controller.updateView(view.copyWith(zoom: zoom));
    await binding.endOfFrame;
    final snapshot = sink.snapshot;
    if (snapshot == null ||
        snapshot.module.id != module.id ||
        snapshot.state.view.zoom != zoom) {
      throw StateError('No Mandelbrot frame for camera step $frame at $zoom.');
    }
    final png = await export.capturePng(boundary, pixelRatio: 1);
    final index = frame.toString().padLeft(4, '0');
    await File('${output.path}/$index.png').writeAsBytes(png);
    if (frame == 0 || frame == _frames - 1) {
      final state = snapshot.state;
      endpoints[frame] = {
        'zoom': state.view.zoom,
        'pan': [state.view.pan.x, state.view.pan.y],
        'rotation': [
          state.view.rotation.x,
          state.view.rotation.y,
          state.view.rotation.z
        ],
        'params': state.params,
        'shaderTime': snapshot.time,
        'transparentBackground': state.transparentBackground,
      };
    }
    if (frame % 90 == 0 || frame == _frames - 1) {
      stdout.writeln('Captured ${frame + 1}/$_frames ($zoom×)');
    }
  }
  await File('${output.path}/scene.json').writeAsString(
    const JsonEncoder.withIndent('  ').convert({
      'module': module.id,
      'shader': module.shaderAsset,
      'preset': preset.id,
      'endpoints': endpoints.map((frame, state) => MapEntry('$frame', state)),
    }),
  );
}
