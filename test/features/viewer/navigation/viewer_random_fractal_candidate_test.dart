import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_family.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_test/flutter_test.dart';

FractalModule _module({
  required String id,
  String? shaderAsset,
}) {
  return FractalModule(
    id: id,
    displayName: (_) => id,
    dimension: FractalDimension.twoD,
    shaderAsset: shaderAsset ?? 'shaders/$id.frag',
    parameters: const [],
    defaultPreset: FractalPreset(
      id: '$id-default',
      moduleId: id,
      name: 'Default',
      params: const {},
      view: FractalViewState.initial(),
      createdAt: DateTime(2026),
      isBuiltIn: true,
    ),
    builtInPresets: const [],
    setUniforms: (_, __, ___, ____) {},
  );
}

void main() {
  group('ViewerRandomFractalCandidate', () {
    test('excludes the currently selected module by exact id', () {
      final decision = ViewerRandomFractalCandidate.fromModule(
        _module(id: 'mandelbrot'),
        currentModuleId: 'mandelbrot',
      );

      expect(decision.moduleId, 'mandelbrot');
      expect(decision.reason, ViewerRandomFractalCandidateReason.currentModule);
      expect(decision.isEligible, isFalse);
    });

    test('skips the flat default of Half Mix 2+3 but keeps Julia', () {
      final registry = ModuleRegistry();
      final flat = ViewerRandomFractalCandidate.fromModule(
        registry.byId('mix_half_2_3'),
        currentModuleId: 'mandelbrot',
      );
      final varied = ViewerRandomFractalCandidate.fromModule(
        registry.byId('julia'),
        currentModuleId: 'mandelbrot',
      );

      expect(flat.isEligible, isFalse);
      expect(flat.reason, ViewerRandomFractalCandidateReason.flatDefaultFrame);
      expect(varied.isEligible, isTrue);
      expect(varied.reason, ViewerRandomFractalCandidateReason.eligible);
    });

    test('keeps real catalog ids containing diag eligible', () {
      final decision = ViewerRandomFractalCandidate.fromModule(
        _module(id: 'farey_diagram'),
        currentModuleId: 'mandelbrot',
      );

      expect(decision.reason, ViewerRandomFractalCandidateReason.eligible);
      expect(decision.isEligible, isTrue);
    });

    test('excludes performance fractals from core random navigation', () {
      final decision = ViewerRandomFractalCandidate.fromModule(
        _module(id: 'pulse_feedback'),
        currentModuleId: 'mandelbrot',
        family: CatalogFamily.performance,
      );

      expect(decision.moduleId, 'pulse_feedback');
      expect(decision.reason,
          ViewerRandomFractalCandidateReason.performanceFractal);
      expect(decision.isEligible, isFalse);
    });

    test('only picks modules shown in Explore', () {
      final registry = ModuleRegistry();
      final exploreIds = CatalogRepository.fromFamilies(
        coreModules: registry.modules,
      ).exploreEntries.map((entry) => entry.module.id).toSet();
      final candidateIds = viewerRandomFractalCandidates(
        registry,
        currentModuleId: 'mandelbrot',
      ).map((module) => module.id).toSet();

      expect(candidateIds.difference(exploreIds), isEmpty);
      expect(candidateIds, isNot(contains('f1143_anti_buddhabrot')));
      const excludedDefaults = {'mix_half_2_3', 'barnsley_fern'};
      expect(exploreIds, containsAll(excludedDefaults));
      expect(candidateIds.intersection(excludedDefaults), isEmpty);
      expect(candidateIds, containsAll(['langton_ant', 'number_wall']));
    });

    test('uses catalog categories for the chooser and candidate filter', () {
      final registry = ModuleRegistry();
      const category = 'Procedural and artistic systems';
      expect(viewerRandomCategories(registry), contains(category));

      final candidates = viewerRandomFractalCandidates(
        registry,
        currentModuleId: 'mandelbrot',
        allowedCategories: {category},
      );
      expect(candidates.map((module) => module.id),
          contains('kaleidoscope_geometric'));
    });

    test('excludes debug diagnostic modules from random navigation', () {
      final decisions = [
        ViewerRandomFractalCandidate.fromModule(
          _module(
            id: 'test_minimal',
            shaderAsset: 'shaders/diagnostic/test_minimal.frag',
          ),
          currentModuleId: 'mandelbrot',
        ),
        ViewerRandomFractalCandidate.fromModule(
          _module(id: 'gpu_gradient'),
          currentModuleId: 'mandelbrot',
        ),
        ViewerRandomFractalCandidate.fromModule(
          _module(id: 'gpu_sampler_diag'),
          currentModuleId: 'mandelbrot',
        ),
      ];

      expect(
        decisions.map((decision) => decision.reason),
        everyElement(ViewerRandomFractalCandidateReason.diagnosticModule),
      );
      expect(decisions.map((decision) => decision.isEligible),
          everyElement(isFalse));
    });
  });
}
