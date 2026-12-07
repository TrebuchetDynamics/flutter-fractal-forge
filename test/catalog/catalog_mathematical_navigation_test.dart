import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/modules/fractal_mathematics.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_entry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_filter.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';
import 'package:flutter_fractals/features/catalog/fractal_catalog_screen.dart';
import 'package:flutter_fractals/l10n/app_localizations_en.dart';
import 'package:flutter_fractals/shared/widgets/fractal_math_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/viewer_test_app.dart';

class _SubsetRegistry extends ModuleRegistry {
  _SubsetRegistry(this._modules);
  final List<FractalModule> _modules;
  @override
  List<FractalModule> get modules => _modules;
}

void main() {
  final registry = ModuleRegistry();
  final julias = registry.modules
      .where((module) =>
          FractalMathematics.forModule(module).groupId == 'quadratic-julia')
      .take(2)
      .toList();

  final original = julias.first;
  final unreviewed = FractalModule(
    id: 'unreviewed_julia_renderer',
    displayName: (_) => 'Unreviewed sibling',
    dimension: original.dimension,
    shaderAsset: original.shaderAsset,
    parameters: original.parameters,
    defaultPreset: original.defaultPreset,
    builtInPresets: original.builtInPresets,
    setUniforms: original.setUniforms,
  );
  final modules = [...julias, unreviewed];
  const familyTitle = 'Complex dynamics';
  final variantTitle =
      '$familyTitle · ${FractalMathematics.forModule(original).relationship}';

  test('search includes reviewed mathematical facets and formula', () {
    final entries = [
      for (final module in [julias.first, registry.byId('mandelbrot')])
        CatalogEntry(
            catalogId: 'core.${module.id}',
            module: module,
            category: 'Complex dynamics'),
    ];
    for (final query in ['complex dynamical', 'z(0) = pixel']) {
      final result = CatalogFilter.apply(
          entries: entries,
          criteria: CatalogFilterCriteria(query: query),
          l10n: AppLocalizationsEn());
      expect(result.filteredEntries.map((entry) => entry.catalogId),
          ['core.${julias.first.id}']);
    }
  });

  testWidgets('only verified recurrence members share a variant section',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final subset = _SubsetRegistry(modules);
    SharedPreferences.setMockInitialValues({
      'catalog_view_mode': CatalogViewMode.list.index,
      'catalog_browse_collection': '@favorites',
      'catalog_favorite_ids':
          modules.map((module) => 'core.${module.id}').toList(),
    });
    final controller = FractalController(subset);
    addTearDown(controller.dispose);
    await tester.pumpWidget(await viewerTestApp(
      controller: controller,
      home: const Scaffold(body: FractalCatalogScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalogSectionHeader_complex_dynamics')),
        findsOneWidget);
    expect(find.text(variantTitle), findsOneWidget);
    for (final module in modules) {
      expect(find.byKey(Key('catalogModuleCard_core.${module.id}')),
          findsOneWidget);
    }
    final summary =
        tester.widgetList<FractalMathSummary>(find.byType(FractalMathSummary));
    expect(summary, hasLength(3));
    expect(summary.every((widget) => widget.category == 'Complex dynamics'),
        isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final mode in [CatalogViewMode.grid, CatalogViewMode.miniatures]) {
    testWidgets('${mode.name} puts Julia variants in the same family section',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'catalog_view_mode': mode.index,
        'catalog_browse_category': familyTitle,
      });
      final controller = FractalController(_SubsetRegistry(modules));
      addTearDown(controller.dispose);
      await tester.pumpWidget(await viewerTestApp(
        controller: controller,
        home: const Scaffold(body: FractalCatalogScreen()),
      ));
      await tester.pumpAndSettle();

      expect(_sectionLabels(tester), ['Complex dynamics section, 3 fractals']);
      expect(
        find.descendant(
          of: find.byKey(const Key('catalogSectionHeader_complex_dynamics')),
          matching: find.text(familyTitle),
        ),
        findsOneWidget,
      );
      final familyGrid =
          find.byKey(const Key('catalogSectionGrid_complex_dynamics_0'));
      final l10n = AppLocalizationsEn();
      final sorted = [...modules]
        ..sort((a, b) => a.displayName(l10n).compareTo(b.displayName(l10n)));
      expect(
          _cardKeysIn(familyGrid)
              .evaluate()
              .map((element) => element.widget.key),
          [
            for (final module in sorted)
              Key('catalogModuleCard_core.${module.id}')
          ]);

      if (mode == CatalogViewMode.grid) {
        await tester.tap(find.byKey(const Key('catalogViewToggleButton')));
        await tester.pumpAndSettle();
        expect(find.text(variantTitle), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('spiral search ranks grid families by their best match',
      (tester) async {
    // Keep all the search result sections within the sliver viewport.
    await tester.binding.setSurfaceSize(const Size(1000, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({
      'catalog_browse_query': 'spiral',
    });
    final controller = FractalController(registry);
    addTearDown(controller.dispose);
    await tester.pumpWidget(await viewerTestApp(
      controller: controller,
      home: const Scaffold(body: FractalCatalogScreen()),
    ));
    await tester.pumpAndSettle();

    final l10n = AppLocalizationsEn();
    final matches = CatalogFilter.apply(
      entries: CatalogRepository.fromRegistry(registry).exploreEntries,
      criteria: const CatalogFilterCriteria(query: 'spiral'),
      l10n: l10n,
    ).filteredEntries;
    final counts = CatalogFilter.countCategories(matches);
    expect(counts.length, greaterThan(1));
    final headers = _sectionLabels(tester);
    expect(
        headers,
        unorderedEquals([
          for (final family in counts.entries)
            l10n.semanticSectionHeader(family.key, family.value),
        ]));
    final bestMatch = matches.first;
    expect(
        headers.first,
        l10n.semanticSectionHeader(
            bestMatch.category, counts[bestMatch.category]!));
    final firstGrid = _keysStartingWith('catalogSectionGrid_').first;
    expect(_cardKeysIn(firstGrid).first.evaluate().single.widget.key,
        Key('catalogModuleCard_${bestMatch.catalogId}'));
    expect(tester.takeException(), isNull);
  });
}

List<String?> _sectionLabels(WidgetTester tester) => tester
    .widgetList<Semantics>(find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.header == true))
    .map((header) => header.properties.label)
    .toList();

Finder _cardKeysIn(Finder section) => find.descendant(
      of: section,
      matching: _keysStartingWith('catalogModuleCard_'),
    );

Finder _keysStartingWith(String prefix) => find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> && key.value.startsWith(prefix);
    });
