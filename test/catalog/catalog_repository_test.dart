import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CatalogRepository', () {
    test('creates stable prefixed IDs from module registry', () {
      final registry = ModuleRegistry();
      final repo = CatalogRepository.fromRegistry(registry);

      expect(repo.entries, isNotEmpty);
      expect(repo.entries.length, registry.modules.length);
      expect(repo.entries.first.catalogId, startsWith('core.'));
      expect(repo.byCatalogId('core.mandelbrot').module.id, 'mandelbrot');
      expect(
          repo.allIds(), registry.modules.map((m) => 'core.${m.id}').toSet());
    });

    test('hides only the legacy Anti-Buddhabrot copy from Explore', () {
      final repo = CatalogRepository.fromRegistry(ModuleRegistry());
      final l10n = lookupAppLocalizations(const Locale('en'));
      final matching = repo.exploreEntries.where((entry) =>
          entry.module.shaderAsset.endsWith('anti_buddhabrot_gpu.frag') &&
          entry.module.displayName(l10n) == 'Anti-Buddhabrot');

      expect(
          matching.map((entry) => entry.catalogId), ['core.anti_buddhabrot']);
      expect(repo.byCatalogId('core.f1143_anti_buddhabrot').module.id,
          'f1143_anti_buddhabrot');
    });

    test('catalog IDs are unique', () {
      final registry = ModuleRegistry();
      final repo = CatalogRepository.fromRegistry(registry);

      expect(repo.allIds().length, repo.entries.length);
    });

    test('classifies representative modules by mathematical family', () {
      final repo = CatalogRepository.fromRegistry(ModuleRegistry());

      expect(repo.byCatalogId('core.aizawa').category,
          'Maps, flows and attractors');
      expect(repo.byCatalogId('core.sandpile').category,
          'Cellular automata and growth');
      expect(repo.byCatalogId('core.3d_fractal').category, 'Complex dynamics');
      expect(
        repo.byCatalogId('core.3d_fractal').module.displayName(
              lookupAppLocalizations(const Locale('en')),
            ),
        'Radial Cubic Map',
      );
    });

    test('keeps intended 3D runtime modules for implemented 3D catalog ids',
        () {
      final registry = ModuleRegistry();
      final repo = CatalogRepository.fromRegistry(registry);

      expect(
        repo.byCatalogId('core.quaternion_julia_3d').module.dimension,
        FractalDimension.threeD,
      );
      expect(
        repo.byCatalogId('core.dual_quaternion_julia').module.dimension,
        FractalDimension.threeD,
      );
      expect(
        repo.byCatalogId('core.mandelbox_shape_inversion').module.dimension,
        FractalDimension.threeD,
      );
    });
  });
}
