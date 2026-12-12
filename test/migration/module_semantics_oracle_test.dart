import 'dart:convert';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_fractals/core/modules/burning_ship_degrees.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/baseline_inventory.dart';
import 'support/module_semantics_oracle.dart';

void _verifyCommitted(String bytes, Map<String, Object?> fresh) {
  // Preserve the historical Rust parity oracle and compose the reviewed
  // source-only transitions in their delivery order.
  final receipt = jsonDecode(
      File('migration/oracles/module-semantics-epicycles-579.json')
          .readAsStringSync()) as Map;
  expect(sha256.convert(utf8.encode(bytes)).toString(),
      receipt['retained_sha256'],
      reason: 'Keep the retained module-semantics.json unchanged.');
  final stored = jsonDecode(bytes) as Map;
  final bindings = (stored['source_bindings'] as Map).cast<String, String>();
  final mandelbrot = jsonDecode(File(
          'migration/oracles/module-semantics-source-transition-578.json')
      .readAsStringSync()) as Map;
  expect(mandelbrot.keys, unorderedEquals([
    'lib/core/controllers/fractal_controller.dart',
    'lib/core/modules/builders/escape_time_catalog/families/core_escape_time_family.dart',
    'test/migration/module_semantics_oracle_test.dart',
    'test/migration/support/module_semantics_oracle.dart',
  ]));
  final tesseract = jsonDecode(File(
          'migration/oracles/module-semantics-source-transition-580.json')
      .readAsStringSync()) as Map;
  expect(tesseract.keys, unorderedEquals([
    'lib/core/modules/fractals/quaternion_julia_3d_module.dart',
    'lib/core/modules/fractals/tesseract_module.dart',
    'lib/core/modules/module_registry.dart',
    'lib/features/catalog/data/catalog_repository.dart',
    'lib/l10n/app_localizations.dart',
    'lib/l10n/app_localizations_en.dart',
    'lib/l10n/app_localizations_es.dart',
    'test/migration/module_semantics_oracle_test.dart',
  ]));
  final expectedBindings = Map.of(bindings);
  for (final transition in [mandelbrot, receipt['source_bindings'] as Map, tesseract]) {
    for (final entry in transition.entries) {
      expect(entry.value['before'], expectedBindings[entry.key],
          reason: '${entry.key}');
      expectedBindings[entry.key as String] = entry.value['after'] as String;
    }
  }
  // Reuse the two renderer dependency bindings from the visual successor.
  // This oracle's collector also binds this test itself, outside the eleven
  // visual maps. The retained receipts and replay payload stay unchanged.
  final perturbation = jsonDecode(File(
          'migration/oracles/visual-presentation/deep-zoom-001-mandelbrot-route.json')
      .readAsStringSync()) as Map;
  final replay = perturbation['binding_maps']['precision-replay'] as Map;
  for (final path in [
    'lib/core/modules/escape_time_perturb_module.dart',
    'lib/features/renderer/policy/precision_ladder_policy.dart',
  ]) {
    expect(replay['before'][path], expectedBindings[path], reason: path);
    expectedBindings[path] = replay['after'][path] as String;
  }
  const self = 'test/migration/module_semantics_oracle_test.dart';
  final selfBinding = perturbation['module_semantics_test_binding'] as Map;
  expect(selfBinding['before'], expectedBindings[self], reason: self);
  expectedBindings[self] = selfBinding['after'] as String;
  expect(fresh['source_bindings'], expectedBindings,
      reason: 'module-semantics source bindings changed; verify the current '
          'sources against the recorded transitions.');
  expect(bytes == canonicalJson({...fresh, 'source_bindings': bindings}), isTrue,
      reason: 'module-semantics.json differs from fresh canonical Dart output. '
          'Restore the fixture or review a new scratch export.');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ordered module semantics are deterministic and current-source bound',
      () async {
    final file = File('migration/oracles/module-semantics.json');
    final before = file.existsSync() ? file.readAsStringSync() : null;
    final actual = await buildModuleSemanticsOracle();
    final canonical = canonicalJson(actual);
    expect(canonicalJson(await buildModuleSemanticsOracle()), canonical);
    final decoded = jsonDecode(canonical) as Map;
    expect(decoded, actual,
        reason: 'Capture only finite JSON values and preserve decimal strings');
    expect(decoded['runtime'], containsPair('dart', '3.13.7'));
    expect(decoded['runtime'], containsPair('flutter', '3.47.9'));
    expect(decoded['source_bindings'],
        contains('lib/core/controllers/fractal_controller.dart'));

    final scenarios = {
      for (final scenario in (decoded['scenarios'] as List).cast<Map>())
        scenario['id']: (scenario['steps'] as List).cast<Map>(),
    };
    Map firstState(String scenario, String op) =>
        scenarios[scenario]!.firstWhere((step) => step['op'] == op)['state']
            as Map;

    expect(
        scenarios.keys,
        unorderedEquals([
          for (final id in [
            'mandelbulb',
            'quaternion_julia_3d',
            'gaussian_prime_lattice',
            'burning_ship'
          ]) ...['$id/session', '$id/number-wall'],
          for (final id in burningShipDegrees.keys) 'burning_ship/alias/$id',
        ]));
    for (final entry in scenarios.entries) {
      expect(entry.value.map((step) => step['seq']),
          orderedEquals(List.generate(entry.value.length, (i) => i)),
          reason: '${entry.key} step order');
      for (final step in entry.value) {
        expect(
            (step['state'] as Map).keys,
            containsAll([
              'module',
              'params',
              'view',
              'transparentBackground',
              'rotationLocked',
              'effects',
              'kaleidoscope',
              'morph',
              'numberWall',
            ]));
      }
    }

    for (final id in [
      'mandelbulb',
      'quaternion_julia_3d',
      'gaussian_prime_lattice',
      'burning_ship',
    ]) {
      final steps = scenarios['$id/session']!;
      final index = steps.indexWhere((step) => step['op'] == 'applyPreset');
      final beforePreset = steps[index - 1]['state'] as Map;
      final full = steps[index];
      final partial = steps[index + 1];
      expect(full['state']['view'], isNot(beforePreset['view']), reason: id);
      expect(full['state']['params']['iterations'],
          isNot(beforePreset['params']['iterations']),
          reason: id);
      expect(full['state']['view'], full['input']['view'], reason: id);
      expect(full['state']['params'], full['input']['params'], reason: id);
      expect(partial['state']['params']['colorScheme'],
          retainedDefaultPreset(id).params['colorScheme'],
          reason: id);
      expect(partial['state']['params']['colorScheme'],
          isNot(full['state']['params']['colorScheme']),
          reason: id);
    }

    final live = ModuleRegistry();
    for (final id in ['mandelbulb', 'burning_ship']) {
      final retained = retainedBaselineRecord('presets', id)['default'] as Map;
      final selected = firstState('$id/session', 'selectModule');
      expect(selected['view'], retained['view'], reason: '$id retained view');
      expect(selected['params'], retained['params'],
          reason: '$id retained params');
      final current = live.byId(id).defaultPreset.toJson();
      expect(selected['view'], isNot(current['view']),
          reason: '$id live drift');
      if (id == 'burning_ship') {
        expect(selected['params'], isNot(current['params']),
            reason: '$id live palette and iterations differ');
      }
      expect(
          firstState('$id/session', 'resetSession')['view'], retained['view']);
    }
    final bulb = scenarios['mandelbulb/session']!;
    final randomizations =
        bulb.where((step) => step['op'] == 'randomizeParams');
    expect(randomizations.map((step) => step['input']['seed']), [0, 1, 42]);
    expect(randomizations.map((step) => step['state']['params']['fractalType']),
        everyElement(1));
    expect(
        firstState('quaternion_julia_3d/session', 'selectModule')[
            'horizontalOrbitSign'],
        1.0);
    expect(firstState('burning_ship/number-wall', 'loadState')['numberWall'],
        {'pending': false, 'status': 'verifiedPrime'});
    expect(
        firstState('burning_ship/number-wall', 'loadState')['params']['prime'],
        isA<String>().having((value) => value, 'exact decimal', '97'));

    expect(burningShipDegrees, hasLength(13));
    for (final MapEntry(key: id, value: degree) in burningShipDegrees.entries) {
      final steps = scenarios['burning_ship/alias/$id']!;
      final aliasSteps = steps.skip(1).toList(); // retained Mandelbrot start
      expect(aliasSteps.map((step) => step['op']),
          ['selectModule', 'loadState', 'loadState', 'applyPreset'],
          reason: id);
      expect(aliasSteps.map((step) => step['input']['moduleId']),
          everyElement(id));
      expect(aliasSteps.map((step) => step['state']['module']),
          everyElement('burning_ship'));
      expect(aliasSteps.map((step) => step['state']['params']['power']),
          [degree, degree, 13.25, degree]);
      final flip = RegExp(r'^burning_ship_power[4-7]$').hasMatch(id);
      expect(aliasSteps.skip(1).map((step) => step['state']['view']['panY']),
          everyElement(flip ? -0.375 : 0.375));
      expect(aliasSteps.last['state']['params']['colorScheme'], 0,
          reason: '$id partial preset palette fallback');
    }

    expect(() => exportModuleSemanticsOracle(actual, 'relative'),
        throwsArgumentError);
    expect(() => exportModuleSemanticsOracle(actual, Directory.current.path),
        throwsArgumentError);
    exportModuleSemanticsOracle(actual, moduleSemanticsOutput);
    // Permit bootstrapping only via the explicit scratch export. An existing
    // artifact is checked even when exporting a candidate for review.
    if (before != null) {
      _verifyCommitted(before, actual);
      final mutation = jsonDecode(canonical) as Map<String, Object?>;
      final scenarios = mutation['scenarios'] as List;
      scenarios[0]['steps'][0]['state']['view']['zoom'] = -123;
      expect(() => _verifyCommitted(before, mutation),
          throwsA(isA<TestFailure>()));
    } else {
      expect(moduleSemanticsOutput, isNotEmpty,
          reason: 'Missing $file; review a scratch export before promotion.');
    }
    expect(file.existsSync() ? file.readAsStringSync() : null, before);
  });
}
