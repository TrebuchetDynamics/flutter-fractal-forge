import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/platform/ambient_sound_service.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/export/export_options_sheet.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_fractals/features/viewer/gaussian_moat_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

final _tools = find.byKey(const Key('viewerToolsButton'));
final _toggle = find.byKey(const Key('viewerAmbientSoundButton'));

class _FakeEngine implements AmbientSoundEngine {
  int opens = 0;
  int releases = 0;
  final volumes = <(double, Duration)>[];
  final tones = <(AmbientTone, Duration)>[];
  Future<void>? opening;

  @override
  Future<void> initialize() async {
    opens++;
    await opening;
  }

  @override
  Future<void> release() async => releases++;

  @override
  void setTone(AmbientTone tone, Duration glide) => tones.add((tone, glide));

  @override
  void setVolume(double volume, Duration fade) => volumes.add((volume, fade));
}

Future<(RendererSettingsService, FractalController)> _openViewer(
  WidgetTester tester,
  _FakeEngine engine, {
  Locale locale = const Locale('en'),
}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  SharedPreferences.setMockInitialValues({
    'accessibility_reduced_motion': true,
  });
  final settings = await RendererSettingsService.create();
  final controller = FractalController(ModuleRegistry());
  final sound = AmbientSoundService(engine: engine);
  addTearDown(settings.dispose);
  addTearDown(controller.dispose);
  addTearDown(sound.dispose);
  await tester.pumpWidget(
    await viewerTestApp(
      locale: locale,
      controller: controller,
      rendererSettings: settings,
      extraProviders: [Provider<AmbientSoundService>.value(value: sound)],
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const FractalViewerScreen(restoreViewerSession: false),
              ),
            ),
            child: const Text('Open viewer'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open viewer'));
  await tester.pumpAndSettle();
  return (settings, controller);
}

Future<void> _openTools(WidgetTester tester) async {
  await tester.ensureVisible(_tools);
  await tester.tap(_tools);
  await tester.pumpAndSettle();
  await tester.ensureVisible(_toggle);
  await tester.pumpAndSettle();
}

void main() {
  const oneSecond = Duration(seconds: 1);
  const twoSeconds = Duration(seconds: 2);

  testWidgets('an unopened opt-in never initializes audio on viewer entry', (
    tester,
  ) async {
    final engine = _FakeEngine();
    final (settings, _) = await _openViewer(tester, engine);
    await _openTools(tester);
    expect(settings.ambientSoundEnabled, isFalse);
    expect(engine.opens, 0);
    expect(engine.volumes, isEmpty);
  });

  testWidgets(
    'Tools fades in; depth glides; export and lifecycle mute the drone',
    (tester) async {
      final engine = _FakeEngine();
      final (settings, controller) = await _openViewer(tester, engine);
      final viewerSize = MediaQuery.sizeOf(
        tester.element(find.byType(FractalViewerScreen)),
      );
      final bounds = FractalController.wholeShapeBoundsFor('mandelbrot')!;
      controller.updateView(fitPlaneBounds(bounds, viewerSize));
      await tester.pumpAndSettle();
      await _openTools(tester);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(settings.ambientSoundEnabled, isTrue);
      expect(engine.opens, 1);
      expect(engine.volumes.single, (settings.ambientSoundVolume, twoSeconds));
      final openingPitch = engine.tones.single.$1.rootHz;

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop(); // Tools stays open when toggling.
      await tester.pumpAndSettle();
      controller.updateZoom(controller.view.zoom * 1.2);
      await tester.pumpAndSettle();
      expect(engine.tones.last.$1.rootHz, lessThan(openingPitch));
      expect(engine.tones.last.$2, oneSecond);
      expect(
        engine.volumes,
        hasLength(1),
      ); // Zoom doesn't restart the gain fade.
      controller.selectModule(
        controller.registry.byId('mandelbulb'),
        animate: false,
      );
      await tester.pumpAndSettle();
      final fixedTone = engine.tones.last.$1;
      final count = engine.tones.length;
      controller.updateZoom(100);
      await tester.pumpAndSettle();
      expect(engine.tones.last.$1, fixedTone);
      expect(engine.tones, hasLength(count));

      await tester.longPress(find.byKey(const Key('viewerExportButton')));
      await tester.pumpAndSettle();
      final exportAction = find.byKey(const Key('viewerOpenExportAction'));
      await tester.ensureVisible(exportAction);
      await tester.tap(exportAction);
      await tester.pumpAndSettle();
      expect(find.byType(ExportOptionsSheet), findsOneWidget);
      expect(engine.volumes.last, (0.0, Duration.zero));
      expect(engine.releases, 1);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(engine.opens, 2);
      expect(engine.volumes.last, (settings.ambientSoundVolume, twoSeconds));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(engine.volumes.last, (0.0, Duration.zero));
      expect(engine.releases, 2);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(engine.opens, 3);

      await _openTools(tester);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(settings.ambientSoundEnabled, isFalse);
      expect(engine.volumes.last, (0.0, oneSecond));
      await tester.pump(oneSecond);
      expect(engine.releases, 3);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(engine.opens, 4);
      navigator.pop();
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('Open viewer'), findsOneWidget);
      expect(engine.volumes.last, (0.0, oneSecond));
      await tester.pump(oneSecond);
      expect(engine.releases, 4);
      expect(settings.ambientSoundEnabled, isTrue);
    },
  );

  testWidgets('covering the viewer with a page stops audio, not Tools', (
    tester,
  ) async {
    final engine = _FakeEngine();
    final (settings, _) = await _openViewer(tester, engine);
    await _openTools(tester);
    await tester.tap(_toggle);
    await tester.pumpAndSettle();
    expect(engine.volumes.single, (settings.ambientSoundVolume, twoSeconds));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop(); // Tools
    await tester.pumpAndSettle();
    unawaited(
      navigator.push<void>(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('Another page')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Another page'), findsOneWidget);
    expect(engine.volumes.last, (0.0, oneSecond));
    await tester.pump(oneSecond);
    expect(engine.releases, 1);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(engine.opens, 2);
    expect(engine.volumes.last, (settings.ambientSoundVolume, twoSeconds));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(oneSecond);
  });

  testWidgets('quaternion export mutes before PNG capture and resumes', (
    tester,
  ) async {
    final engine = _FakeEngine();
    final (settings, controller) = await _openViewer(tester, engine);
    await settings.setAmbientSoundEnabled(true);
    controller.selectModule(
      controller.registry.byId('gaussian_prime_lattice'),
      animate: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Walk'));
    await tester.pumpAndSettle();
    expect(engine.volumes.single, (settings.ambientSoundVolume, twoSeconds));

    final capture = Completer<Uint8List?>();
    final walk = tester.widget<GaussianMoatMap>(find.byType(GaussianMoatMap));
    final export = walk.onQuaternionExport!(() {
      expect(engine.volumes.last, (0.0, Duration.zero));
      return capture.future;
    });
    await tester.pump();
    expect(engine.releases, 1);
    expect(engine.opens, 1);

    capture.complete(null); // A missing frame must also restore playback.
    expect(await export, isNull);
    await tester.pumpAndSettle();
    expect(engine.opens, 2);
    expect(engine.volumes.last, (settings.ambientSoundVolume, twoSeconds));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(oneSecond);
  });

  testWidgets(
    'pending initialization cannot start playing after backgrounding',
    (tester) async {
      final pending = Completer<void>();
      final engine = _FakeEngine()..opening = pending.future;
      await _openViewer(tester, engine);
      await _openTools(tester);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(engine.opens, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      pending.complete();
      await tester.pump();
      expect(engine.volumes, isEmpty);
      expect(engine.releases, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(engine.volumes.single.$2, twoSeconds);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(oneSecond);
    },
  );

  testWidgets('a failed device start rolls back the switch and permits retry', (
    tester,
  ) async {
    final pending = Completer<void>();
    final engine = _FakeEngine()..opening = pending.future;
    final (settings, _) = await _openViewer(tester, engine);
    await _openTools(tester);
    await tester.tap(_toggle);
    await tester.pumpAndSettle();
    pending.completeError(StateError('No output device'));
    await tester.pumpAndSettle();
    expect(settings.ambientSoundEnabled, isFalse);
    expect(
      find.text('Ambient sound unavailable. Turn it on again to retry.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Close'));
    await tester.pumpAndSettle();
    expect(engine.releases, 1);
    engine.opening = null;
    await tester.tap(_toggle);
    await tester.pumpAndSettle();
    expect(settings.ambientSoundEnabled, isTrue);
    expect(engine.volumes.single.$2, twoSeconds);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(oneSecond);
  });

  for (final (language, label) in [
    ('en', 'Ambient sound'),
    ('es', 'Sonido ambiental'),
  ]) {
    testWidgets('Tools switch is named and reachable in $language', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final engine = _FakeEngine();
      final (settings, _) = await _openViewer(
        tester,
        engine,
        locale: Locale(language),
      );
      await _openTools(tester);
      final size = tester.getSize(_toggle);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      final semantics = find.bySemanticsLabel(label);
      expect(
        tester
            .getSemantics(semantics)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue,
      );
      expect(
        tester
            .getSemantics(semantics)
            .getSemanticsData()
            .flagsCollection
            .isToggled,
        Tristate.isFalse,
      );
      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(semantics)
            .getSemanticsData()
            .flagsCollection
            .isToggled,
        Tristate.isTrue,
      );
      expect(engine.volumes.single, (
        settings.ambientSoundVolume / 2,
        twoSeconds,
      ));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(oneSecond);
    });
  }
}
