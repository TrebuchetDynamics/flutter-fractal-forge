import 'dart:convert';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/baseline_inventory.dart';
import 'support/provenance_transition.dart';
import 'support/visual_presentation_evolution.dart';

final _visualStages = readVisualStages();
final _orderedVisualStages = orderedVisualStages(_visualStages);
final _provenanceStages = readProvenanceStages();

Map copy(Map value) => jsonDecode(jsonEncode(value)) as Map;
void seal(Map stage) => stage['candidate_identity'] = visualHash({
      for (final key in [
        'binding_maps',
        'semantic_deltas',
        'compiled_artifacts'
      ])
        key: stage[key],
    });

Map stageFor(String task) {
  if (maintenanceStages
      .any((policy) => !policy.archived && policy.task == task)) {
    return copy(_orderedVisualStages.singleWhere((s) => s['task'] == task));
  }
  final prior = _provenanceStages.last['binding_maps'] as Map;
  final stage = <String, Object?>{
    'schema': 1,
    'task': task,
    'base_revision': '08f3040d990d5df04de6c3f3834ccf30e592235a',
    'binding_maps': {
      for (final name in prior.keys)
        name: {
          'before': copy(prior[name]['after'] as Map),
          'after': copy(prior[name]['after'] as Map),
        },
    },
    'semantic_deltas': <String, Object?>{},
    'compiled_artifacts': [],
  };
  final path = task == visualSurfaceTask
      ? 'lib/core/modules/fractals/mandelbulb_module.dart'
      : task == visualDefaultsTask
          ? 'lib/core/modules/builders/escape_time_catalog/families/core_escape_time_family.dart'
          : 'test/migration/support/provenance_transition.dart';
  (stage['binding_maps'] as Map)['presets']['after'][path] = 'a' * 64;
  seal(stage);
  return stage;
}

Map retained(String name) =>
    jsonDecode(File('migration/baseline/$name.json').readAsStringSync()) as Map;
int indexOf(Map document, String id) => (document['payload']['records'] as List)
    .indexWhere((r) => r['module_id'] == id);

void _expectExactSourceOnlySuccessor(MaintenanceStage policy) {
  final stage = stageFor(policy.task);
  final index =
      _orderedVisualStages.indexWhere((s) => s['task'] == policy.task);
  final prior = _orderedVisualStages[index - 1];
  final maps = stage['binding_maps'] as Map;
  final changed = <String>{};
  for (final entry in maps.entries) {
    final before = entry.value['before'] as Map;
    final after = entry.value['after'] as Map;
    expect(before, prior['binding_maps'][entry.key]['after']);
    expect(before.keys.toSet().difference(after.keys.toSet()),
        policy.removedBindings[entry.key] ?? isEmpty);
    final added = after.keys.toSet().difference(before.keys.toSet());
    expect(added, policy.addedPaths[entry.key] ?? isEmpty);
    changed.addAll(before.keys.cast<String>().where(
        (path) => after.containsKey(path) && before[path] != after[path]));
    // A binding addition can also be named in the path allowlist.
    changed.addAll(added.cast<String>().where(policy.allowedPaths.contains));
  }
  expect(changed, policy.allowedPaths.toSet());
  expect(stage['semantic_deltas'], isEmpty);
  expect(stage['compiled_artifacts'], isEmpty);
  expect(evolveVisualDocument('presets', retained('presets'), [stage]),
      retained('presets'));

  final presets = maps['presets'] as Map;
  final beforePresets = presets['before'] as Map;
  final afterPresets = presets['after'] as Map;
  final unrelated = beforePresets.keys
      .cast<String>()
      .where((path) =>
          afterPresets.containsKey(path) && !policy.allowedPaths.contains(path))
      .firstOrNull;
  final unbound = policy.allowedPaths
      .where((path) =>
          !beforePresets.containsKey(path) && !afterPresets.containsKey(path))
      .firstOrNull;
  for (final mutation in [
    'semantic',
    'compiled',
    if (unrelated != null) 'unrelated',
    if (unbound != null) 'add-allowed',
    'remove',
    'unknown',
    'gap',
    'identity',
  ]) {
    final bad = copy(stage);
    final record = bad['binding_maps']['presets'] as Map;
    switch (mutation) {
      case 'semantic':
        bad['semantic_deltas']['presets'] = [];
      case 'compiled':
        bad['compiled_artifacts'] = [{}];
      case 'unrelated':
        record['after'][unrelated] = 'c' * 64;
      case 'add-allowed':
        record['after'][unbound] = 'c' * 64;
      case 'remove':
        (record['after'] as Map).remove(afterPresets.keys.first);
      case 'unknown':
        bad['task'] = 'SHADER-CACHE-RECOVERY-02';
      case 'gap':
        record['before'][beforePresets.keys.first] = 'c' * 64;
    }
    seal(bad);
    if (mutation == 'identity') bad['candidate_identity'] = 'c' * 64;
    expect(() {
      for (final name in (stage['binding_maps'] as Map).keys.cast<String>()) {
        validateVisualSourceChain(
            name,
            stage['binding_maps'][name]['before'] as Map,
            stage['binding_maps'][name]['after'] as Map,
            [bad]);
      }
    }, throwsStateError, reason: mutation);
  }
  final changedMap = maps.entries.firstWhere((entry) =>
      visualHash(entry.value['before']) != visualHash(entry.value['after']));
  final stale = changedMap.value['before'] as Map;
  expect(
      () => validateVisualSourceChain(
          changedMap.key as String, stale, stale, [stage]),
      throwsA(isA<StateError>().having((e) => e.message, 'message',
          'Visual presentation: stale candidate bindings ${changedMap.key}')));
}

const _performanceStageTask = 'MIGRATION-TEST-PERFORMANCE-359';

void main() {
  test('active visual candidate order preserves all frozen stages', () {
    // Future stages can append without editing the frozen order through #251.
    const frozenOrder = [
      'VISUAL-RICHNESS-PROOF',
      'SHADER-CACHE-RECOVERY-01',
      'PRESET-BATCH-EXPORT-26',
      'PR24-VIEWER-EXPORT-INTEGRATION',
      'PHONE-SINGLE-SLIDER-32',
      'DIRECT-EDIT-CONTROLS-31',
      'OVERLAY-HIT-TARGETS-34',
      'STARTUP-DEEP-LINKS-51',
      'CPU-RENDER-PARAMS-57',
      'STATE-MACHINE-FIXES-49-60',
      'CATALOG-ADDITION-SUPPORT-63',
      'RECAMAN-ARCS-64',
      'ZETA-CRITICAL-STRIP-65',
      'JULIA-UNIFORM-ORDER-71',
      'ESCAPE-TIME-UNIFORM-DEFAULTS-72',
      'PERTURBATION-ORBIT-CACHE-KEY-74',
      'HISTORY-REPLAY-MODULE-ID-75',
      'VISUAL-RICHNESS-SCULPTURAL-SURFACE',
      'ANDROID-GALLERY-SAVE-76',
      'VISUAL-RICHNESS-CURATED-DEFAULTS',
      'MANDELBROT-DF2-73',
      'EXPORT-CAPTURE-SIZE-LIMIT-77',
      'DIAGNOSTIC-SHARE-UTF8-78',
      'CONTACT-SHEET-ASPECT-79',
      'WALLPAPER-STYLE-WORKER-80',
      'UNUSED-HELPERS-82',
      'LANGTON-ANT-96',
      'LANGTON-ANT-97',
      'ULAM-SPIRAL-111',
      'PASCAL-ULAM-PRIMES-112',
      'SACKS-SPIRAL-113',
      'APOLLONIAN-GPU-HANG',
      'FOLD-RAYMARCH-BUDGET-124',
      'RENDER-CONFIRM-FRAMES-127',
      'LICHTENBERG-GROWTH-BUDGET-125',
      'CORAL-GROWTH-POSITIONS-126',
      'VIEWER-SESSION-DEBOUNCE-128',
      'WEB-RELOAD-CRASH-GUARD-131',
      'OFFSET-DEFAULT-VIEWS-139',
      'SHARED-WEB-LINK-VIEW-PATH-133',
      'LOOPER-NUMBER-WALLS-141',
      'NUMBER-WALL-GENERATION-140',
      'FLUID-WARP-RETRY-143',
      'KEEP-UNREADABLE-ENTRIES-144',
      'DEAD-MODULES-147',
      'CPU-FALLBACK-FRAMING-150',
      'CPU-REFINE-AFTER-CHANGE-149',
      'CPU-SLOW-MODE-PUBLISH-152',
      'CPU-BLACK-FALLBACK-153',
      'ATTRACTOR-TRAJECTORY-PAN-151',
      'FRACTAL-ART-GALLERIES-01',
      'ROOT-FINDER-DIVERGENCE-154',
      'BATCH-EXPORT-GALLERY-157',
      'POLYHEDRAL-IFS-BUDGET-156',
      'BATCH-EXPORT-CONTINUE-159',
      'CONTACT-SHEET-MEMORY-158',
      'EXPORT-WORKER-EXIT-161',
      'RANDOM-CATEGORY-SOURCE-163',
      'POLYHEDRAL-IFS-WEB-INDEX-156',
      'UNCERTAINTY-LAB-ISOLATE-168',
      'ES-FOURIER-DISCLAIMER-167',
      'UNCERTAINTY-POWER-ITERATION-169',
      'UNUSED-RENDERER-EFFECTS-180',
      'EDIT-TAP-OPENS-CONTROLS-197',
      'CPU-FALLBACK-STATUS-204',
      'AUTO-EXPLORE-VISIBLE-STOP-207',
      'SELF-AFFINE-CARPET-01',
      'VIEWER-STATUS-OFFSET-227',
      'GPU-HEALTH-INTERIOR-201',
      'VIEWER-TOOLS-EFFECT-STATE-226',
      'PLAY-STARTS-AUTO-EXPLORE-199',
      'ONE-HANDED-ZOOM-208',
      'VIEWER-QUICK-SAVE-206',
      'MIX-RANDOM-ACTIONS-200',
      'PORTRAIT-VIEW-FRAMING-202',
      'AUTO-EXPLORE-DETAIL-212',
      'CONTROLS-NEXT-PARAMETER-236',
      'SHORT-LANDSCAPE-LAYOUT-210',
      'VIEWER-FAVORITE-211',
      'PALETTE-STRIP-233',
      'LOOPER-IDENTICAL-KEYFRAMES-235',
      'NON-MODAL-LOOPER-234',
      'SHARE-LINK-LIMITS-240',
      'VIEWER-SHARE-LINKS-237',
      'FOCAL-ZOOM-CLAMP-155',
      'LICENCES-AND-CREDITS-246',
      'MAINTENANCE-STAGE-TABLE-251',
    ];
    final tasks = _orderedVisualStages.map((s) => s['task']);
    expect(tasks.take(frozenOrder.length), frozenOrder);

    expect(readVisualStages(), same(_visualStages));
    expect(orderedVisualStages(_visualStages), same(_orderedVisualStages));
    expect(() => _visualStages.clear(), throwsUnsupportedError);
    expect(() => _orderedVisualStages.clear(), throwsUnsupportedError);
    final stage = _orderedVisualStages.first;
    expect(() => stage['task'] = 'changed', throwsUnsupportedError);
    expect(() => stage['compiled_artifacts'].add({}), throwsUnsupportedError);
    expect(
        () => stage['binding_maps']['modules']['before']['pubspec.yaml'] =
            'a' * 64,
        throwsUnsupportedError);

    // Keep the migration test inventory unchanged when binding this refactor.
    _expectExactSourceOnlySuccessor(maintenanceStages
        .singleWhere((policy) => policy.task == _performanceStageTask));
  });

  test('one maintenance record authorizes exactly its synthetic successor', () {
    const task = 'SYNTHETIC-MAINTENANCE';
    const id = 'physical-events';
    const allowed = 'test/migration/support/provenance_transition.dart';
    const undeclared = 'pubspec.lock';
    final policies = [
      ...maintenanceStages,
      const MaintenanceStage(task, [allowed])
    ];
    final historical = _provenanceStages;
    final candidates = _orderedVisualStages;
    // The chain may end at a catalog addition; a maintenance successor
    // carries only the common stage keys.
    final stage = copy(candidates.last)
      ..removeWhere((key, _) => const {
            'kind',
            'added_module_ids',
            'added_paths',
            'changed_paths',
          }.contains(key))
      ..['task'] = task
      ..['semantic_deltas'] = <String, Object?>{}
      ..['compiled_artifacts'] = [];
    for (final record in (stage['binding_maps'] as Map).values) {
      record['before'] = copy(record['after'] as Map);
    }
    final after = stage['binding_maps'][id]['after'] as Map;
    expect(after, contains(allowed));
    expect(after, contains(undeclared));
    after[allowed] = 'a' * 64;
    seal(stage);

    validateVisualStage(stage, policies: policies);
    expect(orderedVisualStages([stage, ...candidates], policies: policies),
        [...candidates, stage]);
    void verify(Map candidate) => verifySourceStages(
        id,
        historical.first['binding_maps'][id]['before'] as Map,
        candidate['binding_maps'][id]['after'] as Map,
        stages: [...historical, ...candidates, candidate],
        policies: policies);
    verify(stage);

    final tampered = copy(stage);
    tampered['binding_maps'][id]['after'][undeclared] = 'b' * 64;
    seal(tampered);
    expect(
        () => verify(tampered),
        throwsA(isA<StateError>().having((e) => e.message, 'message',
            'Visual presentation: undeclared path $undeclared')));
  });

  for (final policy in maintenanceStages.where((s) => !s.archived)) {
    if (policy.task == _performanceStageTask) continue;
    test('${policy.task} is an exact source-only successor',
        () => _expectExactSourceOnlySuccessor(policy));
  }

  test('Ulam Spiral is the catalog-only successor to Langton Ant playback', () {
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == ulamSpiralTask);
    expect(stages[stages.indexOf(stage) - 1]['task'], langtonAntPlaybackTask);
    expect(stage['kind'], 'catalog-addition');
    expect(stage['added_module_ids'], ['ulam_spiral']);
    expect(stage['compiled_artifacts'], isEmpty);
  });

  test('Sacks Spiral is the catalog-only successor to Pascal/Ulam primes', () {
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == sacksSpiralTask);
    expect(stages[stages.indexOf(stage) - 1]['task'], pascalUlamPrimesTask);
    expect(stage['kind'], 'catalog-addition');
    expect(stage['added_module_ids'], ['sacks_spiral']);
    expect(stage['compiled_artifacts'], isEmpty);
  });

  test('Fractal art galleries are the catalog-only successor to trajectory pan',
      () {
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == fractalArtGalleriesTask);
    expect(stages[stages.indexOf(stage) - 1]['task'], attractorTrajectoryPanTask);
    expect(stage['kind'], 'catalog-addition');
    expect(stage['added_module_ids'], fractalArtGalleryModuleIds);
    expect(stage['compiled_artifacts'], isEmpty);
  });

  test('Sculpture batch 4 follows the escape-time catalog defaults stage', () {
    final stages = orderedVisualStages(readVisualStages());
    final stage =
        stages.singleWhere((s) => s['task'] == sculptureGalleryBatch4Task);
    expect(stages[stages.indexOf(stage) - 1]['task'],
        'ESCAPE-TIME-CATALOG-DEFAULTS-254');
    expect(stage['kind'], 'catalog-addition');
    expect(stage['added_module_ids'], sculptureGalleryBatch4ModuleIds);
    expect(stage['added_paths'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
  });

  test('Curved chaos games follow sculpture batch 4', () {
    final stages = orderedVisualStages(readVisualStages());
    final stage = stages.singleWhere((s) => s['task'] == curvedChaosGamesTask);
    expect(
        stages[stages.indexOf(stage) - 1]['task'], sculptureGalleryBatch4Task);
    expect(stage['kind'], 'catalog-addition');
    expect(stage['added_module_ids'], curvedChaosGameModuleIds);
    expect(stage['compiled_artifacts'], isEmpty);
  });

  test('Art gallery batch 5 follows the curved chaos games', () {
    final stages = orderedVisualStages(readVisualStages());
    final stage = stages.singleWhere((s) => s['task'] == artGalleryBatch5Task);
    expect(stages[stages.indexOf(stage) - 1]['task'], curvedChaosGamesTask);
    expect(stage['kind'], 'catalog-addition');
    expect(stage['added_module_ids'], artGalleryBatch5ModuleIds);
    expect(stage['added_paths'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
  });

  test('Epicycles extends the catalog with a bound Canvas renderer', () {
    const view = 'lib/features/viewer/epicycles_view.dart';
    final stage =
        _orderedVisualStages.singleWhere((s) => s['task'] == epicyclesTask);
    expect(stage['kind'], 'catalog-addition');
    expect(stage['added_module_ids'], ['epicycles']);
    expect(stage['binding_maps']['reference']['after'][view],
        sha256.convert(File(view).readAsBytesSync()).toString());
    expect(stage['compiled_artifacts'], isEmpty);
  });

  test('Tesseract extends the catalog with a bound Canvas renderer', () {
    const view = 'lib/features/viewer/tesseract_view.dart';
    final additions = _orderedVisualStages
        .where((s) => isCatalogAdditionTask(s['task']))
        .toList();
    final stage = additions.singleWhere((s) => s['task'] == tesseractTask);
    expect(additions[additions.indexOf(stage) - 1]['task'], epicyclesTask);
    expect(stage['kind'], 'catalog-addition');
    expect(stage['added_module_ids'], ['tesseract']);
    expect(stage['binding_maps']['reference']['after'][view],
        sha256.convert(File(view).readAsBytesSync()).toString());
    expect(stage['compiled_artifacts'], isEmpty);
  });

  test('dead module cleanup is source-only and removes one re-export', () {
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == deadModulesTask);
    expect(stages[stages.indexOf(stage) - 1]['task'], keepUnreadableEntriesTask);
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    final changed = <String>{};
    for (final entry in (stage['binding_maps'] as Map).entries) {
      final before = entry.value['before'] as Map;
      final after = entry.value['after'] as Map;
      expect(before.keys.toSet().difference(after.keys.toSet()),
          {if (entry.key == 'physical-events') deadModulesRemovedPath},
          reason: '${entry.key}');
      expect(after.keys.toSet().difference(before.keys.toSet()), isEmpty);
      changed.addAll(
          after.keys.cast<String>().where((p) => before[p] != after[p]));
    }
    expect(changed, deadModulesPaths.toSet());

    // No other binding may be removed, and no other map may lose this one.
    final tampered = copy(stage);
    (tampered['binding_maps']['physical-events']['after'] as Map)
        .remove('lib/features/looper/looper_sheet.dart');
    seal(tampered);
    expect(() => validateVisualStage(tampered), throwsStateError);
  });

  test('CPU refine fix is source-only and drops the unreached detector', () {
    final stages = _orderedVisualStages;
    final stage =
        stages.singleWhere((s) => s['task'] == cpuRefineAfterChangeTask);
    expect(stages[stages.indexOf(stage) - 1]['task'], cpuFallbackFramingTask);
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    final changed = <String>{};
    for (final entry in (stage['binding_maps'] as Map).entries) {
      final before = entry.value['before'] as Map;
      final after = entry.value['after'] as Map;
      expect(
          before.keys.toSet().difference(after.keys.toSet()),
          {
            if (entry.key == 'physical-events' || entry.key == 'reference')
              cpuRefineAfterChangeRemovedPath,
          },
          reason: '${entry.key}');
      expect(after.keys.toSet().difference(before.keys.toSet()), isEmpty);
      changed.addAll(
          after.keys.cast<String>().where((p) => before[p] != after[p]));
    }
    expect(changed, cpuRefineAfterChangePaths.toSet());

    final tampered = copy(stage);
    (tampered['binding_maps']['reference']['after'] as Map)
        .remove('lib/features/renderer/cpu/cpu_fractal_renderer.dart');
    seal(tampered);
    expect(() => validateVisualStage(tampered), throwsStateError);
  });

  for (final (title, task, prior, paths) in [
    (
      'catalog framing binds only its sources and exact default views',
      catalogDefaultFramingTask,
      artGalleryBatch5Task,
      catalogDefaultFramingPaths,
    ),
    (
      'Mandelbox framing binds only its sources and exact default view',
      mandelboxFramingTask,
      _performanceStageTask,
      mandelboxFramingPaths,
    ),
  ]) {
    test(title, () {
      final stages = _orderedVisualStages;
      final stage = stages.singleWhere((s) => s['task'] == task);
      expect(stages[stages.indexOf(stage) - 1]['task'], prior);
      expect(stage['compiled_artifacts'], isEmpty);
      final changed = <String>{};
      for (final record in (stage['binding_maps'] as Map).values) {
        final before = record['before'] as Map;
        final after = record['after'] as Map;
        expect(after.keys.toSet(), before.keys.toSet());
        changed.addAll(
            before.keys.cast<String>().where((p) => before[p] != after[p]));
      }
      expect(changed, paths.toSet());

      final tampered = copy(stage);
      final delta = (tampered['semantic_deltas']['presets'] as List).first;
      delta['path'] =
          (delta['path'] as String).replaceFirst('/default/', '/built_in/0/');
      seal(tampered);
      expect(() => validateVisualStage(tampered), throwsStateError);

      if (task == mandelboxFramingTask) {
        final widened = copy(stage);
        final maps = widened['binding_maps'] as Map;
        final shader = paths.singleWhere((p) => p.endsWith('.frag'));
        expect(maps['param-interpolation']['before'][shader], isNull);
        maps['param-interpolation']['after'][shader] =
            maps['shader-contracts']['after'][shader];
        seal(widened);
        expect(() => validateVisualStage(widened), throwsStateError);
      }
    });
  }

  test('offset views bind only their sources and exact preset deltas', () {
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == offsetDefaultViewsTask);
    expect(stages[stages.indexOf(stage) - 1]['task'], webReloadCrashGuardTask);
    expect(stage['compiled_artifacts'], isEmpty);
    final changed = <String>{};
    for (final record in (stage['binding_maps'] as Map).values) {
      final before = record['before'] as Map;
      final after = record['after'] as Map;
      expect(after.keys.toSet(), before.keys.toSet());
      changed.addAll(
          before.keys.cast<String>().where((p) => before[p] != after[p]));
    }
    expect(changed, offsetDefaultViewsPaths.toSet());

    final tampered = copy(stage);
    (tampered['semantic_deltas']['presets'] as List).first['after'] = 1.0;
    seal(tampered);
    expect(() => validateVisualStage(tampered), throwsStateError);
  });

  test('phone slider successor binds exactly HUD and provenance helpers', () {
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == phoneSliderTask);
    final prior = stages[stages.indexOf(stage) - 1];
    expect(stage['task'], phoneSliderTask);
    expect(prior['task'], viewerExportIntegrationTask);
    expect(stage['base_revision'], 'b6a67e1e38c008762a6daf4d23e8154a098c3dda');
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    final maps = stage['binding_maps'] as Map;
    expect(maps.length, 11);
    for (final id in maps.keys.cast<String>()) {
      final before = maps[id]['before'] as Map;
      final after = maps[id]['after'] as Map;
      expect(before, prior['binding_maps'][id]['after'], reason: id);
      expect(after.keys.toSet(), before.keys.toSet(), reason: id);
      final changed = before.keys.where((p) => before[p] != after[p]).toSet();
      expect(
          changed,
          {
            if (id == 'physical-events')
              'lib/features/viewer/chrome/fractal_controls_hud.dart',
            if ([
              'param-interpolation',
              'physical-events',
              'precision-replay',
              'randomization',
              'reference',
              'state-replay'
            ].contains(id)) ...[
              'test/migration/support/provenance_transition.dart',
              'test/migration/support/visual_presentation_evolution.dart',
            ],
          },
          reason: id);
      for (final path in after.keys.cast<String>()) {
        if (changed.contains(path)) {
          // Current bytes are checked only at the new terminal stage. Historical
          // receipts continue to assert their original exact source hashes.
          expect(stages.last['binding_maps'][id]['after'][path],
              sha256.convert(File(path).readAsBytesSync()).toString(),
              reason: '$id: $path');
        }
      }
      final historical = stages.take(stages.indexOf(stage) + 1).toList();
      for (final order in [historical, historical.reversed.toList()]) {
        validateVisualSourceChain(id,
            stages.first['binding_maps'][id]['before'] as Map, after, order);
      }
    }
  });

  test('direct Edit successor binds only its exact UI and policy sources', () {
    final stages = _orderedVisualStages;
    final stage =
        stages.singleWhere((s) => s['task'] == directEditControlsTask);
    final historical = stages.take(stages.indexOf(stage) + 1).toList();
    expect(stage['task'], directEditControlsTask);
    expect(stage['base_revision'], '8087a167cbf369b19bcff3d24394878d28c8b263');
    expect(historical[historical.length - 2]['task'], phoneSliderTask);
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    for (final id in (stage['binding_maps'] as Map).keys.cast<String>()) {
      final before = stage['binding_maps'][id]['before'] as Map;
      final after = stage['binding_maps'][id]['after'] as Map;
      expect(before,
          historical[historical.length - 2]['binding_maps'][id]['after']);
      expect(after.keys.toSet(), before.keys.toSet());
      expect(
          before.keys.where((p) => before[p] != after[p]).toSet(),
          {
            'lib/l10n/app_localizations.dart',
            'lib/l10n/app_localizations_en.dart',
            'lib/l10n/app_localizations_es.dart',
            if (id == 'physical-events') ...[
              'lib/features/viewer/chrome/fractal_view_controls.dart',
              'lib/features/viewer/chrome/viewer_tools.dart',
              'lib/features/viewer/fractal_viewer_screen.dart',
            ],
            if ([
              'param-interpolation',
              'physical-events',
              'precision-replay',
              'randomization',
              'reference',
              'state-replay'
            ].contains(id)) ...[
              'test/migration/support/provenance_transition.dart',
              'test/migration/support/visual_presentation_evolution.dart',
            ],
          },
          reason: id);
      const retainedHashes = {
        'lib/l10n/app_localizations.dart':
            'bf729e66c052277b855b36440fe1720125dd4f9358ac03ed2315b5f60c8fbe5c',
        'lib/l10n/app_localizations_en.dart':
            '2bd631a591bba20ad33c545b7d3a7de4acd19920ed597689ba5dd850790c94b9',
        'lib/l10n/app_localizations_es.dart':
            '20af13f408e4ce8ae43f0436c7b86bbda3bad53c2484261d6774e6be963f64e3',
        'test/migration/support/provenance_transition.dart':
            '9c5e65894fd164774228fe278b37007a7cc604e3e8eed6d2e05a6a3c7882db1e',
        'test/migration/support/visual_presentation_evolution.dart':
            '0cdbb662905521af1ca7b7190e097a74e24e72bb2154e51f74fddad229ddc974',
        // #226 changes the Tools sheet; keep the #31 hash.
        'lib/features/viewer/chrome/fractal_view_controls.dart':
            '0125434af85691248780a4949d72a11596c72255b5eafb48730365b022974a78',
        // #96 hides the camera loop for the exact ant; keep the #31 hash.
        'lib/features/viewer/chrome/viewer_tools.dart':
            '590b91a22ba371147ecbd7d1f596c5692d10febfae067d1378743dc9e68b6c37',
        // Changed again by STATE-MACHINE-FIXES-49-60.
        'lib/features/viewer/fractal_viewer_screen.dart':
            'd9470c4555166f74fb764e66f35f74b5bfd5ac706865bc3d40e4d9ea41f89788',
      };
      for (final path in after.keys.where((p) => before[p] != after[p])) {
        expect(
            after[path],
            retainedHashes[path] ??
                sha256
                    .convert(File(path as String).readAsBytesSync())
                    .toString());
        expect(stages.last['binding_maps'][id]['after'][path],
            sha256.convert(File(path as String).readAsBytesSync()).toString());
      }
      for (final order in [historical, historical.reversed.toList()]) {
        validateVisualSourceChain(id,
            stages.first['binding_maps'][id]['before'] as Map, after, order);
      }
    }
  });

  test('overlay targets successor binds only exact input and policy sources',
      () {
    final allStages = _orderedVisualStages;
    final stage =
        allStages.singleWhere((s) => s['task'] == overlayHitTargetsTask);
    final stages = allStages.take(allStages.indexOf(stage) + 1).toList();
    expect(stage['task'], overlayHitTargetsTask);
    expect(stage['base_revision'], 'cfd18a890fd2dfea5758fc68f5db03e1acbd20dc');
    expect(stages[stages.length - 2]['task'], directEditControlsTask);
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    const l10n = {
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_en.dart',
      'lib/l10n/app_localizations_es.dart',
    };
    const helpers = {
      'test/migration/support/provenance_transition.dart',
      'test/migration/support/visual_presentation_evolution.dart',
    };
    for (final id in (stage['binding_maps'] as Map).keys.cast<String>()) {
      final before = stage['binding_maps'][id]['before'] as Map;
      final after = stage['binding_maps'][id]['after'] as Map;
      expect(before, stages[stages.length - 2]['binding_maps'][id]['after']);
      expect(after.keys.toSet(), before.keys.toSet());
      final changed = before.keys.where((p) => before[p] != after[p]).toSet();
      expect(
          changed,
          {
            ...l10n,
            if (const {
              'param-interpolation',
              'physical-events',
              'precision-replay',
              'randomization',
              'reference',
              'state-replay'
            }.contains(id))
              ...helpers,
            if (id == 'physical-events') ...{
              'lib/features/presets/preset_sheet.dart',
              'lib/features/viewer/export/viewer_export_overlay.dart',
              'lib/features/viewer/rendering/compare_renderer.dart',
              'lib/shared/widgets/app_bottom_sheet.dart',
            },
          },
          reason: id);
      for (final path in changed.cast<String>()) {
        expect(allStages.last['binding_maps'][id]['after'][path],
            sha256.convert(File(path).readAsBytesSync()).toString());
      }
      for (final order in [stages, stages.reversed.toList()]) {
        validateVisualSourceChain(id,
            stages.first['binding_maps'][id]['before'] as Map, after, order);
      }
    }
  });

  test('startup deep links preserve retained oracle behavior', () {
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == startupDeepLinksTask);
    final prior = stages[stages.indexOf(stage) - 1];
    expect(stage['task'], startupDeepLinksTask);
    expect(prior['task'], overlayHitTargetsTask);
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    for (final entry in (stage['binding_maps'] as Map).entries) {
      final before = entry.value['before'] as Map;
      final after = entry.value['after'] as Map;
      expect(before, prior['binding_maps'][entry.key]['after']);
      expect(after.keys.toSet(), before.keys.toSet());
      expect(
          before.keys.where((path) => before[path] != after[path]).toSet(),
          {
            'lib/core/services/rendering/palette/palette_service.dart',
            if (entry.key == 'physical-events')
              'lib/core/services/platform/deep_link_service.dart',
            if (before.containsKey(
                'test/migration/support/provenance_transition.dart'))
              'test/migration/support/provenance_transition.dart',
            if (before.containsKey(
                'test/migration/support/visual_presentation_evolution.dart'))
              'test/migration/support/visual_presentation_evolution.dart',
          },
          reason: entry.key as String);
      const historicalHashes = {
        'lib/core/services/platform/deep_link_service.dart':
            'e3a2dd6e3a50de08a724c0449ae5953291b5620b52bea4d7a82ad541079c263e',
        'lib/core/services/rendering/palette/palette_service.dart':
            '76f2b893127fcb7d336937648a07360d5f6831d1c6339230e996c3181530753c',
        'test/migration/support/provenance_transition.dart':
            'c61dc40134e09adfb37ebb3b9482b1675c39e73d674e9514a42e19dcfd580cc0',
        'test/migration/support/visual_presentation_evolution.dart':
            'f4d5a4c6f39be2e6d7ad3374095958318c1da62b6af658df4107b985b8b930a7',
      };
      for (final path
          in before.keys.cast<String>().where((p) => before[p] != after[p])) {
        final current = sha256.convert(File(path).readAsBytesSync()).toString();
        expect(after[path], historicalHashes[path] ?? current);
        expect(stages.last['binding_maps'][entry.key]['after'][path], current);
      }
    }
  });

  test('CPU parameter equality only transitions bound renderer and validators',
      () {
    const renderer = 'lib/features/renderer/cpu/cpu_fractal_renderer.dart';
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == cpuRenderParamsTask);
    final prior = stages[stages.indexOf(stage) - 1];
    expect(stage['task'], cpuRenderParamsTask);
    expect(prior['task'], startupDeepLinksTask);
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    for (final entry in (stage['binding_maps'] as Map).entries) {
      final before = entry.value['before'] as Map;
      final after = entry.value['after'] as Map;
      expect(before, prior['binding_maps'][entry.key]['after']);
      expect(after.keys.toSet(), before.keys.toSet());
      final changed =
          before.keys.cast<String>().where((p) => before[p] != after[p]);
      expect(changed.toSet(), {
        if (entry.key == 'reference' || entry.key == 'physical-events')
          renderer,
        for (final helper in [
          'test/migration/support/provenance_transition.dart',
          'test/migration/support/visual_presentation_evolution.dart',
        ])
          if (before.containsKey(helper)) helper,
      });
      const historicalHashes = {
        // The live renderer is bound by CPU-FALLBACK-FRAMING-150.
        renderer:
            'a93a8f81a551c5174f90059fd3e63167d2c3097faf2caf376c1ecf7ffa11141e',
        'test/migration/support/provenance_transition.dart':
            '162266b91a9510be045ed07390120b0ac8500e4f9acc550b1bab2ae8bef723ca',
        'test/migration/support/visual_presentation_evolution.dart':
            '01bfe4c6ade6d02176cf40538fd96d78444610a5e4a2d6c31a1db1fe3a2659ff',
      };
      for (final path in changed) {
        final current = sha256.convert(File(path).readAsBytesSync()).toString();
        expect(after[path], historicalHashes[path] ?? current);
        expect(stages.last['binding_maps'][entry.key]['after'][path], current);
      }
    }
  });

  test('state-machine fixes only transition their bound sources and validators',
      () {
    const sources = {
      'lib/core/controllers/fractal_controller.dart',
      'lib/features/looper/looper_controller.dart',
      'lib/features/renderer/widgets/renderer/fractal_renderer.dart',
      'lib/features/renderer/widgets/renderer/input/gesture_handler.dart',
      'lib/features/viewer/diagnostics/gpu_health_probe.dart',
      'lib/features/viewer/diagnostics/viewer_gpu_health.dart',
      'lib/features/viewer/fractal_viewer_screen.dart',
      'test/migration/support/provenance_transition.dart',
      'test/migration/support/visual_presentation_evolution.dart',
    };
    final stages = _orderedVisualStages;
    final stage = stages.singleWhere((s) => s['task'] == stateMachineFixesTask);
    final prior = stages[stages.indexOf(stage) - 1];
    expect(stage['task'], stateMachineFixesTask);
    expect(prior['task'], cpuRenderParamsTask);
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    for (final entry in (stage['binding_maps'] as Map).entries) {
      final before = entry.value['before'] as Map;
      final after = entry.value['after'] as Map;
      expect(before, prior['binding_maps'][entry.key]['after']);
      expect(after.keys.toSet(), before.keys.toSet());
      final changed =
          before.keys.cast<String>().where((p) => before[p] != after[p]);
      expect(
          changed.toSet(),
          {
            for (final path in sources)
              if (before.containsKey(path)) path
          },
          reason: entry.key as String);
      const historicalSources = {
        'lib/features/looper/looper_controller.dart':
            'c81f262451a645f752c6a70497679493670a208a2509789850bfc39bdc5fc5ee',
        'lib/features/viewer/fractal_viewer_screen.dart':
            '130d18a56639d9e1f65eb25a6cbdf5593ee4df8126a4df0b6992f3aadb6f1242',
        'lib/features/renderer/widgets/renderer/fractal_renderer.dart':
            '3a70c4b712befe36f08181d5dbc2ecf80a9ca7557b8564bf227f52c4adc1cb7a',
        'lib/features/renderer/widgets/renderer/input/gesture_handler.dart':
            'd90916fb6e16c51572680f960e971e1283b3621047362f3522981ae9b69dd240',
        'lib/features/viewer/diagnostics/gpu_health_probe.dart':
            '083dbc1a21ef53276d0986f6a0c5e886e425b84c0787ec6cab822d59ba3f208f',
        'lib/features/viewer/diagnostics/viewer_gpu_health.dart':
            '42e7e59ed45c3a3da26aecdbc3be1117bfc7a81e7157023459762cef3088303f',
        'lib/core/controllers/fractal_controller.dart':
            '8bf7f233db1606f779ba59231c4026c46f12e446b734e5c5373f45a400561f1d',
        'test/migration/support/provenance_transition.dart':
            'd56b206921c86e52216b004e0bf3fc0b46b02837701ec43895e94480da49e7ad',
        'test/migration/support/visual_presentation_evolution.dart':
            'cbc3e4fd39539c7bba3efc6d6e9819c499ba5735bd65ce44393f26996b0cc070',
      };
      for (final path in changed) {
        final current = sha256.convert(File(path).readAsBytesSync()).toString();
        expect(after[path], historicalSources[path] ?? current);
        expect(stages.last['binding_maps'][entry.key]['after'][path], current);
      }
    }
  });

  test('catalog addition support is a source-only maintenance successor', () {
    const helpers = {
      'test/migration/support/provenance_transition.dart',
      'test/migration/support/visual_presentation_evolution.dart',
    };
    final stages = _orderedVisualStages;
    final stage =
        stages.singleWhere((s) => s['task'] == catalogAdditionSupportTask);
    final prior = stages[stages.indexOf(stage) - 1];
    expect(stage['task'], catalogAdditionSupportTask);
    expect(prior['task'], stateMachineFixesTask);
    expect(stage['base_revision'], 'e1e47079b3473c6bf2f1e46871cd75b2123aa230');
    expect(stage['semantic_deltas'], isEmpty);
    expect(stage['compiled_artifacts'], isEmpty);
    for (final entry in (stage['binding_maps'] as Map).entries) {
      final before = entry.value['before'] as Map;
      final after = entry.value['after'] as Map;
      expect(before, prior['binding_maps'][entry.key]['after']);
      expect(after.keys.toSet(), before.keys.toSet());
      final changed = before.keys.where((p) => before[p] != after[p]).toSet();
      expect(changed, helpers.where(before.containsKey).toSet());
      const historicalHelpers = {
        'test/migration/support/provenance_transition.dart':
            '79290c052b7d70d1d868c2a351da09c69ca40c09849cc05b21dc12368eec4f31',
        'test/migration/support/visual_presentation_evolution.dart':
            'e2904e5bd09d137f72d331c71dd24fcacf17922f0c8beb10ac9d944ebfe44d28',
      };
      for (final path in changed.cast<String>()) {
        final current = sha256.convert(File(path).readAsBytesSync()).toString();
        expect(after[path], historicalHelpers[path]);
        expect(stages.last['binding_maps'][entry.key]['after'][path], current);
      }
    }
  });

  test('changed pilot default/schema is not an unchanged historical baseline',
      () {
    void verify(String name, String bytes, Map generated) {
      verifyBoundDocument(name, bytes, generated,
          stages: _provenanceStages, visualStages: _visualStages);
      // Explicit visual stages bypass the verifier's observation export.
      recordProvenanceObservation(name, jsonDecode(bytes) as Map, generated);
    }

    final inventory = buildBaselineInventory();
    for (final name in ['presets', 'parameters']) {
      final bytes = File('migration/baseline/$name.json').readAsStringSync();
      verify(name, bytes, inventory[name]!);
      final changed = copy(inventory[name]!);
      final i = indexOf(changed, 'mandelbrot');
      final record = changed['payload']['records'][i];
      if (name == 'presets') {
        record['default']['params']['colorScheme'] = 63;
      } else {
        (record['parameters'] as List)
            .cast<Map>()
            .singleWhere((p) => p['id'] == 'colorScheme')['default'] = 63;
      }
      expect(() => verify(name, bytes, changed), throwsStateError);
      expect(() => verify(name, '$bytes ', inventory[name]!), throwsStateError,
          reason: 'original bytes cannot be repinned');
    }
  });

  test('curated runtime evolution rejects resealed drift in every oracle', () {
    final stage =
        _visualStages.singleWhere((s) => s['task'] == visualDefaultsTask);
    for (final name in [
      'state-replay',
      'param-interpolation',
      'physical-events'
    ]) {
      final changed = copy(stage);
      changed['semantic_deltas'][name][0]['after'] = 999;
      seal(changed);
      expect(() => validateVisualStage(changed), throwsStateError,
          reason: name);
    }
    final incomplete = copy(stage);
    incomplete['semantic_deltas'].remove('state-replay');
    seal(incomplete);
    expect(() => validateVisualStage(incomplete), throwsStateError);
  });

  test('explicit pilot delta preserves all other complete records', () {
    final old = retained('presets');
    final i = indexOf(old, 'mandelbrot');
    final stage = stageFor(visualDefaultsTask);
    stage['semantic_deltas']['presets'] = [
      {
        'path': '/payload/records/$i/default/view/zoom',
        'before': old['payload']['records'][i]['default']['view']['zoom'],
        'after': 7.0,
      }
    ];
    seal(stage);
    final expected = copy(old);
    expected['payload']['records'][i]['default']['view']['zoom'] = 7.0;
    expect(evolveVisualDocument('presets', old, [stage]), expected);
    expect(evolveVisualDocument('parameters', retained('parameters'), [stage]),
        retained('parameters'));
    for (final path in [
      '/payload/records/$i/default/params/iterations',
      '/payload/records/$i/default/id',
      '/payload/records/$i/built_in',
    ]) {
      final changed = copy(stage);
      changed['semantic_deltas']['presets'][0]['path'] = path;
      seal(changed);
      expect(() => evolveVisualDocument('presets', old, [changed]),
          throwsStateError,
          reason: path);
    }
    final stale = copy(stage);
    stale['semantic_deltas']['presets'][0]['before'] = -1;
    seal(stale);
    expect(
        () => evolveVisualDocument('presets', old, [stale]), throwsStateError);
  });

  test(
      'candidate source policies reject stale, unknown, removed and gapped maps',
      () {
    final stage = stageFor(visualProofTask);
    final maps = stage['binding_maps']['presets'] as Map;
    validateVisualSourceChain(
        'presets', maps['before'] as Map, maps['after'] as Map, [stage]);
    for (final mutation in [
      'unknown',
      'path',
      'remove',
      'gap',
      'identity',
      'blank'
    ]) {
      final bad = copy(stage);
      final record = bad['binding_maps']['presets'] as Map;
      switch (mutation) {
        case 'unknown':
          bad['task'] = 'FUTURE';
        case 'path':
          record['after']['unlisted.dart'] = 'a' * 64;
        case 'remove':
          (record['after'] as Map).remove('pubspec.lock');
        case 'gap':
          record['before']['pubspec.lock'] = 'b' * 64;
        case 'blank':
          record['after'] = copy(record['before'] as Map);
      }
      seal(bad);
      if (mutation == 'identity') bad['candidate_identity'] = 'b' * 64;
      expect(
          () => validateVisualSourceChain(
              'presets', maps['before'] as Map, maps['after'] as Map, [bad]),
          throwsStateError,
          reason: mutation);
    }
    expect(
        () => validateVisualSourceChain(
            'presets', maps['before'] as Map, maps['before'] as Map, [stage]),
        throwsStateError,
        reason: 'stale current source');
    expect(
        () => validateVisualSourceChain('presets', maps['before'] as Map,
            maps['after'] as Map, [stage, stage]),
        throwsStateError);
  });

  test('candidate ordering uses full bundles, never independent map orders',
      () {
    final proof = stageFor(visualProofTask);
    final defaults = stageFor(visualDefaultsTask);
    for (final name in (defaults['binding_maps'] as Map).keys) {
      final after = proof['binding_maps'][name]['after'] as Map;
      defaults['binding_maps'][name] = {
        'before': Map.fromEntries(after.entries.toList().reversed),
        'after': copy(after),
      };
    }
    const path =
        'lib/core/modules/builders/escape_time_catalog/families/core_escape_time_family.dart';
    defaults['binding_maps']['parameters']['after'][path] = 'b' * 64;
    seal(defaults);
    final input = [defaults, proof];
    expect(orderedVisualStages(input), [proof, defaults]);

    // Presets order proof -> defaults, but parameters order defaults -> proof.
    // Each map alone looked valid; there is no adjacent complete bundle.
    final crossed = defaults;
    final parameters = crossed['binding_maps']['parameters'] as Map;
    final original = parameters['before'][path];
    parameters['before'][path] = parameters['after'][path];
    parameters['after'][path] = original;
    expect(
        () => validateVisualStage(crossed),
        throwsA(isA<StateError>().having((e) => e.message, 'message',
            'Visual presentation: candidate identity')));
    seal(crossed);
    validateVisualStage(crossed);
    expect(
        () => orderedVisualStages(input),
        throwsA(isA<StateError>().having((e) => e.message, 'message',
            'Visual presentation: broken/ambiguous candidate bundle root')));
    for (final name in ['presets', 'parameters']) {
      final initial = name == 'parameters'
          ? crossed['binding_maps'][name]['before'] as Map
          : proof['binding_maps'][name]['before'] as Map;
      final terminal = name == 'parameters'
          ? proof['binding_maps'][name]['after'] as Map
          : crossed['binding_maps'][name]['after'] as Map;
      expect(
          () => validateVisualSourceChain(
              name, initial, terminal, [proof, crossed]),
          throwsStateError);
    }
    expect(
        () => evolveVisualDocument(
            'presets', retained('presets'), [proof, crossed]),
        throwsStateError);
  });

  test('only exact optional synthetic fixture may extend shader inventory', () {
    final old = retained('shader-contracts');
    final stage = stageFor(visualSurfaceTask);
    final maps = stage['binding_maps']['shader-contracts'] as Map;
    maps['after'][visualFixture] = 'a' * 64;
    maps['after']['pubspec.yaml'] = 'b' * 64;
    stage['semantic_deltas']['shader-contracts'] = [
      {
        'path': '/payload/records/-',
        'before': null,
        'after': visualFixtureContract(),
      }
    ];
    seal(stage);
    final result = evolveVisualDocument('shader-contracts', old, [stage]);
    expect((result['payload']['records'] as List).length,
        (old['payload']['records'] as List).length + 1);
    expect(
        (result['payload']['records'] as List)
            .cast<Map>()
            .where((r) => r['asset'] != visualFixture)
            .toList(),
        old['payload']['records']);
    for (final mutation in [
      'extra',
      'uniform',
      'module',
      'unbound',
      'duplicate'
    ]) {
      final bad = copy(stage);
      final delta = bad['semantic_deltas']['shader-contracts'][0] as Map;
      switch (mutation) {
        case 'extra':
          delta['after']['asset'] = 'test/shaders/extra.frag';
          bad['binding_maps']['shader-contracts']['after']
              ['test/shaders/extra.frag'] = 'a' * 64;
        case 'uniform':
          delta['after']['float_slots'][1]['slot'] = 3;
        case 'module':
          delta['after']['module_ids'] = ['mandelbulb'];
        case 'unbound':
          (bad['binding_maps']['shader-contracts']['after'] as Map)
              .remove(visualFixture);
        case 'duplicate':
          bad['semantic_deltas']['shader-contracts'].add(copy(delta));
      }
      seal(bad);
      expect(() => evolveVisualDocument('shader-contracts', old, [bad]),
          throwsStateError,
          reason: mutation);
    }
  });

  test(
      'missing plugin or skipped shader never reconciles as successful capture',
      () {
    validateVisualCaptureCounts(
        selected: 40, rendered: 40, failed: 0, skipped: 0);
    for (final counts in [
      [39, 1, 0],
      [39, 0, 1],
      [39, 0, 0],
      [0, 0, 40]
    ]) {
      expect(
          () => validateVisualCaptureCounts(
              selected: 40,
              rendered: counts[0],
              failed: counts[1],
              skipped: counts[2]),
          throwsA(isA<StateError>().having((e) => e.message, 'repair',
              contains('restore shader/plugin/export support and rerun'))));
    }
  });
  test('only enumerated color fields may evolve, with legacy 3D defaults', () {
    final old = retained('parameters');
    for (final id in visualPilotIds) {
      final i = indexOf(old, id);
      final parameters = old['payload']['records'][i]['parameters'] as List;
      final j = parameters.indexWhere((p) => p['id'] == 'colorScheme');
      final parameter = parameters[j] as Map;
      final surface = ['mandelbulb', 'mandelbox'].contains(id);
      final stage = stageFor(surface ? visualSurfaceTask : visualDefaultsTask);
      final max = id == 'mandelbulb' ? 4 : 8;
      stage['semantic_deltas']['parameters'] = surface
          ? [
              {
                'path': '/payload/records/$i/parameters/$j/max',
                'before': parameter['max'],
                'after': max
              },
              {
                'path': '/payload/records/$i/parameters/$j/options',
                'before': parameter['options'],
                'after': [
                  ...parameter['options'] as List,
                  {'value': max, 'label_en': 'Sculptural'},
                ]
              },
            ]
          : [
              {
                'path': '/payload/records/$i/parameters/$j/default',
                'before': parameter['default'],
                'after': 7
              },
            ];
      seal(stage);
      final result = evolveVisualDocument('parameters', old, [stage]);
      final evolved = result['payload']['records'][i]['parameters'][j] as Map;
      expect(evolved['default'], surface ? parameter['default'] : 7);
      final bad = copy(stage);
      bad['semantic_deltas']['parameters'] = [
        {
          'path':
              '/payload/records/$i/parameters/$j/${surface ? 'default' : 'max'}',
          'before': surface ? parameter['default'] : parameter['max'],
          'after': 99
        },
      ];
      seal(bad);
      expect(() => evolveVisualDocument('parameters', old, [bad]),
          throwsStateError);
    }
    final stage = stageFor(visualSurfaceTask);
    final contracts = retained('shader-contracts');
    stage['semantic_deltas']['shader-contracts'] = [
      {'path': '/payload/records/0/float_slot_count', 'before': 0, 'after': 1},
    ];
    seal(stage);
    expect(() => evolveVisualDocument('shader-contracts', contracts, [stage]),
        throwsStateError,
        reason: 'Production uniform declarations stay exact');
  });
  test('optional fixture registration permits exactly the named single entry',
      () {
    const before = 'name: app\nflutter:\n  shaders:\n    - shaders/old.frag\n';
    final after = '$before    - $visualFixture\n';
    validateVisualFixtureRegistration(before, after);
    for (final bad in [
      '$after    - test/shaders/unlisted.frag\n',
      '$after    - $visualFixture\n',
      after.replaceFirst('name: app', 'name: different'),
      after.replaceFirst('    - shaders/old.frag\n', ''),
      before,
    ]) {
      expect(() => validateVisualFixtureRegistration(before, bad),
          throwsStateError);
    }
    final sdk = Platform.environment['FLUTTER_ROOT']!;
    final declarations = shaderDeclarations(
        visualFixture,
        (path) => path == visualFixture
            ? '#include <flutter/runtime_effect.glsl>\nuniform vec2 uResolution;\nuniform float uCase;'
            : File('$sdk/engine/src/flutter/impeller/compiler/shader_lib/$path')
                .readAsStringSync());
    final contract = visualFixtureContract();
    for (final key in declarations.keys) {
      expect(contract[key], declarations[key], reason: key);
    }
  });
}
