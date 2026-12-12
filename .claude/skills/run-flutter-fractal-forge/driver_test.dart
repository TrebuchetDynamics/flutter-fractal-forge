// Run-skill driver for Flutter Fractal Forge on Linux.
//
// run.sh copies this file to integration_test/zz_run_skill_driver_test.dart
// (so `flutter test -d linux` treats it as an integration test and the
// relative helper import resolves), runs it under Xvfb, then deletes the copy.
//
// It boots the real app, then executes STEPS (a `;`-separated list):
//   shot:<name>          screenshot the X screen to $CAPTURE_DIR/<name>.png
//   search:<query>       type into the catalog search field
//   open:<query>|<id>    search, then tap the card `catalogModuleCard_core.<id>`
//   set:<param>=<num>    FractalController.updateParam(param, num) in the viewer
//   snap:<name>          screenshot now, without the 4 s settle
//   watch:<s>|<t1>,<t2>  pump <s> seconds; screenshot when a text first
//                        appears, and once a minute
//   tap:<key>          tap the first widget with Key(<key>)
//   tapText:<text>       tap the first widget showing <text>
//   pref:<name>=<int>    renderer setting: continue=0|1, tour=N, reminder=0|1
//   wait:<seconds>       keep pumping frames
//   back                 pop the viewer route
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/storage/history_store.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/ui_test_helpers.dart';

const _out = String.fromEnvironment('CAPTURE_DIR');
const _steps = String.fromEnvironment('STEPS', defaultValue: 'shot:catalog');

// Xvfb renders in software (~2-3 fps), so pump real time instead of
// pumpAndSettle, which never settles on animated viewers.
Future<void> _wait(WidgetTester tester, num seconds) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

final _viewer = find.byKey(const Key('fractalViewerRoot'));

var _watchCount = 0;

Future<void> _capture(String name) async {
  final r = await Process.run('import', ['-window', 'root', '$_out/$name.png']);
  debugPrint('CAPTURE $name exit=${r.exitCode} ${r.stderr}');
  expect(r.exitCode, 0, reason: 'ImageMagick import failed for $name');
}

FractalController _controller(WidgetTester tester) =>
    Provider.of<FractalController>(tester.element(_viewer), listen: false);

Future<void> _step(WidgetTester tester, String step) async {
  final i = step.indexOf(':');
  final verb = i < 0 ? step : step.substring(0, i);
  final arg = i < 0 ? '' : step.substring(i + 1);
  debugPrint('STEP $step');
  switch (verb) {
    case 'shot':
      await _wait(tester, 4);
      final r = await Process.run('import', ['-window', 'root', '$_out/$arg.png']);
      debugPrint('CAPTURE $arg exit=${r.exitCode} ${r.stderr}');
      expect(r.exitCode, 0, reason: 'ImageMagick import failed for $arg');
    case 'search':
      await enterCatalogSearch(tester, arg);
      await _wait(tester, 2);
    case 'open':
      final [query, id] = arg.split('|');
      await enterCatalogSearch(tester, query);
      await _wait(tester, 2);
      final card = catalogModuleCard('core.$id');
      expect(card, findsWidgets, reason: 'no catalog card core.$id for "$query"');
      await tester.ensureVisible(card.first);
      await tester.pump();
      await tester.tap(card.first);
      await _wait(tester, 3);
      expect(_viewer, findsOneWidget, reason: 'viewer did not open for $id');
    case 'set':
      final [key, value] = arg.split('=');
      _controller(tester).updateParam(key, num.parse(value));
      await _wait(tester, 1);
    case 'snap':
      await tester.pump(const Duration(milliseconds: 250));
      await _capture(arg);
    case 'watch':
      // watch:<seconds>|<text>,<text>  pump; capture each text's first
      // appearance (watch<k>-<n>s-<text>.png) and one frame a minute
      // (watch<k>-<n>s.png); <k> numbers the watch steps of this run.
      final run = ++_watchCount;
      final [seconds, texts] = arg.split('|');
      final pending = texts.split(',').toSet();
      final total = int.parse(seconds) * 4;
      for (var tick = 0; tick < total; tick++) {
        await tester.pump(const Duration(milliseconds: 250));
        for (final text in pending.toList()) {
          if (find.textContaining(text).evaluate().isNotEmpty) {
            pending.remove(text);
            final slug = text.replaceAll(RegExp('[^A-Za-z]+'), '-');
            // Let a fade-in finish before the picture is taken.
            for (var i = 0; i < 6; i++) {
              await tester.pump(const Duration(milliseconds: 250));
            }
            await _capture('watch$run-${tick ~/ 4}s-$slug');
          }
        }
        if (tick > 0 && tick % 240 == 0) await _capture('watch$run-${tick ~/ 4}s');
      }
      debugPrint('WATCH not seen: ${pending.join(', ')}');
    case 'tap':
      final target = find.byKey(Key(arg));
      expect(target, findsWidgets, reason: 'no widget with key $arg');
      await tester.ensureVisible(target.first);
      await tester.pump();
      await tester.tap(target.first, warnIfMissed: false);
      await _wait(tester, 2);
    case 'tapText':
      final target = find.text(arg);
      expect(target, findsWidgets, reason: 'no widget with text "$arg"');
      await tester.ensureVisible(target.first);
      await tester.pump();
      await tester.tap(target.first, warnIfMissed: false);
      await _wait(tester, 2);
    case 'pref':
      final [key, value] = arg.split('=');
      final settings = Provider.of<RendererSettingsService>(
          tester.element(find.byType(Navigator).first),
          listen: false);
      final n = int.parse(value);
      switch (key) {
        case 'continue':
          await settings.setAutoExploreContinueToNext(n != 0);
        case 'tour':
          await settings.setAutoExploreTourLength(n);
        case 'reminder':
          await settings.setExplorationReminderEnabled(n != 0);
        default:
          fail('unknown pref "$key"');
      }
      await _wait(tester, 1);
    case 'wait':
      await _wait(tester, num.parse(arg));
    case 'back':
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _wait(tester, 2);
    default:
      fail('unknown step "$step"');
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('run-skill driver', (tester) async {
    expect(_out, isNotEmpty, reason: 'pass --dart-define=CAPTURE_DIR=...');
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(FlutterFractalsApp(
      presetStore: await PresetStore.create(),
      // Without a history store the app has no HistoryProvider and Undo
      // stays disabled. The store uses the mocked preferences set above.
      historyStore: await HistoryStore.create(),
      accessibilityService: await AccessibilityService.create(),
      rendererSettingsService: await RendererSettingsService.create(),
      locale: const Locale('en'),
    ));
    await pumpForAppBoot(tester);
    for (final step in _steps.split(';').where((s) => s.trim().isNotEmpty)) {
      await _step(tester, step.trim());
    }
  });
}
