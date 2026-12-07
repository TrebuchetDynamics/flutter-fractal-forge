import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_fractals/features/viewer/chrome/fractal_view_controls.dart';
import 'package:flutter_fractals/features/viewer/chrome/viewer_tools.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('long-pressing Mix offers category selection', (tester) async {
    var categories = 0;
    await _pumpHarness(tester, onRandomCategories: () => categories++);

    await tester
        .longPress(find.byKey(const ValueKey('viewerRandomFractalFab')));
    await tester.pumpAndSettle();

    expect(categories, 0);
    expect(find.text('Random options'), findsOneWidget);
    final option = find.byKey(const ValueKey('randomOption_categories'));
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(categories, 1);
    expect(find.text('Random options'), findsNothing);
  });

  testWidgets('secondary actions announce and support Shift+Enter on the FAB',
      (tester) async {
    final handle = tester.ensureSemantics();
    var editInvoked = false;
    await _pumpHarness(
      tester,
      onEditTextOverlay: () => editInvoked = true,
    );
    await tester.pumpAndSettle();

    await _openMore(tester);
    await tester
        .ensureVisible(find.byKey(const ValueKey('viewerTextOverlayFab')));
    await tester.pumpAndSettle();
    final tooltip = find.byTooltip('Text overlay');
    final fab = find.byKey(const ValueKey('viewerTextOverlayFab'));
    expect(fab, findsOneWidget);
    final semantics = find.bySemanticsLabel('Text overlay');
    expect(semantics, findsOneWidget);
    expect(
      tester.getSemantics(semantics).getSemanticsData().hint,
      'Long press or Shift+Enter opens the secondary action.',
    );

    final gesture = find.descendant(
      of: fab,
      matching: find.byType(GestureDetector),
    );
    Focus.of(tester.element(gesture)).requestFocus();
    await tester.pump();
    expect(Focus.of(tester.element(tooltip)).hasFocus, isTrue);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(editInvoked, isTrue);
    expect(find.byKey(const ValueKey('viewerTextOverlayFab')), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('viewer overflow exposes localized actions and dispatches each',
      (tester) async {
    final invoked = <String>[];
    await _pumpHarness(
      tester,
      onExport: () => invoked.add('export'),
      onShareLink: () => invoked.add('link'),
      onShareImage: () => invoked.add('image'),
      onWallpaper: () => invoked.add('wallpaper'),
    );

    final menu = find.byKey(const ValueKey('viewerSaveShareButton'));
    expect(menu, findsOneWidget);
    expect(find.byTooltip('Save & share'), findsOneWidget);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Export'), findsOneWidget);
    expect(find.text('Copy view link'), findsOneWidget);
    expect(find.text('Share image'), findsOneWidget);
    expect(find.text('Wallpaper'), findsOneWidget);

    for (final entry in const {
      'Export': 'export',
      'Copy view link': 'link',
      'Share image': 'image',
      'Wallpaper': 'wallpaper',
    }.entries) {
      final action = find.text(entry.key);
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(action));
      await tester.pumpAndSettle();
      expect(invoked, contains(entry.value));
      if (entry.key != 'Wallpaper') {
        await tester.tap(menu);
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('viewer overflow localizes its accessible label in Spanish',
      (tester) async {
    await _pumpHarness(tester, locale: const Locale('es'));
    expect(find.byTooltip('Guardar y compartir'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('viewerSaveShareButton')));
    await tester.pumpAndSettle();
    expect(find.text('Exportar'), findsOneWidget);
    expect(find.text('Compartir imagen'), findsOneWidget);
    expect(find.text('Export'), findsNothing);
  });

  testWidgets('desktop overflow omits unsupported wallpaper action',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await _pumpHarness(tester);

    await tester.tap(find.byKey(const ValueKey('viewerSaveShareButton')));
    await tester.pumpAndSettle();

    expect(find.text('Export'), findsOneWidget);
    expect(find.text('Wallpaper'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('long-pressing kaleidoscope FAB opens section picker',
      (tester) async {
    int? selectedSectors;

    await _pumpHarness(
      tester,
      onSetSectors: (value) => selectedSectors = value,
    );

    await _revealTool(tester, 'viewerKaleidoscopeFab');
    await tester.longPress(find.byKey(const ValueKey('viewerKaleidoscopeFab')));
    await tester.pumpAndSettle();

    expect(find.text('Kaleidoscope sections'), findsOneWidget);
    expect(find.text('Wedge count'), findsOneWidget);
    expect(
      find.text('Reflect each wedge for sharper radial symmetry.'),
      findsOneWidget,
    );

    await tester.tap(find.text('12'));
    await tester.pump();

    expect(selectedSectors, 12);
  });

  testWidgets('kaleidoscope sheet offers every reachable sector count',
      (tester) async {
    // FractalController.setKaleidoscopeSectors clamps to 4..16 and snaps odd
    // inputs down, so these are exactly the values the app can hold. A missing
    // chip is a state the sheet can neither show as selected nor restore.
    const reachable = [4, 6, 8, 10, 12, 14, 16];

    for (final sectors in reachable) {
      int? selectedSectors;
      await _pumpHarness(
        tester,
        sectors: sectors,
        onSetSectors: (value) => selectedSectors = value,
      );

      await _revealTool(tester, 'viewerKaleidoscopeFab');
      await tester
          .longPress(find.byKey(const ValueKey('viewerKaleidoscopeFab')));
      await tester.pumpAndSettle();

      final chip = find.widgetWithText(ChoiceChip, '$sectors');
      expect(chip, findsOneWidget, reason: 'no chip for $sectors sectors');
      expect(
        tester.widget<ChoiceChip>(chip).selected,
        isTrue,
        reason: '$sectors sectors opened with nothing selected',
      );

      await tester.tap(chip);
      await tester.pump();
      expect(selectedSectors, sectors);

      // Close before the next iteration: pumpWidget reuses the Navigator
      // element, so a left-open sheet would survive into the next case.
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('phone wedge choices use a balanced four plus three grid',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpHarness(tester);

    await _revealTool(tester, 'viewerKaleidoscopeFab');
    await tester.longPress(find.byKey(const ValueKey('viewerKaleidoscopeFab')));
    await tester.pumpAndSettle();

    final rects = <Rect>[
      for (final sectors in const [4, 6, 8, 10, 12, 14, 16])
        tester.getRect(find.widgetWithText(ChoiceChip, '$sectors')),
    ];
    final rows = <double, int>{};
    for (final rect in rects) {
      rows.update(rect.top, (count) => count + 1, ifAbsent: () => 1);
      expect(rect.height, greaterThanOrEqualTo(48));
    }

    expect(rows.values.toList(), [4, 3]);
  });

  testWidgets('mirror toggle exposes its label and state on one node',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpHarness(tester);

    await _revealTool(tester, 'viewerKaleidoscopeFab');
    await tester.longPress(find.byKey(const ValueKey('viewerKaleidoscopeFab')));
    await tester.pumpAndSettle();

    // Only nodes the platform actually surfaces — a node merged into an
    // ancestor is not reported to TalkBack/VoiceOver separately.
    final toggles = <SemanticsNode>[];
    void collect(SemanticsNode node) {
      if (!node.isMergedIntoParent &&
          node.getSemanticsData().flagsCollection.isToggled != Tristate.none) {
        toggles.add(node);
      }
      node.visitChildren((child) {
        collect(child);
        return true;
      });
    }

    // Semantics live on this pipeline owner; rootPipelineOwner.semanticsOwner
    // is null in a widget test. Matches test/a11y/semantics/.
    // ignore: deprecated_member_use
    collect(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);

    expect(toggles, hasLength(1),
        reason: 'switch and row announced separately');
    expect(toggles.single.getSemanticsData().label, contains('Mirror wedges'));
    expect(
      toggles.single.getSemanticsData().flagsCollection.isToggled,
      Tristate.isTrue,
      reason: 'mirror is on but the node does not say so',
    );

    handle.dispose();
  });

  testWidgets('single-action FABs open no sheet on long press', (tester) async {
    // These toggle or open something directly; a sheet whose only tile
    // repeats that action just costs a second tap. Text-overlay and Fourier
    // are intentionally excluded: their long press runs the edit/settings
    // secondary action instead of opening a sheet.
    for (final entry in const {
      'viewerFullscreenButton': true,
      'viewerSaveShareOptions': true,
    }.entries) {
      await _pumpHarness(tester);
      if (entry.value) await _revealTool(tester, entry.key);
      await tester.longPress(find.byKey(ValueKey(entry.key)));
      await tester.pumpAndSettle();

      // Long press must not add a sheet; a More row also stays on More.
      expect(
          find.byType(BottomSheet), entry.value ? findsOneWidget : findsNothing,
          reason: entry.key);
      if (entry.value) {
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('viewerShortMoreViewport')),
                matching: find.text('Tools')),
            findsOneWidget,
            reason: entry.key);
        await tester.ensureVisible(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('FAB without a secondary action ignores long press',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: FloatingActionButtonWidget(
            key: ValueKey('bareFab'),
            icon: Icons.fullscreen_exit_rounded,
            tooltip: 'Exit fullscreen',
            onPressed: _noop,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.longPress(find.byKey(const ValueKey('bareFab')));
    await tester.pumpAndSettle();

    // No sheet whose only content restates the tap action the user just held.
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byTooltip('Close'), findsNothing);
  });

  testWidgets('category chooser and kaleidoscope copy localize to Spanish',
      (tester) async {
    var categories = 0;
    await _pumpHarness(tester,
        locale: const Locale('es'), onRandomCategories: () => categories++);

    await tester
        .longPress(find.byKey(const ValueKey('viewerRandomFractalFab')));
    await tester.pumpAndSettle();
    expect(categories, 0);
    expect(find.text('Opciones aleatorias'), findsOneWidget);
    final option = find.byKey(const ValueKey('randomOption_categories'));
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(categories, 1);
    expect(find.text('Opciones aleatorias'), findsNothing);

    await _revealTool(tester, 'viewerKaleidoscopeFab');
    await tester.longPress(find.byKey(const ValueKey('viewerKaleidoscopeFab')));
    await tester.pumpAndSettle();

    expect(find.text('Secciones del kaleidoscopio'), findsOneWidget);
    expect(find.text('Número de sectores'), findsOneWidget);
    expect(find.text('Reflejar sectores'), findsOneWidget);
    expect(find.text('Kaleidoscope sections'), findsNothing);
    expect(find.text('Wedge count'), findsNothing);
  });
}

Future<void> _openMore(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('viewerToolsButton')));
  await tester.tap(find.byKey(const ValueKey('viewerToolsButton')));
  await tester.pumpAndSettle();
}

Future<void> _revealTool(WidgetTester tester, String key) async {
  await _openMore(tester);
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

void _noop() {}

Future<void> _pumpHarness(
  WidgetTester tester, {
  ValueChanged<int>? onSetSectors,
  VoidCallback? onEditTextOverlay,
  Locale locale = const Locale('en'),
  int sectors = 8,
  VoidCallback? onExport,
  VoidCallback? onShareLink,
  VoidCallback? onShareImage,
  VoidCallback? onWallpaper,
  VoidCallback? onRandomCategories,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: _Harness(
          onSetSectors: onSetSectors ?? (_) {},
          onEditTextOverlay: onEditTextOverlay ?? () {},
          onExport: onExport ?? () {},
          onShareLink: onShareLink ?? () {},
          onShareImage: onShareImage ?? () {},
          onWallpaper: onWallpaper ?? () {},
          onRandomCategories: onRandomCategories ?? () {},
          sectors: sectors,
        ),
      ),
    ),
  );
  await tester.pump();
}

class _Harness extends StatefulWidget {
  final ValueChanged<int> onSetSectors;
  final VoidCallback onEditTextOverlay;
  final VoidCallback onExport;
  final VoidCallback onShareLink;
  final VoidCallback onShareImage;
  final VoidCallback onWallpaper;
  final VoidCallback onRandomCategories;
  final int sectors;

  const _Harness({
    required this.onSetSectors,
    required this.onEditTextOverlay,
    required this.onExport,
    required this.onShareLink,
    required this.onShareImage,
    required this.onWallpaper,
    required this.onRandomCategories,
    required this.sectors,
  });

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fabController = AnimationController(
    vsync: this,
    value: 1,
  );

  @override
  void dispose() {
    _fabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FractalViewControls(
      fabController: _fabController,
      isExporting: false,
      kaleidoscopeEnabled: false,
      kaleidoscopeSectors: widget.sectors,
      kaleidoscopeMirror: true,
      looperPlaying: false,
      fourierEnabled: false,
      textOverlayEnabled: false,
      commands: ViewerCommands(
        motion: ViewerMotionCommands(
          toggleLooper: () {},
          openLooper: () {},
          toggleFourier: () {},
          openFourierSettings: () {},
        ),
        presentation: ViewerPresentationCommands(
          openControls: () {},
          randomizeParams: () {},
          openRandomFractal: () {},
          toggleFullscreen: () {},
          cycleColorScheme: () {},
          openPalettePicker: () {},
          toggleKaleidoscope: () {},
          setKaleidoscopeSectors: widget.onSetSectors,
          setKaleidoscopeMirror: (_) {},
          toggleTextOverlay: () {},
          editTextOverlay: widget.onEditTextOverlay,
          openRandomCategories: widget.onRandomCategories,
        ),
        share: ViewerShareCommands(
          openExport: widget.onExport,
          shareLink: widget.onShareLink,
          shareImage: widget.onShareImage,
          reportFractal: () {},
          openWallpaper: widget.onWallpaper,
        ),
      ),
    );
  }
}
