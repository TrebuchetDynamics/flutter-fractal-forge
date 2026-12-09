import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/models/attractor_trajectory_settings.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/services/platform/deep_link_service.dart';
import 'package:flutter_fractals/core/services/storage/viewer_session_store.dart';
import 'package:flutter_fractals/core/services/export/export_coordinator.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_family.dart';
import 'package:flutter_fractals/features/export/export_options_sheet.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_fractals/features/looper/looper_sheet.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_fractals/main.dart';
import 'package:provider/provider.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import '../a11y/shared/main_app_a11y_harness.dart';

TestDefaultBinaryMessenger get testerMessenger =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

class _RejectFirstFavoriteWrite extends InMemorySharedPreferencesStore {
  _RejectFirstFavoriteWrite() : super.empty();

  bool _reject = true;
  Completer<void>? pendingRecentWrite;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (key == 'flutter.catalog_favorite_ids' && _reject) {
      _reject = false;
      return false;
    }
    final pending = pendingRecentWrite;
    if (key == 'flutter.catalog_recent_ids' && pending != null) {
      await pending.future;
    }
    return super.setValue(valueType, key, value);
  }
}

class _DocumentsPathProvider extends PathProviderPlatform {
  _DocumentsPathProvider(this.path);
  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// A stored viewer session whose restore fails when [_FailingSnapshot.fail]
/// completes.
class _FailingRestoreStore extends ViewerSessionStore {
  _FailingRestoreStore(super.preferences);

  final snapshot = _FailingSnapshot();
  int markedInactive = 0;

  @override
  ViewerSessionSnapshot? load() => snapshot;

  @override
  Future<void> markViewerInactive() async => markedInactive++;
}

class _FailingSnapshot implements ViewerSessionSnapshot {
  final fail = Completer<void>();
  bool applying = false;

  @override
  String get moduleId => 'mandelbrot';

  @override
  bool get viewerActive => true;

  @override
  Future<bool> applyToController(
    FractalController controller, {
    bool notifyListeners = true,
    void Function()? onCommitted,
    bool Function()? shouldCommit,
  }) async {
    applying = true;
    await fail.future;
    throw StateError('the controller failed after Home unmounted');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('HomeScreen via FlutterFractalsApp', () {
    late MainAppA11yHarness harness;

    setUp(() async {
      harness = MainAppA11yHarness();
      await harness.setUp();
    });

    Widget buildTestWidget() => harness.buildApp();

    Future<DeepLinkService> platformLinks() async {
      const channel = MethodChannel('com.fractalforge/deeplink');
      testerMessenger.setMockMethodCallHandler(channel, (_) async => null);
      final service = DeepLinkService();
      await service.initialize();
      addTearDown(() {
        service.dispose();
        testerMessenger.setMockMethodCallHandler(channel, null);
      });
      return service;
    }

    Future<void> deliverLink(WidgetTester tester, String query) async {
      await testerMessenger.handlePlatformMessage(
        'com.fractalforge/deeplink',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('onDeepLink', 'fractalforge://view?$query'),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    Future<void> settleNumberWall(
        WidgetTester tester, FractalController controller) async {
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 10));
        if (!controller.numberWallPending) {
          await tester.pumpAndSettle();
          if (!controller.numberWallPending) return;
        }
      }
      fail('owned Number Walls request must terminate');
    }

    Widget linkedApp(DeepLinkService links, ViewerSessionStore store) =>
        FlutterFractalsApp(
          presetStore: harness.presetStore,
          accessibilityService: harness.accessibilityService,
          rendererSettingsService: harness.rendererSettingsService,
          deepLinkService: links,
          viewerSessionStore: store,
          skipSplash: true,
          locale: const Locale('en'),
        );

    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'Home search reveals the hidden landscape catalog filters at ${scale}x',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await harness.accessibilityService.setLargeTargets(scale > 1);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(914, 411);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(buildTestWidget());
        await tester.pumpAndSettle();
        final catalog = find.byKey(const Key('catalogCategorySwipeArea'));
        final header = tester.renderObject<RenderSliver>(
            find.byKey(const Key('catalogPinnedFilterBar')));
        final scroll = find.descendant(
            of: catalog, matching: find.byType(CustomScrollView));
        final toggle = find.byKey(const Key('catalogSearchToggleButton'));
        final search = find.byKey(const Key('catalogSearchField'));
        Future<void> hideFilters() async {
          await tester.drag(scroll, const Offset(0, -600));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }

        await hideFilters();
        expect(tester.getTopLeft(catalog).dy + header.geometry!.paintExtent,
            lessThan(82.2));

        Future<void> revealSearch() async {
          await tester.tap(toggle);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(search.hitTestable(), findsOneWidget);
          expect(tester.widget<TextField>(search).focusNode!.hasFocus, isTrue);
        }

        await revealSearch();
        final focus = tester.widget<TextField>(search).focusNode!;
        await hideFilters();
        expect(search.hitTestable(), findsNothing);
        expect(focus.hasFocus, isTrue);
        await revealSearch();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Home search reveals and toggles the portrait catalog field',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      final catalog = find.byKey(const Key('catalogCategorySwipeArea'));
      final scroll = find.descendant(
          of: catalog, matching: find.byType(CustomScrollView));
      final search = find.byKey(const Key('catalogSearchField'));
      final toggle = find.byKey(const Key('catalogSearchToggleButton'));
      final controller = tester.widget<CustomScrollView>(scroll).controller!;

      await tester.drag(scroll, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(search.hitTestable(), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(search.hitTestable(), findsOneWidget);
      final focus = tester.widget<TextField>(search).focusNode!;
      expect(focus.hasFocus, isTrue);

      await tester.drag(scroll, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(search.hitTestable(), findsOneWidget);
      final offset = controller.offset;
      expect(offset, greaterThan(0));
      expect(focus.hasFocus, isTrue);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isFalse);
      expect(controller.offset, offset);
      expect(tester.takeException(), isNull);
    });

    testWidgets('last catalog list card clears the bottom system inset',
        (tester) async {
      const viewport = Size(390, 844);
      const bottomInset = 48.0;
      const recent = [
        'core.mandelbrot',
        'core.julia',
        'core.burning_ship',
        'core.mandelbulb',
        'core.mandelbox',
        'core.sierpinski_triangle',
        'core.phoenix',
        'core.newton_z3',
      ];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('catalog_browse_collection', '@recent');
      await prefs.setStringList('catalog_recent_ids', recent);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      tester.view.padding = const FakeViewPadding(bottom: bottomInset);
      tester.view.viewPadding = const FakeViewPadding(bottom: bottomInset);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      final viewToggle = find.byKey(const Key('catalogViewToggleButton'));
      expect(
          tester.widget<IconButton>(viewToggle).tooltip, 'Switch to list view');
      await tester.tap(viewToggle);
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(viewToggle).tooltip,
          'Switch to miniatures');

      final catalogScroll = find.descendant(
        of: find.byType(FractalCatalogScreen),
        matching: find.byType(CustomScrollView),
      );
      final position =
          tester.widget<CustomScrollView>(catalogScroll).controller!.position;
      await tester.drag(catalogScroll, const Offset(0, -2000));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(position.maxScrollExtent, greaterThan(0));
      expect(position.pixels, position.maxScrollExtent);

      final lastCard = find.byKey(Key('catalogModuleCard_${recent.last}'));
      expect(lastCard.hitTestable(), findsOneWidget);
      final cardBottom = tester.getRect(lastCard).bottom;
      final insetLine = viewport.height - bottomInset;
      expect(cardBottom, lessThanOrEqualTo(insetLine),
          reason:
              'Last card bottom: $cardBottom dp; inset line: $insetLine dp.');
    });

    testWidgets('a platform link opens a renamed module by its legacy id',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();

      await deliverLink(tester, 'type=neta_order16&zoom=2');

      final viewer = find.byType(FractalViewerScreen);
      expect(viewer, findsOneWidget);
      final controller = tester.element(viewer).read<FractalController>();
      expect(controller.module.id, 'ostrowski_squared_16');
      expect(controller.view.zoom, 2);
    });

    testWidgets('a platform link refuses an unknown module id', (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();

      await deliverLink(tester, 'type=no_such_module_xyz');

      expect(find.byType(FractalViewerScreen), findsNothing);
      expect(find.text('Unknown fractal type: no_such_module_xyz'),
          findsOneWidget);
    });

    testWidgets('a platform link applies the linked Lorenz trajectory',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();

      final defaults = OrbitTrajectorySettings.defaultsFor('lorenz_2d');
      final trajectory = defaults.copyWith(
        seed: const OrbitPoint(-0.25, 0.75, 1),
        stepSize: 0.02,
      );
      final payload = base64Url
          .encode(utf8.encode(jsonEncode(trajectory.toJson())))
          .replaceAll('=', '');
      await deliverLink(tester, 'type=lorenz_2d&tr=$payload');

      final viewer = find.byType(FractalViewerScreen);
      expect(viewer, findsOneWidget);
      final controller = tester.element(viewer).read<FractalController>();
      expect(controller.module.id, 'lorenz_2d');
      expect(controller.view.trajectory, trajectory);

      await deliverLink(tester, 'type=lorenz_2d&tr=%%%');
      expect(
          tester.element(viewer).read<FractalController>(), same(controller));
      expect(controller.view.trajectory, defaults);
    });

    testWidgets('linked loops open paused and survive a linked module switch',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      String payload(int seconds, Map<String, Object> delta) => base64Url
          .encode(utf8.encode(jsonEncode({
            'd': seconds,
            'k': [delta]
          })))
          .replaceAll('=', '');
      final viewer = find.byType(FractalViewerScreen);
      final play = find.byKey(const ValueKey('viewerPlayButton'));
      Future<LooperSheet> openLooper() async {
        await tester.longPress(play);
        await tester.pumpAndSettle();
        return tester.widget<LooperSheet>(find.byType(LooperSheet));
      }

      await deliverLink(tester, 't=mandelbrot&z=2&l=${payload(9, {'z': 3})}');
      final controller = tester.element(viewer).read<FractalController>();
      final looper = (await openLooper()).controller;
      expect(looper.canLoop, isTrue);
      expect(looper.duration, const Duration(seconds: 9));
      expect(looper.isPlaying, isFalse);
      expect(controller.view.zoom, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      final delta = {'z': 6, 'juliaCReal': 999, 'unknown': true};
      await deliverLink(tester, 't=julia&z=4&l=${payload(5, delta)}');
      expect((await openLooper()).controller, same(looper));
      expect(looper.canLoop, isTrue);
      expect(looper.duration, const Duration(seconds: 5));
      expect(looper.isPlaying, isFalse);
      expect(controller.view.zoom, 4);
      expect(looper.points.last.view.zoom, 6);
      final schema = controller.module.parameters.singleWhere(
        (param) => param.id == 'juliaCReal',
      );
      expect(looper.points.last.params['juliaCReal'], schema.max);
      expect(looper.points.last.params, isNot(contains('unknown')));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      looper.play();
      expect(looper.isPlaying, isTrue);
      await deliverLink(tester, 't=julia&z=8&l=${payload(7, {'z': 9})}');
      expect(looper.duration, const Duration(seconds: 7));
      expect(looper.isPlaying, isFalse);
      expect(controller.view.zoom, 8);
    });

    testWidgets('a second link resets all omitted visual settings',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await deliverLink(
        tester,
        'type=mandelbrot&transparent=true&rotationLocked=true'
        '&glowEnabled=true&glowSigma=1.5&glowIntensity=0.5'
        '&fluidModeEnabled=true&fluidStrength=1.4'
        '&kaleidoscopeEnabled=true&kaleidoscopeSectors=12'
        '&kaleidoscopeMirror=false&kaleidoscopeRotation=0.25'
        '&kaleidoscopeMirrorMode=2',
      );
      final viewer = find.byType(FractalViewerScreen);
      final controller = tester.element(viewer).read<FractalController>();
      expect(controller.transparentBackground, isTrue);
      expect(controller.rotationLocked, isTrue);
      expect(controller.glowEnabled, isTrue);
      expect(controller.glowSigma, 1.5);
      expect(controller.glowIntensity, 0.5);
      expect(controller.fluidModeEnabled, isTrue);
      expect(controller.fluidStrength, 1.4);
      expect(controller.kaleidoscopeEnabled, isTrue);
      expect(controller.kaleidoscopeSectors, 12);
      expect(controller.kaleidoscopeMirror, isFalse);
      expect(controller.kaleidoscopeRotation, 0.25);
      expect(controller.kaleidoscopeMirrorMode, 2);

      await deliverLink(tester, 't=mandelbrot');
      expect(
          tester.element(viewer).read<FractalController>(), same(controller));
      expect(controller.glowEnabled, isFalse);
      expect(controller.transparentBackground, isFalse);
      expect(controller.rotationLocked, isFalse);
      expect(controller.glowSigma, 1.0);
      expect(controller.glowIntensity, 0.35);
      expect(controller.fluidModeEnabled, isFalse);
      expect(controller.fluidStrength, 1.0);
      expect(controller.kaleidoscopeEnabled, isFalse);
      expect(controller.kaleidoscopeSectors, 8);
      expect(controller.kaleidoscopeMirror, isTrue);
      expect(controller.kaleidoscopeRotation, 0.0);
      expect(controller.kaleidoscopeMirrorMode, 0);
    });

    testWidgets('repeated platform links reuse the Home-owned viewer',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Mandelbrot');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      final catalog = tester.state(find.byType(FractalCatalogScreen));
      final scroll = tester
          .state<ScrollableState>(find
              .descendant(
                of: find.byType(FractalCatalogScreen),
                matching: find.byType(Scrollable),
              )
              .last)
          .position;
      scroll.jumpTo(80);
      await tester.pumpAndSettle();
      final offset = scroll.pixels;
      expect(offset, greaterThan(0));

      for (final entry in ['link', 'catalog', 'reopen']) {
        if (entry == 'catalog') {
          await tester.tap(find.byKey(
            const Key('catalogModuleCard_core.mandelbrot'),
          ));
          await tester.pumpAndSettle();
        } else {
          await deliverLink(tester, 'type=mandelbrot&zoom=3');
        }
        final viewerState = tester.state(find.byType(FractalViewerScreen));
        final controller = tester
            .element(find.byType(FractalViewerScreen))
            .read<FractalController>();
        await deliverLink(tester, 'type=julia&zoom=7&iterations=123');
        await deliverLink(tester, 'type=mandelbrot&zoom=9');
        expect(find.byType(FractalViewerScreen, skipOffstage: false),
            findsOneWidget);
        expect(
            tester.state(find.byType(FractalViewerScreen)), same(viewerState));
        expect(
            tester
                .widget<FractalViewerScreen>(find.byType(FractalViewerScreen))
                .catalogFamily,
            CatalogFamily.core);
        expect(controller.module.id, 'mandelbrot');
        expect(controller.view.zoom, 9);
        expect(store.load()!.viewerActive, isTrue);
        await tester.tap(find.byKey(const Key('viewerBackToCatalogButton')));
        await tester.pumpAndSettle();
        expect(find.byType(FractalViewerScreen, skipOffstage: false),
            findsNothing);
        expect(store.load()!.viewerActive, isFalse);
        expect(tester.state(find.byType(FractalCatalogScreen)), same(catalog));
        expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            'Mandelbrot');
        expect(scroll.pixels, offset);
      }
    });

    testWidgets(
        'a platform link and its loop win before a restored viewer builds',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=mandelbrot&zoom=3');
      final interrupted = store.load()!;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await store.save(interrupted);
      // This frame pushes restoration's route, but has not built its viewer.
      await tester.pumpWidget(linkedApp(links, store));
      expect(find.byType(FractalViewerScreen), findsNothing);
      final loop = base64Url
          .encode(utf8.encode('{"d":9,"k":[{"z":8}]}'))
          .replaceAll('=', '');
      await deliverLink(tester, 'type=julia&zoom=7&l=$loop');
      final controller = tester
          .element(find.byType(FractalViewerScreen))
          .read<FractalController>();
      expect(controller.module.id, 'julia');
      expect(controller.view.zoom, 7);
      expect(find.byType(FractalViewerScreen, skipOffstage: false),
          findsOneWidget);
      await tester.longPress(find.byKey(const ValueKey('viewerPlayButton')));
      await tester.pumpAndSettle();
      final looper =
          tester.widget<LooperSheet>(find.byType(LooperSheet)).controller;
      expect(looper.canLoop, isTrue);
      expect(looper.duration, const Duration(seconds: 9));
      expect(looper.points.last.view.zoom, 8);
      expect(looper.isPlaying, isFalse);
    });

    testWidgets(
        'an interrupted viewer is restored when the platform has no fresh link',
        (tester) async {
      // Android answers getInitialLink with null after activity recreation or
      // a Recents launch, so the saved session must win in that case.
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=julia&zoom=7');
      final interrupted = store.load()!;
      expect(interrupted.viewerActive, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await store.save(interrupted);

      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();

      final controller = tester
          .element(find.byType(FractalViewerScreen))
          .read<FractalController>();
      expect(controller.module.id, 'julia');
      expect(controller.view.zoom, 7);
    });

    testWidgets('a viewer that died before confirming a render is not reopened',
        (tester) async {
      // A GPU driver kill ends the process without dispose, so the session
      // stays active and the render-unconfirmed flag stays set.
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=julia&zoom=7');
      expect(store.renderUnconfirmed, isTrue);
      final interrupted = store.load()!;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await store.save(interrupted);
      await store.markRenderUnconfirmed();

      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();

      expect(
          find.byType(FractalViewerScreen, skipOffstage: false), findsNothing);
      expect(find.byType(FractalCatalogScreen), findsOneWidget);
      expect(store.load()!.viewerActive, isFalse);
      expect(store.renderUnconfirmed, isFalse);
    });

    testWidgets('a viewer confirms its render only after rendering keeps going',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=julia&zoom=7');
      expect(store.renderUnconfirmed, isTrue);
      await tester.pump(const Duration(seconds: 9));
      expect(store.renderUnconfirmed, isTrue);
      await tester.pump(const Duration(seconds: 1));
      // The timer has fired, but confirmation still waits for frames.
      expect(store.renderUnconfirmed, isTrue);
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      expect(store.renderUnconfirmed, isFalse);

      // Switching module needs a fresh confirmation.
      await deliverLink(tester, 'type=mandelbrot&zoom=3');
      expect(store.renderUnconfirmed, isTrue);
    });

    // A driver kill ends the process without dispose: the session stays
    // active and the flag keeps whatever value it had at that moment.
    Future<void> killAndRelaunch(WidgetTester tester, DeepLinkService links,
        ViewerSessionStore store) async {
      final interrupted = store.load()!;
      final unconfirmed = store.renderUnconfirmed;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await store.save(interrupted);
      if (unconfirmed) await store.markRenderUnconfirmed();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
    }

    group('initial browser link', () {
      void setBrowserLink() {
        DeepLinkService.debugInitialBrowserUri =
            Uri.parse('https://preview.example/?type=julia&zoom=7');
        addTearDown(() => DeepLinkService.debugInitialBrowserUri = null);
      }

      for (final hasSnapshot in [true, false]) {
        testWidgets(
            'waits for opt-in after an unconfirmed render '
            '(${hasSnapshot ? 'with' : 'without'} a snapshot)', (tester) async {
          final links = await platformLinks();
          final store = await ViewerSessionStore.create();
          if (hasSnapshot) {
            await tester.pumpWidget(linkedApp(links, store));
            await tester.pumpAndSettle();
            await deliverLink(tester, 'type=julia&zoom=3');
            expect(store.renderUnconfirmed, isTrue);
            setBrowserLink();
            await killAndRelaunch(tester, links, store);
            expect(store.load()!.viewerActive, isFalse);
          } else {
            await store.markRenderUnconfirmed();
            setBrowserLink();
            await tester.pumpWidget(linkedApp(links, store));
            await tester.pumpAndSettle();
          }

          expect(find.byType(FractalCatalogScreen), findsOneWidget);
          expect(find.byType(FractalViewerScreen, skipOffstage: false),
              findsNothing);
          expect(store.renderUnconfirmed, isFalse);
          expect(
              find.text('The previous viewer did not finish rendering, '
                  'so the link was not opened.'),
              findsOneWidget);
          final action =
              find.widgetWithText(SnackBarAction, 'Open link anyway');
          expect(action, findsOneWidget);

          await tester.tap(action);
          await tester.pumpAndSettle();
          final controller = tester
              .element(find.byType(FractalViewerScreen))
              .read<FractalController>();
          expect(controller.module.id, 'julia');
          expect(controller.view.zoom, 7);
        });
      }

      testWidgets('silently ignores an oversized startup address',
          (tester) async {
        final links = await platformLinks();
        final store = await ViewerSessionStore.create();
        DeepLinkService.debugInitialBrowserUri = Uri.parse(
            'https://preview.example/?type=julia&zoom=7&unused=${'a' * 4097}');
        addTearDown(() => DeepLinkService.debugInitialBrowserUri = null);
        await tester.pumpWidget(linkedApp(links, store));
        await tester.pumpAndSettle();

        expect(find.byType(FractalCatalogScreen), findsOneWidget);
        expect(find.byType(FractalViewerScreen, skipOffstage: false),
            findsNothing);
        expect(find.byType(SnackBar), findsNothing);
      });

      testWidgets('opens directly without an unconfirmed render',
          (tester) async {
        final links = await platformLinks();
        final store = await ViewerSessionStore.create();
        setBrowserLink();
        await tester.pumpWidget(linkedApp(links, store));
        await tester.pumpAndSettle();

        final controller = tester
            .element(find.byType(FractalViewerScreen))
            .read<FractalController>();
        expect(controller.module.id, 'julia');
        expect(controller.view.zoom, 7);
        expect(find.byType(SnackBar), findsNothing);
      });
    });

    void drawShaderFrame(WidgetTester tester) {
      tester
          .widget<FractalRenderer>(
              find.byType(FractalRenderer, skipOffstage: false).first)
          .onShaderFrame!();
    }

    testWidgets(
        'a viewer is reopened when it was killed soon after its shader drew',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=julia&zoom=7');
      expect(store.renderUnconfirmed, isTrue);

      // Well inside the 10 s fallback: the shader frame alone confirms.
      drawShaderFrame(tester);
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      expect(store.renderUnconfirmed, isFalse);

      // The user leaves at once and Android kills the process.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      await killAndRelaunch(tester, links, store);

      final controller = tester
          .element(find.byType(FractalViewerScreen))
          .read<FractalController>();
      expect(controller.module.id, 'julia');
      expect(controller.view.zoom, 7);
    });

    testWidgets('a parameter change that hangs the GPU is not reopened',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=julia&zoom=7');
      drawShaderFrame(tester);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(store.renderUnconfirmed, isFalse);

      final controller = tester
          .element(find.byType(FractalViewerScreen))
          .read<FractalController>();
      final iterations = (controller.params['iterations'] as num).toInt();
      controller.updateParam('iterations', iterations + 1);
      await tester.pump();
      expect(store.renderUnconfirmed, isTrue);

      // The driver kills the app before any shader frame finishes.
      await killAndRelaunch(tester, links, store);
      expect(
          find.byType(FractalViewerScreen, skipOffstage: false), findsNothing);
      expect(find.byType(FractalCatalogScreen), findsOneWidget);
    });

    testWidgets('a view change alone keeps the render confirmed',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=julia&zoom=7');
      drawShaderFrame(tester);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(store.renderUnconfirmed, isFalse);

      final controller = tester
          .element(find.byType(FractalViewerScreen))
          .read<FractalController>();
      controller.updateView(controller.view.copyWith(zoom: 8));
      await tester.pump();
      expect(store.renderUnconfirmed, isFalse);
    });

    testWidgets('covered routes and active exports reject links until retry',
        (tester) async {
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('homeSettingsButton')));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=julia&zoom=7');
      expect(find.text('Settings'), findsOneWidget);
      expect(
          find.byType(FractalViewerScreen, skipOffstage: false), findsNothing);
      final navigator =
          tester.state<NavigatorState>(find.byType(Navigator).first);
      navigator.pop();
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=mandelbrot&zoom=3');
      final viewerContext = tester.element(find.byType(FractalViewerScreen));
      final controller = viewerContext.read<FractalController>();
      final before = Map<String, Object>.from(controller.params);
      unawaited(showDialog<void>(
        context: viewerContext,
        builder: (_) => const AlertDialog(title: Text('Blocking operation')),
      ));
      await tester.pumpAndSettle();
      await deliverLink(tester, 'type=julia&zoom=7');
      expect(find.text('Blocking operation'), findsOneWidget);
      expect(controller.module.id, 'mandelbrot');
      expect(controller.view.zoom, 3);
      expect(controller.params, before);
      navigator.pop();
      ScaffoldMessenger.of(viewerContext).clearSnackBars();
      await tester.pumpAndSettle();
      await tester
          .longPress(find.byKey(const ValueKey('viewerSaveShareButton')));
      await tester.pumpAndSettle();
      final export = find.byKey(const ValueKey('viewerOpenExportAction'));
      await tester.ensureVisible(export);
      await tester.pumpAndSettle();
      await tester.tap(export);
      await tester.pumpAndSettle();
      final sheet = tester.state(find.byType(ExportOptionsSheet));
      await deliverLink(tester, 'type=julia&zoom=7');
      expect(tester.state(find.byType(ExportOptionsSheet)), same(sheet));
      expect(controller.module.id, 'mandelbrot');
      expect(controller.params, before);
      expect(controller.view.zoom, 3);
      navigator.pop();
      ScaffoldMessenger.of(viewerContext).clearSnackBars();
      await tester.pumpAndSettle();
      if (Platform.isLinux) {
        final previousPathProvider = PathProviderPlatform.instance;
        final directory = await tester
            .runAsync(() => Directory.systemTemp.createTemp('viewer-picker-'));
        PathProviderPlatform.instance = _DocumentsPathProvider(directory!.path);
        final pickerEntered = Completer<void>();
        final pickerResult = Completer<String?>();
        const pickerChannel = MethodChannel('plugins.flutter.io/file_selector');
        testerMessenger.setMockMethodCallHandler(pickerChannel, (call) async {
          expect(call.method, 'getDirectoryPath');
          pickerEntered.complete();
          return pickerResult.future;
        });
        addTearDown(() async {
          if (!pickerResult.isCompleted) pickerResult.complete(null);
          testerMessenger.setMockMethodCallHandler(pickerChannel, null);
          PathProviderPlatform.instance = previousPathProvider;
          await directory.delete(recursive: true);
        });
        await tester
            .longPress(find.byKey(const ValueKey('viewerSaveShareButton')));
        await tester.pumpAndSettle();
        final share = find.byKey(const ValueKey('viewerShareImageAction'));
        await tester.ensureVisible(share);
        await tester.pumpAndSettle();
        await tester.tap(share);
        // Drain filesystem preflight, stopping at the deferred native picker.
        for (var i = 0; i < 20 && !pickerEntered.isCompleted; i++) {
          await tester.runAsync(() => directory.exists());
          await tester.pump();
        }
        expect(pickerEntered.isCompleted, isTrue);
        await tester.pumpAndSettle();
        expect(ExportCoordinator.shared.isBusy, isFalse);
        await deliverLink(tester, 'type=julia&zoom=7');
        expect(controller.module.id, 'mandelbrot');
        expect(controller.view.zoom, 3);
        pickerResult.complete(null);
        await tester.pumpAndSettle();
      }
      final release = Completer<void>();
      final exporting =
          ExportCoordinator.shared.run(ExportKind.image, (token) async {
        await release.future;
        expect(token.isCancelled, isFalse);
      });
      await deliverLink(tester, 'type=julia&zoom=7');
      expect(ExportCoordinator.shared.isBusy, isTrue);
      expect(controller.module.id, 'mandelbrot');
      expect(controller.view.zoom, 3);
      expect(
          find.text('Finish the current operation, then open the link again.'),
          findsOneWidget);
      release.complete();
      await exporting;
      await deliverLink(tester, 'type=julia&zoom=7');
      expect(controller.module.id, 'julia');
      expect(controller.view.zoom, 7);
      expect(find.byType(FractalViewerScreen, skipOffstage: false),
          findsOneWidget);
    });

    for (final owner in ['modal', 'export', 'back']) {
      testWidgets('pending Number Walls link yields to $owner ownership',
          (tester) async {
        final links = await platformLinks();
        final store = await ViewerSessionStore.create();
        await tester.pumpWidget(linkedApp(links, store));
        await tester.pumpAndSettle();
        await deliverLink(tester, 'type=mandelbrot&zoom=3');
        final viewer = tester.element(find.byType(FractalViewerScreen));
        final controller = viewer.read<FractalController>();
        final before = Map<String, Object>.from(controller.params);
        final navigator = Navigator.of(viewer);
        final release = Completer<void>();
        Future<void>? exporting;
        var claimed = false;
        void claimOwnership() {
          if (claimed || !controller.numberWallPending) return;
          claimed = true;
          if (owner == 'export') {
            exporting = ExportCoordinator.shared
                .run(ExportKind.image, (token) async => release.future);
          } else if (owner == 'modal') {
            unawaited(navigator.push(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Covering operation')),
            )));
          } else {
            navigator.pop();
          }
        }

        controller.addListener(claimOwnership);
        try {
          await deliverLink(tester,
              'type=number_wall&zoom=7&glowEnabled=true&param.prime=%2297%22&param.rows=4&param.columns=16');
          await settleNumberWall(tester, controller);
          expect(claimed, isTrue);
          expect(controller.numberWallPending, isFalse);
          expect(controller.module.id, 'mandelbrot',
              reason: 'certification must not commit under a new route/export');
          expect(controller.params, before);
          expect(controller.view.zoom, 3);
          expect(controller.glowEnabled, isFalse);
          expect(controller.numberWallGrid, isNull);
          if (owner == 'back') {
            expect(find.byType(FractalViewerScreen, skipOffstage: false),
                findsNothing,
                reason: 'a pending link must not reopen the dismissed viewer');
          } else if (owner == 'modal') {
            expect(find.text('Covering operation'), findsOneWidget);
            navigator.pop();
          } else {
            release.complete();
            await exporting;
          }
          await tester.pumpAndSettle();
          await deliverLink(tester,
              'type=number_wall&zoom=7&glowEnabled=true&param.prime=%2297%22&param.rows=4&param.columns=16');
          await settleNumberWall(tester, controller);
          expect(controller.module.id, 'number_wall');
          expect(controller.numberWallGrid, isNotNull);
          expect(controller.view.zoom, 7);
          expect(controller.glowEnabled, isTrue);
        } finally {
          controller.removeListener(claimOwnership);
          if (!release.isCompleted) release.complete();
          await exporting;
        }
      });
    }

    for (final owner in ['none', 'settings', 'export']) {
      testWidgets('pending Number Walls startup restore yields to $owner',
          (tester) async {
        final links = await platformLinks();
        final store = await ViewerSessionStore.create();
        await tester.pumpWidget(linkedApp(links, store));
        await tester.pumpAndSettle();
        await deliverLink(tester, 'type=mandelbrot&zoom=3');
        final first = tester
            .element(find.byType(FractalViewerScreen))
            .read<FractalController>();
        final snapshot = ViewerSessionSnapshot.fromJson({
          ...store.load()!.toJson(),
          'moduleId': 'number_wall',
          'params': {
            ...first.registry.byId('number_wall').defaultPreset.params,
            'rows': 4,
            'columns': 16,
          },
          'glowEnabled': true,
          'controlsVisible': true,
        });
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await store.save(snapshot);
        await tester.pumpWidget(linkedApp(links, store));
        final controller = tester
            .element(find.byType(FractalCatalogScreen))
            .read<FractalController>();
        expect(controller.numberWallPending, isTrue);
        final release = Completer<void>();
        Future<void>? exporting;
        try {
          if (owner == 'settings') {
            await tester.tap(find.byKey(const Key('homeSettingsButton')));
          } else if (owner == 'export') {
            exporting = ExportCoordinator.shared
                .run(ExportKind.image, (token) async => release.future);
          }
          await settleNumberWall(tester, controller);
          if (owner == 'none') {
            expect(controller.module.id, 'number_wall');
            expect(controller.numberWallGrid, isNotNull);
            expect(controller.glowEnabled, isTrue);
            expect(find.byType(FractalViewerScreen, skipOffstage: false),
                findsOneWidget);
            expect(store.load()!.controlsVisible, isTrue);
            expect(find.text('Controls'), findsNothing);
          } else {
            expect(controller.module.id, 'mandelbrot',
                reason:
                    'startup certification must not commit after losing ownership');
            expect(controller.numberWallGrid, isNull);
            expect(controller.glowEnabled, isFalse);
            expect(find.byType(FractalViewerScreen, skipOffstage: false),
                findsNothing);
            if (owner == 'settings')
              expect(find.text('Settings'), findsOneWidget);
          }
        } finally {
          if (!release.isCompleted) release.complete();
          await exporting;
        }
      });
    }

    testWidgets(
        'a startup restore that fails after Home unmounts reports no error',
        (tester) async {
      final links = await platformLinks();
      final store = _FailingRestoreStore(await SharedPreferences.getInstance());
      await tester.pumpWidget(linkedApp(links, store));
      await tester.pump();
      expect(store.snapshot.applying, isTrue,
          reason: 'the restore waits for the controller');

      await tester.pumpWidget(const SizedBox.shrink());
      store.snapshot.fail.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(store.markedInactive, 1,
          reason: 'the failed restore is not tried again at the next start');
    });

    testWidgets('viewer push and pop respect each reduced motion source',
        (tester) async {
      addTearDown(tester
          .binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final links = await platformLinks();
      final store = await ViewerSessionStore.create();
      for (final source in ['normal', 'system', 'app']) {
        tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: source == 'system');
        await harness.accessibilityService.setReducedMotion(source == 'app');
        await tester.pumpWidget(linkedApp(links, store));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(
            const Key('catalogStartHereCard_core.mandelbrot')));
        await tester.pumpAndSettle();
        final route = ModalRoute.of(
          tester.element(find.byType(FractalViewerScreen)),
        )!;
        final expected =
            source == 'normal' ? AppAnimations.slow : Duration.zero;
        expect(route.transitionDuration, expected);
        final reverseDuration = source == 'normal'
            ? const Duration(milliseconds: 300)
            : Duration.zero;
        expect(route.reverseTransitionDuration, reverseDuration);
        await tester.tap(find.byKey(const Key('viewerBackToCatalogButton')));
        await tester.pumpAndSettle();
        await deliverLink(tester, 'type=mandelbrot&zoom=3');
        final linkRoute = ModalRoute.of(
          tester.element(find.byType(FractalViewerScreen)),
        )!;
        final linkDuration =
            source == 'normal' ? AppAnimations.normal : Duration.zero;
        expect(linkRoute.transitionDuration, linkDuration);
        expect(linkRoute.reverseTransitionDuration, reverseDuration);
        await tester.tap(find.byKey(const Key('viewerBackToCatalogButton')));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    });

    testWidgets('starts with catalog visible', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Fractal Forge'), findsOneWidget);
      expect(
          find.byKey(const Key('catalogSearchToggleButton')), findsOneWidget);
    });

    for (final (locale, label) in const [
      (Locale('en'), 'Explore catalog'),
      (Locale('es'), 'Explorar catálogo'),
    ]) {
      testWidgets('Explore catalog semantics are localized in $locale',
          (tester) async {
        await tester.pumpWidget(FlutterFractalsApp(
          presetStore: harness.presetStore,
          accessibilityService: harness.accessibilityService,
          rendererSettingsService: harness.rendererSettingsService,
          locale: locale,
        ));
        await tester.pumpAndSettle();

        final catalogSemantics = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.child is FractalCatalogScreen,
        );
        expect(tester.getSemantics(catalogSemantics).label, label);
        if (locale.languageCode == 'es') {
          expect(find.bySemanticsLabel('Explore catalog'), findsNothing);
        }
      });
    }

    final mandelbrotCard =
        find.byKey(const Key('catalogModuleCard_core.mandelbrot'));
    final catalogStar =
        find.byKey(const Key('catalogFavorite_core.mandelbrot'));
    final favoritesChip =
        find.byKey(const Key('catalogCategoryChip_favorites'));
    final viewerStar = find.byKey(const Key('viewerFavoriteButton'));
    final viewerBack = find.byKey(const Key('viewerBackToCatalogButton'));

    Future<void> searchMandelbrot(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Mandelbrot');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      tester.testTextInput.hide();
    }

    Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    void expectViewerStar(WidgetTester tester, String label, bool favorite) {
      expect(find.byTooltip(label), findsOneWidget);
      final named = find.semantics.byLabel(label);
      expect(named, findsOne);
      final data = named.evaluate().single.getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.flagsCollection.isToggled,
          favorite ? Tristate.isTrue : Tristate.isFalse);
    }

    testWidgets('viewer favorites update the live catalog and persist',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final prefs = await SharedPreferences.getInstance();
      const prefKey = 'catalog_favorite_ids';
      await tester.pumpWidget(buildTestWidget());
      await searchMandelbrot(tester);
      expect(tester.getSemantics(favoritesChip).label,
          contains('Favorites filter, 0 fractals'));

      await tapAndSettle(tester, mandelbrotCard);
      expectViewerStar(tester, 'Add to favorites', false);
      await tapAndSettle(tester, viewerStar);
      expectViewerStar(tester, 'Remove from favorites', true);
      expect(find.text('Added to favorites'), findsOneWidget);
      expect(tester.takeAnnouncements(),
          contains(isAccessibilityAnnouncement('Added to favorites')));
      expect(prefs.getStringList(prefKey), ['core.mandelbrot']);

      await tapAndSettle(tester, viewerBack);
      expect(tester.widget<IconButton>(catalogStar).tooltip,
          'Remove from favorites');
      expect(tester.getSemantics(favoritesChip).label,
          matches(r'^Favorites filter, 1 fractal\b'));

      await tapAndSettle(tester, favoritesChip);
      await tapAndSettle(tester, mandelbrotCard);
      await tapAndSettle(tester, viewerStar);
      expectViewerStar(tester, 'Add to favorites', false);
      expect(find.text('Removed from favorites'), findsOneWidget);
      expect(tester.takeAnnouncements(),
          contains(isAccessibilityAnnouncement('Removed from favorites')));
      expect(prefs.getStringList(prefKey), isEmpty);

      await tapAndSettle(tester, viewerBack);
      final favorites = tester.getSemantics(favoritesChip);
      expect(favorites.label, contains('Favorites filter, 0 fractals'));
      expect(favorites.label, isNot(contains('selected')));
      expect(favorites.flagsCollection.isSelected, Tristate.isTrue);
      expect(mandelbrotCard, findsNothing);
      await tapAndSettle(
          tester, find.byKey(const Key('catalogCollectionChip_explore')));
      expect(
          tester.widget<IconButton>(catalogStar).tooltip, 'Add to favorites');
      semantics.dispose();
    });

    testWidgets(
        'viewer keeps the star unchanged when saving fails and can retry',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final previous = SharedPreferencesStorePlatform.instance;
      final preferences = _RejectFirstFavoriteWrite();
      SharedPreferencesStorePlatform.instance = preferences;
      addTearDown(() => SharedPreferencesStorePlatform.instance = previous);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(buildTestWidget());
      await searchMandelbrot(tester);
      await tapAndSettle(tester, mandelbrotCard);

      // A concurrent preference write is visible in the legacy API's cache
      // before the platform commits it. Favorite failure must not reset it.
      const recentKey = 'catalog_recent_ids';
      const recents = ['core.julia', 'core.mandelbrot'];
      final releaseRecentWrite = Completer<void>();
      preferences.pendingRecentWrite = releaseRecentWrite;
      addTearDown(() {
        if (!releaseRecentWrite.isCompleted) releaseRecentWrite.complete();
      });
      final recentWrite = prefs.setStringList(recentKey, recents);
      await tapAndSettle(tester, viewerStar);

      const failure = 'Couldn’t save the favorite change. Try again.';
      expectViewerStar(tester, 'Add to favorites', false);
      expect(find.text(failure), findsOneWidget);
      expect(tester.takeAnnouncements(),
          contains(isAccessibilityAnnouncement(failure)));
      expect(find.text('Added to favorites'), findsNothing);
      expect(prefs.getStringList('catalog_favorite_ids'), isNull);
      expect(await preferences.getAll(),
          isNot(contains('flutter.catalog_favorite_ids')));
      expect(prefs.getStringList(recentKey), recents);
      releaseRecentWrite.complete();
      expect(await recentWrite, isTrue);

      await tapAndSettle(tester, viewerStar);
      expectViewerStar(tester, 'Remove from favorites', true);
      expect(find.text('Added to favorites'), findsOneWidget);
      expect((await preferences.getAll())['flutter.catalog_favorite_ids'],
          ['core.mandelbrot']);
      semantics.dispose();
    });

    testWidgets('viewer reflects catalog favorite and tracks the active module',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(buildTestWidget());
      await searchMandelbrot(tester);
      await tapAndSettle(tester, catalogStar);
      await tapAndSettle(tester, mandelbrotCard);
      expectViewerStar(tester, 'Remove from favorites', true);

      final controller = tester
          .element(find.byType(FractalViewerScreen))
          .read<FractalController>();
      controller.selectModule(controller.registry.byId('julia'),
          animate: false);
      await tester.pumpAndSettle();
      expectViewerStar(tester, 'Add to favorites', false);
      controller.selectModule(controller.registry.byId('mandelbrot'),
          animate: false);
      await tester.pumpAndSettle();
      expectViewerStar(tester, 'Remove from favorites', true);
      semantics.dispose();
    });

    for (final (size, scale, locale, label) in const [
      (Size(390, 844), 2.0, Locale('en'), 'Add to favorites'),
      (Size(320, 568), 2.0, Locale('es'), 'Añadir a favoritos'),
    ]) {
      testWidgets('viewer favorite is accessible at $size and ${scale}x',
          (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(FlutterFractalsApp(
          presetStore: harness.presetStore,
          accessibilityService: harness.accessibilityService,
          rendererSettingsService: harness.rendererSettingsService,
          locale: locale,
          skipSplash: true,
        ));
        await searchMandelbrot(tester);
        await tapAndSettle(tester, mandelbrotCard);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();

        void checkTarget(double minimumSize) {
          expectViewerStar(tester, label, false);
          expect(viewerStar.hitTestable(), findsOneWidget);
          final button = tester.getRect(viewerStar);
          expect(button.size.shortestSide, greaterThanOrEqualTo(minimumSize));
          expect(button.overlaps(tester.getRect(viewerBack)), isFalse);
          expect(
              button.overlaps(
                  tester.getRect(find.byKey(const Key('viewerTitleChip')))),
              isFalse);
        }

        checkTarget(48);
        await harness.accessibilityService.setLargeTargets(true);
        await tester.pumpAndSettle();
        checkTarget(56);
        semantics.dispose();
      });
    }

    for (final mode in ['normal', 'controls', 'fullscreen']) {
      testWidgets('returns directly to the filtered catalog from $mode view',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();

        await tester.pumpWidget(buildTestWidget());
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Mandelbrot');
        await tester.pumpAndSettle(const Duration(milliseconds: 400));
        final catalogScrollView = find.descendant(
          of: find.byType(FractalCatalogScreen),
          matching: find.byType(CustomScrollView),
        );
        final scroll =
            tester.widget<CustomScrollView>(catalogScrollView).controller!;
        scroll.jumpTo(32);
        await tester.pumpAndSettle();
        final offset = scroll.offset;
        expect(offset, greaterThan(0));
        final card = find.byWidgetPredicate((widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>)
                .value
                .startsWith('catalogModuleCard_'));
        await tester.tap(card.first);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('fractalViewerRoot')), findsOneWidget);
        if (mode == 'fullscreen') {
          await tester
              .ensureVisible(find.byKey(const ValueKey('viewerToolsButton')));
          await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
          await tester.pumpAndSettle();
          final fullscreen =
              find.byKey(const ValueKey('viewerFullscreenButton'));
          await tester.ensureVisible(fullscreen);
          await tester.pumpAndSettle();
          await tester.tap(fullscreen);
          await tester.pumpAndSettle();
        } else if (mode == 'controls') {
          // Holding Edit opens the HUD directly.
          await tester
              .longPress(find.byKey(const ValueKey('viewerControlsButton')));
          await tester.pumpAndSettle();
        }
        final back = find.byKey(const Key('viewerBackToCatalogButton'));
        expect(back, findsOneWidget);
        expect(find.bySemanticsLabel('Back to catalog'), findsOneWidget);
        expect(tester.getSemantics(back).rect.height, greaterThanOrEqualTo(48));
        expect(tester.getSize(back).height, greaterThanOrEqualTo(48));
        if (mode == 'normal') {
          Focus.of(tester.element(
            find.descendant(of: back, matching: find.byType(Icon)),
          )).requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        } else {
          await tester.tap(back);
        }
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('fractalViewerRoot')), findsNothing);
        final search = tester.widget<TextField>(find.byType(TextField));
        expect(search.controller!.text, 'Mandelbrot');
        expect(search.focusNode!.hasFocus, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        expect(
          tester.widget<CustomScrollView>(catalogScrollView).controller!.offset,
          offset,
        );
        expect(tester.takeException(), isNull);
        semantics.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }

    testWidgets('displays fractal modules in catalog', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate((widget) {
          final key = widget.key;
          return key is ValueKey<String> &&
              key.value.startsWith('catalogStartHereCard_');
        }),
        findsWidgets,
      );
      expect(
          find.byKey(const Key('catalogSearchToggleButton')), findsOneWidget);
    });

    testWidgets('has search field', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('catalogSearchField')), findsOneWidget);
    });

    testWidgets('has no bottom tabs; settings opens from gear', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byKey(const Key('homeSettingsButton')), findsOneWidget);

      await tester.tap(find.byKey(const Key('homeSettingsButton')));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets(
        'high contrast toggle changes app theme and restores prior theme',
        (tester) async {
      await harness.accessibilityService.setThemeMode(AppThemeMode.oled);
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      ThemeData appTheme() =>
          tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;

      expect(appTheme().primaryColor, AppTheme.oled.primaryColor);

      await harness.accessibilityService.setHighContrast(true);
      await tester.pump();

      expect(harness.accessibilityService.themeMode, AppThemeMode.highContrast);
      expect(appTheme().primaryColor, AppTheme.highContrast.primaryColor);

      await harness.accessibilityService.setHighContrast(false);
      await tester.pump();

      expect(harness.accessibilityService.themeMode, AppThemeMode.oled);
      expect(appTheme().primaryColor, AppTheme.oled.primaryColor);
    });

    testWidgets('large targets setting increases Material control hit areas',
        (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();
      final normalSize = tester.getSize(
        find.byKey(const Key('catalogSearchToggleButton')),
      );

      await harness.accessibilityService.setLargeTargets(true);
      await tester.pump();
      final largeSize = tester.getSize(
        find.byKey(const Key('catalogSearchToggleButton')),
      );

      expect(largeSize.width, greaterThan(normalSize.width));
      expect(largeSize.height, greaterThan(normalSize.height));
      expect(largeSize.shortestSide, greaterThanOrEqualTo(56));
    });

    testWidgets('top app-bar actions expose semantic labels and tooltips',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Search fractals'), findsOneWidget);
      expect(find.bySemanticsLabel('Switch to list view'), findsOneWidget);
      expect(find.bySemanticsLabel('Settings'), findsOneWidget);

      expect(
        tester
            .widget<IconButton>(
              find.byKey(const Key('catalogSearchToggleButton')),
            )
            .tooltip,
        'Search fractals',
      );
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const Key('catalogViewToggleButton')),
            )
            .tooltip,
        'Switch to list view',
      );
      expect(
        tester
            .widget<IconButton>(find.byKey(const Key('homeSettingsButton')))
            .tooltip,
        'Settings',
      );
      semantics.dispose();
    });
  });
}
