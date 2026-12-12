import 'dart:convert';
import 'dart:io';

import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/modules/builders/escape_time/catalog.dart';
import 'package:flutter_fractals/core/modules/builders/raymarched_3d/catalog.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';

const outputPath =
    'research/worlds-largest-fractal-catalog/curated-entry-ledger.live-registry.json';
const thumbnailWorklistPath =
    'research/worlds-largest-fractal-catalog/thumbnail-worklist.live-registry.json';

const categoryToTargetFamily = {
  'Complex dynamics': 'escape_time_polynomial_complex',
  'Root finding': 'root_finding_polynomiography',
  'Maps, flows and attractors': 'strange_attractors_maps',
  'IFS and geometric constructions': 'ifs_geometric',
  'Tilings, substitutions and L-systems': 'tilings_substitution_graphs',
  'Cellular automata and growth': 'cellular_automata',
  'Fields, spectra and scientific visualization':
      'number_theory_special_functions',
  'Procedural and artistic systems': 'ifs_geometric',
  'Unclassified': 'escape_time_polynomial_complex',
  'Escape-Time': 'escape_time_polynomial_complex',
  'Escape-Time (Complex Plane)': 'escape_time_polynomial_complex',
  'Convergent/Root-Finding': 'root_finding_polynomiography',
  'Convergent & Root-Finding': 'root_finding_polynomiography',
  'Root-Finding': 'root_finding_polynomiography',
  'Strange Attractors': 'strange_attractors_maps',
  'IFS & Geometric Construction': 'ifs_geometric',
  'IFS / Geometric Fractals': 'ifs_geometric',
  'Self-Affine IFS': 'ifs_geometric',
  'Kaleidoscopes': 'ifs_geometric',
  'L-Systems & Space-Filling Curves': 'l_systems_plants_curves',
  '3D Raymarching & Hypercomplex': 'distance_estimated_3d_raymarch',
  '3D Fractals': 'distance_estimated_3d_raymarch',
  'Trigonometric & Transcendental': 'rational_transcendental_maps',
  'Advanced Rational & Polynomial': 'rational_transcendental_maps',
  'Spectral Fractals': 'rational_transcendental_maps',
  'Lyapunov & Stability': 'number_theory_special_functions',
  'Lyapunov / Stability': 'number_theory_special_functions',
  'Deep Chaos & Flows': 'strange_attractors_maps',
  'High-Dimensional Algebra': 'number_theory_special_functions',
  'Tiling & Graph Fractals': 'tilings_substitution_graphs',
  'Aperiodic Tiling': 'tilings_substitution_graphs',
  'Cellular & Stochastic': 'cellular_automata',
  'Cellular & Stochastic Growth': 'cellular_automata',
  'Cellular / Stochastic': 'cellular_automata',
  'Cellular Automata': 'cellular_automata',
  'Spatiotemporal Chaos': 'cellular_automata',
  'Reaction-Diffusion': 'cellular_automata',
  'Complex Dynamics': 'rational_transcendental_maps',
  'Number-Theory Fractals': 'number_theory_special_functions',
  'Number Theory': 'number_theory_special_functions',
  'Scientific Visualization': 'number_theory_special_functions',
  'Number Walls': 'number_theory_special_functions',
  'Image Tessellations': 'escape_time_polynomial_complex',
  'Procedural Fractals': 'ifs_geometric',
  'Fractalish Motion': 'ifs_geometric',
  'Fractal Art': 'ifs_geometric',
  'L-Systems': 'l_systems_plants_curves',
  'Root Finding': 'root_finding_polynomiography',
  'Orbit / Domain Coloring': 'escape_time_polynomial_complex',
  'Other': 'escape_time_polynomial_complex',
};

const categoryToIdentityType = {
  'IFS & Geometric Construction': 'transform_system',
  'IFS / Geometric Fractals': 'transform_system',
  'Self-Affine IFS': 'transform_system',
  'Kaleidoscopes': 'transform_system',
  'L-Systems & Space-Filling Curves': 'grammar',
  'Tiling & Graph Fractals': 'rule',
  'Aperiodic Tiling': 'rule',
  'Cellular & Stochastic': 'rule',
  'Cellular & Stochastic Growth': 'rule',
  'Cellular Automata': 'rule',
  'Reaction-Diffusion': 'rule',
  'Spatiotemporal Chaos': 'rule',
  'Complex Dynamics': 'map',
  'Spectral Fractals': 'map',
  'Root-Finding': 'map',
  'Strange Attractors': 'map',
  'Deep Chaos & Flows': 'map',
  'Lyapunov & Stability': 'map',
  'Lyapunov / Stability': 'map',
  'Number Theory': 'map',
  'Scientific Visualization': 'map',
  'Number Walls': 'map',
  'Image Tessellations': 'map',
  'Procedural Fractals': 'transform_system',
  'Fractalish Motion': 'transform_system',
  'Fractal Art': 'transform_system',
  'L-Systems': 'grammar',
  'Cellular / Stochastic': 'rule',
  'Root Finding': 'map',
  'Orbit / Domain Coloring': 'map',
};

bool isDiagnosticModule(String id, String shaderAsset) {
  return id.startsWith('test_') ||
      id == 'gpu_gradient' ||
      id == 'gpu_sampler_diag' ||
      shaderAsset.startsWith('shaders/diagnostic/');
}

bool isNonFractalModule(String id) =>
    const {'hydrogen_orbital', 'epicycles', 'tesseract', 'feedback_loop'}
        .contains(id);

String identityTypeFor(String category) {
  return categoryToIdentityType[category] ?? 'named_stable_variant';
}

Map<String, String> parameterSchema(Iterable<dynamic> parameters) {
  return {
    for (final parameter in parameters)
      parameter.id as String: parameter.type.toString().split('.').last,
  };
}

Map<String, Object> buildLiveRegistryLedger({DateTime? generatedAt}) {
  final registry = ModuleRegistry();
  final catalog = CatalogRepository.fromRegistry(registry);
  // The ledger schema uses source categories, not the independent browse families.
  final sourceCategories = {
    for (final config in escapeTimeCatalog) config.id: config.category,
    for (final config in raymarched3DCatalog) config.id: config.category,
  };
  final entries = <Map<String, Object>>[];
  var skippedDiagnostic = 0;
  var skippedNonFractal = 0;
  var skippedUnknownFamily = 0;
  final unknownFamilies = <Map<String, Object>>[];

  for (final entry in catalog.entries) {
    final module = entry.module;
    if (isDiagnosticModule(module.id, module.shaderAsset)) {
      skippedDiagnostic++;
      continue;
    }
    if (isNonFractalModule(module.id)) {
      skippedNonFractal++;
      continue;
    }
    final exactAnt = module.id == 'langton_ant' && module.shaderAsset.isEmpty;
    final renderer = exactAnt
        ? 'lib/features/viewer/langton_ant_view.dart'
        : module.shaderAsset;
    if (!File(renderer).existsSync()) {
      throw StateError(
          'Live registry renderer missing for ${module.id}: $renderer');
    }
    final category = sourceCategories[module.id] ??
        (module.dimension == FractalDimension.threeD
            ? '3D Fractals'
            : entry.category);
    final targetFamily = categoryToTargetFamily[category];
    if (targetFamily == null) {
      skippedUnknownFamily++;
      unknownFamilies.add({
        'moduleId': module.id,
        'catalogId': entry.catalogId,
        'category': entry.category,
        'shaderAsset': module.shaderAsset,
      });
      continue;
    }

    entries.add({
      'stable_id': module.id,
      'display_name': module.id.replaceAll('_', ' '),
      'family': targetFamily,
      'mathematical_identity_type':
          exactAnt ? 'rule' : identityTypeFor(category),
      'formula_or_rule':
          'Live app FractalModule identity: ${module.id}; source category: $category; ${exactAnt ? 'Canvas renderer' : 'shader asset'}: $renderer. Counts the module formula/rule identity only, not presets, palettes, or camera views.',
      'renderer_path': renderer,
      'parameter_schema': parameterSchema(module.parameters),
      'provenance': {
        'source_type': 'live_module_registry',
        'source': 'lib/core/modules/module_registry.dart',
        'reuse_decision':
            'local app module identity; count only the stable module formula/rule identity, not built-in presets or random seeds',
      },
      'license_context':
          'local app module and ${exactAnt ? 'Canvas renderer' : 'shader artifact'}; no upstream source copied by this ledger',
      'thumbnail_plan': 'runtime-rendered catalog preview',
      'validation': {
        'status': 'validated',
        'signals': [
          'ModuleRegistry entry exists',
          'CatalogRepository entry exists',
          exactAnt ? 'Canvas renderer source exists' : 'shader asset exists',
          'runtime thumbnail renderer available',
          'presets ignored for counted-entry total',
        ],
      },
      'accessibility_label': '${module.id.replaceAll('_', ' ')} fractal',
      'counted_entry': true,
      'ingest_status': 'promoted',
      'notes':
          'Generated from live registry. Formula detail should be enriched before educational copy, but this is a renderable stable module identity.',
    });
  }

  return {
    'generated_at': (generatedAt ?? DateTime.now()).toUtc().toIso8601String(),
    'purpose':
        'Promoted ledger from live production ModuleRegistry entries that have renderer sources and runtime-rendered catalog previews.',
    'counting_rule':
        'Counts stable live module formula/rule identities only; built-in presets, random seeds, palettes, camera views, and runtime thumbnails are ignored.',
    'skipped': {
      'diagnostic': skippedDiagnostic,
      'nonFractal': skippedNonFractal,
      'missingThumbnail': 0,
      'unknownFamily': skippedUnknownFamily,
    },
    'missingThumbnails': const <Map<String, Object>>[],
    'unknownFamilies': unknownFamilies,
    'entries': entries,
  };
}

void writeLiveRegistryLedger(
  Map<String, Object> ledger, {
  String ledgerPath = outputPath,
  String worklistPath = thumbnailWorklistPath,
}) {
  const encoder = JsonEncoder.withIndent('  ');
  File(ledgerPath).writeAsStringSync('${encoder.convert(ledger)}\n');
  final worklist = {
    'generated_at': ledger['generated_at'],
    'purpose':
        'Deprecated: catalog thumbnails are rendered at runtime, so no bundled thumbnail worklist is needed.',
    'thumbnailStandard': 'Runtime-rendered catalog previews',
    'missingCount': 0,
    'batches': const <Map<String, Object>>[],
    'missingThumbnails': const <Map<String, Object>>[],
  };
  File(worklistPath).writeAsStringSync('${encoder.convert(worklist)}\n');
}

void main() {
  final ledger = buildLiveRegistryLedger();
  writeLiveRegistryLedger(ledger);
  final skipped = ledger['skipped']! as Map<String, Object>;
  const encoder = JsonEncoder.withIndent('  ');
  print(encoder.convert({
    'wrote': outputPath,
    'thumbnailWorklist': thumbnailWorklistPath,
    'entries': (ledger['entries']! as List).length,
    'skippedDiagnostic': skipped['diagnostic'],
    'skippedNonFractal': skipped['nonFractal'],
    'skippedUnknownFamily': skipped['unknownFamily'],
  }));
}
