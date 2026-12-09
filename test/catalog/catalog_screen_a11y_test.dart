import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../a11y/accent_contrast_test.dart' show contrastRatio;
import '../a11y/semantics/interactive_name_audit.dart';
import '../helpers/overflow_guard.dart';

Future<void> _pumpCatalog(
  WidgetTester tester, {
  double textScale = 1.0,
  Size? size,
  Locale? locale = const Locale('en'),
  String query = '',
  double keyboardInset = 0,
  ThemeData? theme,
}) async {
  if (size != null) {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }
  SharedPreferences.setMockInitialValues({'catalog_browse_query': query});
  final registry = ModuleRegistry();
  final controller = FractalController(registry);
  addTearDown(controller.dispose);
  final presetStore = await PresetStore.create();
  final rendererSettings =
      RendererSettingsService(await SharedPreferences.getInstance());
  addTearDown(rendererSettings.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider.value(value: registry),
        ChangeNotifierProvider.value(value: controller),
        Provider.value(value: presetStore),
        ChangeNotifierProvider.value(value: rendererSettings),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.dark,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardInset),
          ),
          child: child!,
        ),
        home: const Scaffold(body: FractalCatalogScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('FractalCatalogScreen accessibility', () {
    testWidgets('every control is named exactly once', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCatalog(tester);
      final root = semanticsRoot(tester);

      expect(operableControlNames(root), isNotEmpty,
          reason: 'the grid never rendered, so the rest would pass vacuously');
      expect(findUnnamedControls(root).map((c) => '$c').toList(), isEmpty);
      expect(findStackedStops(root), isEmpty);
      handle.dispose();
    });

    testWidgets('meets contrast and tap target guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCatalog(tester);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('the search field is reachable and readable', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCatalog(tester);
      await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('catalogCategoryScroll')), findsOneWidget);
      expect(find.byKey(const Key('catalogSearchField')), findsOneWidget);
      final root = semanticsRoot(tester);
      expect(findUnnamedControls(root).map((c) => '$c').toList(), isEmpty);
      expect(findStackedStops(root), isEmpty);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('catalog header exposes one named search text field',
        (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await _pumpCatalog(tester);

        void expectNamedSearchField() {
          final viewport = tester.semantics.find(
            find.byKey(const Key('catalogPinnedFilterBar')),
          );
          final fields = <SemanticsData>[];
          void collectFields(SemanticsNode node) {
            final data = node.getSemanticsData();
            if (!node.isMergedIntoParent && data.flagsCollection.isTextField) {
              fields.add(data);
            }
            node.visitChildren((child) {
              collectFields(child);
              return true;
            });
          }

          // The pinned header contributes nodes outside the scrolling results.
          viewport.visitChildren((child) {
            if (child.isTagged(RenderViewport.excludeFromScrolling)) {
              collectFields(child);
            }
            return true;
          });
          final descriptions = fields
              .map((data) => 'label="${data.label}", hint="${data.hint}"')
              .join('; ');
          expect(fields, hasLength(1), reason: descriptions);
          expect(
            fields.single.label,
            contains('Search by name, formula or family'),
          );
        }

        expectNamedSearchField();
        await tester.enterText(
          find.byKey(const Key('catalogSearchField')),
          'Mandelbrot',
        );
        await tester.pumpAndSettle();
        expectNamedSearchField();
      } finally {
        handle.dispose();
      }
    });

    for (final (name, theme) in [
      ('dark', AppTheme.dark),
      ('OLED', AppTheme.oled),
      ('high contrast', AppTheme.highContrast),
    ]) {
      testWidgets('a disabled dimension choice keeps 4.5:1 contrast in $name',
          (tester) async {
        // 'barnsley' matches only 2D entries, so the 3D item is disabled.
        await _pumpCatalog(tester, query: 'barnsley', theme: theme);
        await tester.tap(find.byKey(const Key('catalogDimensionMenu')));
        await tester.pumpAndSettle();

        final item = tester.widget<PopupMenuItem<Object>>(
            find.byKey(const Key('catalogDimensionChip_3d')));
        expect(item.enabled, isFalse);
        final label = find.text('3D · 0');
        final text = tester.renderObject<RenderParagraph>(label);
        final color = text.text.style!.color!;
        final surface = tester
            .widget<Material>(
                find.ancestor(of: label, matching: find.byType(Material)).first)
            .color!;
        expect(contrastRatio(Color.alphaBlend(color, surface), surface),
            greaterThanOrEqualTo(4.5),
            reason: 'disabled item $color on menu $surface');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('search hint is shown in Spanish', (tester) async {
      await _pumpCatalog(tester, locale: const Locale('es'));
      await tester.tap(find.byKey(const Key('catalogSearchToggleButton')));
      await tester.pumpAndSettle();

      expect(find.text('Nombre, fórmula o familia'), findsOneWidget);
    });

    for (final locale in const [Locale('en'), Locale('es')]) {
      for (final scale in const [1.0, 3.0]) {
        testWidgets(
            'phone dimension menu shows 2D at ${scale}x '
            '(${locale.languageCode})', (tester) async {
          final menu = find.byKey(const Key('catalogDimensionMenu'));
          await expectNoOverflow(() async {
            await _pumpCatalog(tester,
                textScale: scale, size: const Size(320, 568), locale: locale);
            await tester.tap(menu);
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('catalogDimensionChip_2d')));
            await tester.pumpAndSettle();
          }, reason: '2D at ${scale}x (${locale.languageCode})');
          expect(find.descendant(of: menu, matching: find.text('2D')),
              findsOneWidget);
          final rect = tester.getRect(menu);
          expect(rect.height, greaterThanOrEqualTo(48));
          expect(rect.width, greaterThanOrEqualTo(48));
          expect(rect.right, lessThanOrEqualTo(304));
        });
      }
    }

    // The repo's layout sweep in test/layout covers 375/428/768 at up to 2.0x.
    // The narrow widths and 3.0x below are where the sheets and the HUD broke,
    // so the catalogue is held to them too.
    for (final scale in const [1.0, 1.3, 2.0, 3.0]) {
      for (final size in const [Size(360, 640), Size(320, 568)]) {
        testWidgets('no overflow at ${scale}x on $size', (tester) async {
          await expectNoOverflow(
            () => _pumpCatalog(tester, textScale: scale, size: size),
            reason: '$scale x on $size',
          );
        });
      }
    }

    testWidgets('reviewed formulas and variant headings fit at large text size',
        (tester) async {
      await expectNoOverflow(
        () async {
          await _pumpCatalog(tester,
              query: 'Julia', textScale: 3.0, size: const Size(320, 568));
          await tester.scrollUntilVisible(
            find.byKey(const Key('catalogModuleCard_core.julia')),
            200,
            scrollable: find.byWidgetPredicate((widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down),
          );
          await tester.pumpAndSettle();
        },
        reason: 'formula captions and reviewed variant headings at 3.0x',
      );
      expect(find.byKey(const Key('catalogSearchField')), findsOneWidget);
      expect(find.byKey(const Key('catalogCategoryScroll')), findsOneWidget);
      final details = find.byKey(const Key('catalogMathDetails_core.julia'));
      await tester.ensureVisible(details);
      await tester.pumpAndSettle();
      await tester.tap(details);
      await tester.pumpAndSettle();
      expect(find.textContaining('Source-reviewed recurrence'), findsOneWidget);
    });

    for (final locale in const [Locale('en'), Locale('es')]) {
      testWidgets(
          'Fibonacci card caption fits at large text size (${locale.languageCode})',
          (tester) async {
        await expectNoOverflow(
          () async {
            await _pumpCatalog(tester,
                query: 'Fibonacci',
                locale: locale,
                textScale: 3,
                size: const Size(320, 568));
            await tester.scrollUntilVisible(
              find.byKey(
                  const Key('catalogModuleCard_core.fibonacci_complex_julia')),
              200,
              scrollable: find.byWidgetPredicate((widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down),
            );
            await tester.pumpAndSettle();
            expect(
                find.byKey(const Key('fibonacciComplexLegend')), findsNothing);
            final details = find.byKey(
                const Key('catalogMathDetails_core.fibonacci_complex_julia'));
            await tester.ensureVisible(details);
            await tester.pumpAndSettle();
            await tester.tap(details);
            await tester.pumpAndSettle();
          },
          reason: 'Fibonacci caption and full details at narrow 3x text',
        );
        expect(find.byKey(const Key('fibonacciComplexLegend')), findsOneWidget);
      });
    }

    for (final highContrast in [false, true]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('filter header accounts for large-target density contrast=$highContrast scale=$scale',
            (tester) async {
          final theme = (highContrast ? AppTheme.highContrast : AppTheme.dark)
              .copyWith(visualDensity: const VisualDensity(horizontal: 4, vertical: 4));
          await expectNoOverflow(
            () => _pumpCatalog(tester, size: const Size(320, 780),
                textScale: scale, theme: theme),
            reason: 'The search prefix icon grows with the app large-target theme',
          );
          final header = tester.renderObject<RenderSliver>(
              find.byKey(const Key('catalogPinnedFilterBar')));
          final search = tester.getSize(find.byKey(const Key('catalogSearchField')));
          expect(search.height, greaterThanOrEqualTo(64));
          expect(header.geometry!.maxPaintExtent, greaterThanOrEqualTo(search.height + 112));
        });
      }
    }

    for (final size in const [Size(914, 411), Size(360, 780), Size(914, 500)]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('filter header scroll behavior on $size at ${scale}x',
            (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          await _pumpCatalog(tester, size: size, textScale: scale);
          final header = tester.renderObject<RenderSliver>(
              find.byKey(const Key('catalogPinnedFilterBar')));
          final scroll = find.byType(CustomScrollView);
          expect(header.geometry!.paintExtent, greaterThan(0));

          await tester.drag(scroll, const Offset(0, -600));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          if (size == const Size(914, 411) || size == const Size(360, 780)) {
            expect(header.geometry!.paintExtent, 0);
            await tester.drag(scroll, const Offset(0, 60));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
            expect(
                header.geometry!.paintExtent, header.geometry!.maxPaintExtent);
          } else {
            expect(
                header.geometry!.paintExtent, header.geometry!.maxPaintExtent);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('portrait search stays reachable while focused or filtered',
        (tester) async {
      const size = Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await _pumpCatalog(tester, size: size);
      final field = find.byKey(const Key('catalogSearchField'));
      final scroll = find.byType(CustomScrollView);
      final focus = tester.widget<TextField>(field).focusNode!;

      Future<void> scrollResults() async {
        await tester.drag(scroll, const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(tester.widget<CustomScrollView>(scroll).controller!.offset,
            greaterThan(0));
        expect(field.hitTestable(), findsOneWidget);
      }

      await tester.tap(field);
      await tester.pumpAndSettle();
      await scrollResults();
      expect(focus.hasFocus, isTrue);

      await tester.enterText(field, 'Julia');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await scrollResults();
      expect(focus.hasFocus, isTrue);

      focus.unfocus();
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isFalse);
      await scrollResults();
      expect(tester.widget<TextField>(field).controller!.text, 'Julia');

      await tester.tap(find.byKey(const ValueKey('clear')));
      await tester.pumpAndSettle();
      await tester.drag(scroll, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(field.hitTestable(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final (locale, initialName, selectedName, hint) in const [
      (
        Locale('en'),
        'Dimension filter: All dimensions',
        'Dimension filter: 3D',
        'Opens a menu'
      ),
      (
        Locale('es'),
        'Filtro de dimensión: Todas las dimensiones',
        'Filtro de dimensión: 3D',
        'Abre un menú'
      ),
    ]) {
      testWidgets(
          'dimension menu announces the filter (${locale.languageCode})',
          (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await _pumpCatalog(tester, locale: locale);
          final menu = find.byKey(const Key('catalogDimensionMenu'));

          void expectMenuName(String name) {
            final data = tester.semantics.find(menu).getSemanticsData();
            expect(data.label, name);
            expect(data.hint, hint);
            expect(data.tooltip, isEmpty,
                reason: 'Do not announce the name twice');
            expect(data.flagsCollection.isButton, isTrue);
            expect(data.hasAction(SemanticsAction.tap), isTrue);
            final tooltip =
                find.descendant(of: menu, matching: find.byType(Tooltip));
            expect(tester.widget<Tooltip>(tooltip).message, name);
          }

          expectMenuName(initialName);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('catalogDimensionChip_3d')));
          await tester.pumpAndSettle();
          expectMenuName(selectedName);
        } finally {
          handle.dispose();
        }
      });
    }

    testWidgets('phone filter bar leaves room for the artwork', (tester) async {
      await _pumpCatalog(tester, size: const Size(360, 780));
      final header = tester.renderObject<RenderSliver>(
          find.byKey(const Key('catalogPinnedFilterBar')));
      expect(header.geometry!.maxPaintExtent, lessThanOrEqualTo(168));
      final search =
          tester.getSize(find.byKey(const Key('catalogSearchField')));
      expect(search.height, greaterThanOrEqualTo(48));
    });

    for (final locale in const [Locale('en'), Locale('es')]) {
      for (final scale in const [1.0, 3.0]) {
        testWidgets(
            'phone dimensions remain reachable (${locale.languageCode}, ${scale}x)',
            (tester) async {
          await expectNoOverflow(() async {
            await _pumpCatalog(tester,
                locale: locale, textScale: scale, size: const Size(320, 568));
            final menu = find.byKey(const Key('catalogDimensionMenu'));
            expect(menu.hitTestable(), findsOneWidget);
            final bounds = tester.getRect(menu);
            expect(bounds.right, lessThanOrEqualTo(304));
            expect(bounds.left, greaterThanOrEqualTo(16));
            expect(bounds.height, greaterThanOrEqualTo(48));
            await tester.tap(menu);
            await tester.pumpAndSettle();
            for (final choice in ['all', '2d', '3d']) {
              expect(find.byKey(Key('catalogDimensionChip_$choice')),
                  findsOneWidget);
            }
            expect(find.byKey(const Key('catalogDimensionChip_kaleidoscope')),
                findsNothing);
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          }, reason: 'dimension control and menu at narrow/large text');
        });
      }
    }

    for (final scale in const [1.0, 2.0]) {
      testWidgets('search viewport stays above the keyboard at ${scale}x',
          (tester) async {
        await expectNoOverflow(() async {
          await _pumpCatalog(tester,
              textScale: scale, size: const Size(360, 780), keyboardInset: 260);
          final field = find.byKey(const Key('catalogSearchField'));
          await tester.tap(field);
          await tester.enterText(field, 'Mandelbrot');
          await tester.pumpAndSettle();
          final viewport = tester.getRect(find.byType(CustomScrollView));
          expect(viewport.bottom, lessThanOrEqualTo(520));
          expect(tester.getRect(field).bottom, lessThan(viewport.bottom));
          expect(
              tester.widget<TextField>(field).controller!.text, 'Mandelbrot');
        }, reason: 'search and its scroll viewport must clear the IME');
      });
    }

    testWidgets(
        'family rail preserves the full label instead of ellipsizing it',
        (tester) async {
      await _pumpCatalog(tester, size: const Size(320, 568));
      final label = find.descendant(
        of: find.byKey(
            const Key('catalogCategoryChip_ifs_and_geometric_constructions')),
        matching: find.byType(Text),
      );
      expect(label, findsOneWidget);
      expect(tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse);
    });

    for (final (language, qualification) in [
      ('en', 'Unverified identity'),
      ('es', 'Identidad no verificada'),
    ]) {
      testWidgets(
          'grid captions are compact without hiding uncertainty ($language)',
          (tester) async {
        await _pumpCatalog(tester,
            query: 'Anti-Buddhabrot',
            size: const Size(360, 780),
            locale: Locale(language));
        final caption =
            find.byKey(const Key('catalogCaption_core.anti_buddhabrot'));
        expect(caption, findsOneWidget);
        expect(tester.getSize(caption).height, lessThanOrEqualTo(88));
        final l10n = lookupAppLocalizations(Locale(language));
        expect(
            find.descendant(of: caption, matching: find.text(l10n.dimension2d)),
            findsOneWidget);
        expect(find.textContaining(qualification), findsNothing);
        expect(find.textContaining('this renderer has not been mathematically'),
            findsNothing);
        final details =
            find.byKey(const Key('catalogMathDetails_core.anti_buddhabrot'));
        await tester.ensureVisible(details);
        await tester.pumpAndSettle();
        await tester.tap(details);
        await tester.pumpAndSettle();
        expect(
            find.descendant(
                of: find.byType(BottomSheet),
                matching: find.textContaining(qualification)),
            findsOneWidget);
        if (language == 'en') {
          expect(
              find.textContaining('this renderer has not been mathematically'),
              findsOneWidget);
          expect(find.text('Approximate preview; reduced quality'),
              findsOneWidget);
        }
        expect(tester.getSize(find.byType(BottomSheet)).height, lessThan(390));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(details, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('formula details show the catalog ID last', (tester) async {
      await _pumpCatalog(tester, query: 'Mandelbrot');
      final details =
          find.byKey(const Key('catalogMathDetails_core.mandelbrot'));
      await tester.ensureVisible(details);
      await tester.pumpAndSettle();
      await tester.tap(details);
      await tester.pumpAndSettle();

      final sheet = find.byType(BottomSheet);
      final l10n = AppLocalizations.of(tester.element(sheet))!;
      final formula = find.descendant(
        of: sheet,
        matching: find.text('z(n+1) = z(n)^2 + c; z(0) = 0'),
      );
      final qualification = find.descendant(
        of: sheet,
        matching: find.textContaining('Source-reviewed recurrence'),
      );
      final preview = find.text(l10n.catalogApproximatePreview);
      final id = find.text('core.mandelbrot');

      expect(formula, findsOneWidget);
      expect(qualification, findsOneWidget);
      expect(preview, findsOneWidget);
      expect(id, findsOneWidget);
      expect(
          tester.getTopLeft(id).dy, greaterThan(tester.getTopLeft(preview).dy));
      expect(tester.getTopLeft(preview).dy,
          greaterThan(tester.getTopLeft(qualification).dy));
    });

    testWidgets(
        'open formula details update the preview warning on locale change',
        (tester) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.localesTestValue = [const Locale('en')];
      addTearDown(dispatcher.clearLocalesTestValue);
      await _pumpCatalog(tester, locale: null, query: 'Anti-Buddhabrot');

      final details =
          find.byKey(const Key('catalogMathDetails_core.anti_buddhabrot'));
      await tester.ensureVisible(details);
      await tester.pumpAndSettle();
      await tester.tap(details);
      await tester.pumpAndSettle();

      expect(find.text('Approximate preview; reduced quality'), findsOneWidget);
      dispatcher.localesTestValue = [const Locale('es')];
      await tester.pumpAndSettle();
      expect(find.text('Vista previa aproximada; calidad reducida'),
          findsOneWidget);
    });

    testWidgets('card labels localize', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCatalog(tester, locale: const Locale('es'));
      final names = operableControlNames(semanticsRoot(tester));

      // Built inline in English before, so every one of the 430 cards announced
      // in English while the section headers around them localized correctly.
      expect(
        names.where((n) => n.startsWith('Fractal ')),
        isNotEmpty,
        reason: 'no Spanish card label found',
      );
      expect(
        names.where((n) => n.contains(' fractal, ')),
        isEmpty,
        reason: 'a card label is still English',
      );
      expect(
        names.where((n) => n.contains(' presets.')),
        isEmpty,
        reason: 'the inline English label is still in use',
      );
      // The platform appends its own activation instruction for a button, so
      // the label must not carry one of its own.
      expect(
        names.where(
            (n) => n.contains('Double tap') || n.contains('Toca dos veces')),
        isEmpty,
        reason: 'a label still spells out the activation gesture',
      );
      handle.dispose();
    });
  });
}
