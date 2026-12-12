import 'dart:io';

import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';

bool _isDiagnosticModule(String id, String shaderAsset) {
  return id.startsWith('test_') ||
      id == 'gpu_gradient' ||
      id == 'gpu_sampler_diag' ||
      shaderAsset.startsWith('shaders/diagnostic/');
}

void main() {
  group('Curated catalog goal guardrails', () {
    test('live registry keeps the current shader-backed renderable floor', () {
      final registry = ModuleRegistry();
      final catalog = CatalogRepository.fromRegistry(registry);

      var nonDiagnostic = 0;
      var shaderBacked = 0;
      var canvasModules = 0;
      final missingShaders = <String>[];

      const canvasRenderers = {
        'langton_ant': 'lib/features/viewer/langton_ant_view.dart',
        'epicycles': 'lib/features/viewer/epicycles_view.dart',
        'tesseract': 'lib/features/viewer/tesseract_view.dart',
        'feedback_loop':
            'lib/features/renderer/widgets/renderer/feedback_loop_view.dart',
      };
      for (final entry in catalog.entries) {
        final module = entry.module;
        if (_isDiagnosticModule(module.id, module.shaderAsset)) continue;
        nonDiagnostic++;

        final canvasPath = canvasRenderers[module.id];
        if (canvasPath != null) {
          expect(module.shaderAsset, isEmpty);
          expect(File(canvasPath).existsSync(), isTrue);
          canvasModules++;
        } else if (File(module.shaderAsset).existsSync()) {
          shaderBacked++;
        } else {
          missingShaders.add('${module.id}|${module.shaderAsset}');
        }
      }

      expect(missingShaders, isEmpty);
      expect(canvasModules, canvasRenderers.length);
      expect(shaderBacked + canvasModules, nonDiagnostic);
      expect(shaderBacked, greaterThanOrEqualTo(890));
    });
  });
}
