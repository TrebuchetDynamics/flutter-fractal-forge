import 'package:flutter_fractals/features/viewer/chrome/viewer_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';

void main() {
  group('RendererSettingsService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    void expectControlDefaults(RendererSettingsService service) {
      expect(service.dragSensitivity, 1.0);
      expect(service.doubleTapZoomEnabled, isTrue);
      expect(service.viewerToolOrder, ViewerToolLayout.rail);
      expect(service.hiddenViewerTools, isEmpty);
    }

    test('fresh controls keep default gestures and rail', () async {
      final service = await RendererSettingsService.create();
      addTearDown(service.dispose);
      expectControlDefaults(service);
    });

    test('every controls change persists and notifies', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = RendererSettingsService(prefs);
      addTearDown(service.dispose);
      RendererSettingsService restored() {
        final instance = RendererSettingsService(prefs);
        addTearDown(instance.dispose);
        return instance;
      }

      var changes = 0;
      service.addListener(() => changes++);
      await service.setDragSensitivity(2.0);
      expect(restored().dragSensitivity, 2.0);
      await service.setDoubleTapZoomEnabled(false);
      expect(restored().doubleTapZoomEnabled, isFalse);
      final order = ViewerToolLayout.rail.reversed.toList();
      await service.setViewerToolOrder(order);
      expect(restored().viewerToolOrder, order);
      await service.setViewerToolVisible(ViewerTool.palette, false);
      expect(restored().hiddenViewerTools, {ViewerTool.palette});
      await service.setViewerToolVisible(ViewerTool.palette, true);
      expect(restored().hiddenViewerTools, isEmpty);
      expect(changes, 5);
    });

    for (final (scenario, drag, order, hidden)
        in <(String, Object, Object, Object)>[
      ('wrong types', '2.0', false, 'palette'),
      ('out of range, missing and unknown tools', 3.0, ['play'], ['wallpaper']),
      (
        'non-finite and duplicate tools',
        double.nan,
        ['previous', 'play', 'play', 'palette', 'randomFractal', 'saveShare'],
        ['palette', 'palette']
      ),
    ]) {
      test('invalid controls ($scenario) use defaults', () async {
        SharedPreferences.setMockInitialValues({
          'drag_sensitivity': drag,
          'double_tap_zoom_enabled': 'false',
          'viewer_tool_order': order,
          'viewer_hidden_tools': hidden,
        });
        final service = await RendererSettingsService.create();
        addTearDown(service.dispose);
        expectControlDefaults(service);
      });
    }

    test('defaults to auto backend mode when no value stored', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = RendererSettingsService(prefs);
      expect(service.backendMode, equals(RendererBackendMode.auto));
    });

    for (final entry in <String, Object>{
      'int': 42,
      'bool': true,
      'string-list': <String>['cpuOnly'],
    }.entries) {
      test('constructor defaults to auto and preserves stored ${entry.key}',
          () async {
        SharedPreferences.setMockInitialValues({
          'renderer_backend_mode': entry.value,
        });
        final prefs = await SharedPreferences.getInstance();

        final service = RendererSettingsService(prefs);
        addTearDown(service.dispose);

        expect(service.backendMode, equals(RendererBackendMode.auto));
        expect(prefs.get('renderer_backend_mode'), equals(entry.value));
      });

      test('create defaults to auto and preserves stored ${entry.key}',
          () async {
        SharedPreferences.setMockInitialValues({
          'renderer_backend_mode': entry.value,
        });

        final service = await RendererSettingsService.create();
        addTearDown(service.dispose);
        final prefs = await SharedPreferences.getInstance();

        expect(service.backendMode, equals(RendererBackendMode.auto));
        expect(prefs.get('renderer_backend_mode'), equals(entry.value));
      });
    }

    test('setBackendMode persists to SharedPreferences', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = RendererSettingsService(prefs);

      await service.setBackendMode(RendererBackendMode.cpuOnly);

      // Re-create service from same prefs to verify persistence.
      final service2 = RendererSettingsService(prefs);
      expect(service2.backendMode, equals(RendererBackendMode.cpuOnly));
    });

    test('setBackendMode notifies listeners', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = RendererSettingsService(prefs);

      var notified = false;
      service.addListener(() => notified = true);

      await service.setBackendMode(RendererBackendMode.gpuOnly);

      expect(notified, isTrue);
    });

    test('setBackendMode does not notify if mode is unchanged', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = RendererSettingsService(prefs);

      var callCount = 0;
      service.addListener(() => callCount++);

      await service.setBackendMode(RendererBackendMode.auto);

      expect(callCount, equals(0));
    });

    test('decodes cpuOnly from stored string', () async {
      SharedPreferences.setMockInitialValues({
        'renderer_backend_mode': 'cpuOnly',
      });
      final prefs = await SharedPreferences.getInstance();
      final service = RendererSettingsService(prefs);
      expect(service.backendMode, equals(RendererBackendMode.cpuOnly));
    });

    test('decodes gpuOnly from stored string', () async {
      SharedPreferences.setMockInitialValues({
        'renderer_backend_mode': 'gpuOnly',
      });
      final prefs = await SharedPreferences.getInstance();
      final service = RendererSettingsService(prefs);
      expect(service.backendMode, equals(RendererBackendMode.gpuOnly));
    });

    test('decodes unknown string as auto', () async {
      SharedPreferences.setMockInitialValues({
        'renderer_backend_mode': 'notAValidMode',
      });
      final prefs = await SharedPreferences.getInstance();
      final service = RendererSettingsService(prefs);
      expect(service.backendMode, equals(RendererBackendMode.auto));
    });
  });
}
