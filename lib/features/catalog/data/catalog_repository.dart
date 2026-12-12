import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/core/modules/burning_ship_degrees.dart';
import 'package:flutter_fractals/core/modules/builders/escape_time/catalog.dart';
import 'package:flutter_fractals/core/modules/builders/raymarched_3d/catalog.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/fractal_mathematics.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_entry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_family.dart';
import 'package:flutter_fractals/features/catalog/data/performance_fractal_catalog.dart';

/// Catalog data source for the Explore screen.
///
/// Phase 1: derives entries from currently implemented modules while assigning
/// stable catalog IDs. This keeps IDs future-proof for PRD-200 ingest.
class CatalogRepository {
  final List<CatalogEntry> entries;

  const CatalogRepository({required this.entries});

  /// Hide legacy copies from Explore without removing their saved identities.
  Iterable<CatalogEntry> get exploreEntries => entries.where((entry) =>
      !burningShipDegrees.containsKey(entry.module.id) &&
      entry.catalogId != 'core.f1143_anti_buddhabrot');

  factory CatalogRepository.fromRegistry(ModuleRegistry registry) {
    return CatalogRepository.fromFamilies(
      coreModules: registry.modules,
      performanceModules: PerformanceFractalCatalog.buildModules(),
    );
  }

  static final _categoriesById = {
    for (final config in escapeTimeCatalog) config.id: config.category,
    for (final config in raymarched3DCatalog) config.id: config.category,
    'hydrogen_orbital': 'Scientific Visualization',
    'epicycles': 'Spectral Fractals',
    'tesseract': 'Scientific Visualization',
    'feedback_loop': 'Procedural and artistic systems',
    // Phoenix is a custom module with no catalog config.
    'phoenix': 'Escape-Time',
    'number_wall': 'Number Walls',
  };

  factory CatalogRepository.fromFamilies({
    required Iterable<FractalModule> coreModules,
    Iterable<FractalModule> performanceModules = const [],
  }) {
    final performanceIds =
        performanceModules.map((module) => module.id).toSet();
    final entries = <CatalogEntry>[
      for (final module in coreModules)
        if (!performanceIds.contains(module.id))
          entryForModule(module, family: CatalogFamily.core),
      for (final module in performanceModules)
        entryForModule(module, family: CatalogFamily.performance),
    ];

    return CatalogRepository(entries: List.unmodifiable(entries));
  }

  /// Derives the catalog ID and category for a single runtime module.
  static CatalogEntry entryForModule(
    FractalModule module, {
    required CatalogFamily family,
  }) {
    return CatalogEntry(
      // Stable prefix to decouple future module refactors from IDs.
      catalogId: family.catalogIdFor(module),
      module: module,
      category: family.forcedCategory ??
          (module.id == 'number_wall'
              ? 'Number Walls'
              : FractalMathematics.forModule(module,
                      category: _categoriesById[module.id])
                  .family),
      family: family,
    );
  }

  CatalogEntry byCatalogId(String catalogId) {
    return entries.firstWhere((entry) => entry.catalogId == catalogId);
  }

  @visibleForTesting
  Set<String> allIds() => entries.map((e) => e.catalogId).toSet();
}
