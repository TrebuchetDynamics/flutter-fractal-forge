import 'dart:io';
import 'dart:math';

// Reuse the locked hashing dependency, as in the other migration oracles.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/burning_ship_degrees.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:vector_math/vector_math_64.dart';

import 'baseline_inventory.dart';

/// Opt-in scratch destination supplied by `flutter test --dart-define`.
const moduleSemanticsOutput =
    String.fromEnvironment('MIGRATION_MODULE_SEMANTICS_OUT');
const _families = [
  'mandelbulb',
  'quaternion_julia_3d',
  'gaussian_prime_lattice',
  'burning_ship',
];

class _RetainedRegistry extends ModuleRegistry {
  @override
  List<FractalModule> get modules => _retainedModules;

  late final _retainedModules = [
    for (final module in super.modules)
      if (module.id == 'mandelbrot' ||
          _families.contains(module.id) ||
          burningShipDegrees.containsKey(module.id))
        _retainedModule(module)
      else
        module,
  ];
}

FractalModule _retainedModule(FractalModule live) {
  final record = retainedBaselineRecord('parameters', live.id);
  final liveParams = {for (final p in live.parameters) p.id: p};
  final retained = retainedDefaultPreset(live.id);
  // The recorded cross-module selections used the #11 opening preset; loads
  // of the original baseline still replay the older explicit state.
  final opening = live.id == 'mandelbrot'
      ? retained.copyWith(
          params: {...retained.params, 'colorScheme': 1},
          view: retained.view.copyWith(pan: Vector2(-0.747, 0.1), zoom: 8),
        )
      : retained;
  return FractalModule(
    id: live.id,
    displayName: live.displayName,
    dimension: live.dimension,
    horizontalOrbitSign: live.horizontalOrbitSign,
    animationCapability: live.animationCapability,
    hidesEffectControls: live.hidesEffectControls,
    shaderAsset: live.shaderAsset,
    defaultPreset: opening,
    builtInPresets: live.builtInPresets,
    setUniforms: live.setUniforms,
    parameters: [
      for (final p in (record['parameters'] as List).cast<Map>())
        FractalParameter(
          id: p['id'] as String,
          label: (_) => p['label_en'] as String,
          type: FractalParamType.values.byName(p['type'] as String),
          min: (p['min'] as num).toDouble(),
          max: (p['max'] as num).toDouble(),
          step: (p['step'] as num).toDouble(),
          defaultValue: p['default'] as Object,
          control: p['control'] == null
              ? null
              : FractalParamControl.values.byName(p['control'] as String),
          options: [
            for (final option in (p['options'] as List).cast<Map>())
              FractalParamOption(
                value: option['value'] as Object,
                label: (_) => option['label_en'] as String,
              ),
          ],
          // These live policy flags are not serialized in parameters.json.
          showInControls: liveParams[p['id']]?.showInControls ?? true,
          preserveOnRandomize:
              liveParams[p['id']]?.preserveOnRandomize ?? false,
        ),
    ],
  );
}

Map<String, Object> _view(FractalViewState view) {
  final pan = view.pan;
  final rotation = view.rotation;
  return {
    'panX': pan.x,
    'panY': pan.y,
    'zoom': view.zoom,
    'rotX': rotation.x,
    'rotY': rotation.y,
    'rotZ': rotation.z,
  };
}

Map<String, Object?> _snapshot(FractalController c) => {
      'module': c.module.id,
      'horizontalOrbitSign': c.module.horizontalOrbitSign,
      'params': c.params,
      'view': _view(c.view),
      'transparentBackground': c.transparentBackground,
      'rotationLocked': c.rotationLocked,
      'effects': {
        'glowEnabled': c.glowEnabled,
        'glowSigma': c.glowSigma,
        'glowIntensity': c.glowIntensity,
        'fluidModeEnabled': c.fluidModeEnabled,
        'fluidStrength': c.fluidStrength,
      },
      'kaleidoscope': {
        'enabled': c.kaleidoscopeEnabled,
        'sectors': c.kaleidoscopeSectors,
        'mirror': c.kaleidoscopeMirror,
        'mirrorMode': c.kaleidoscopeMirrorMode,
        'rotation': c.kaleidoscopeRotation,
      },
      'morph': {
        'previousModuleId': c.previousModuleId,
        'isMorphing': c.isMorphing,
        'progress': c.morphProgress,
      },
      'numberWall': {
        'pending': c.numberWallPending,
        'status': c.numberWallStatus?.name,
      },
    };

// Keep each captured input next to the public call that consumes it. Await
// asynchronous ingress before taking the snapshot; do not pump a timer.
class _Session {
  _Session(this.registry) : controller = FractalController(registry);

  final ModuleRegistry registry;
  final FractalController controller;
  final steps = <Map<String, Object?>>[];

  void _record(String op, Map<String, Object> input, [Object? result]) {
    steps.add({
      'seq': steps.length,
      'op': op,
      'input': input,
      'result': result,
      'state': _snapshot(controller),
    });
  }

  void action(String op, void Function() call,
      [Map<String, Object> input = const {}]) {
    call();
    _record(op, input);
  }

  void select(String id,
      {required bool animate,
      required bool resetView,
      Map<String, Object> initialParams = const {}}) {
    action(
        'selectModule',
        () => controller.selectModule(registry.byId(id),
            animate: animate,
            resetView: resetView,
            initialParams: initialParams),
        {
          'moduleId': id,
          'animate': animate,
          'resetView': resetView,
          'initialParams': initialParams,
        });
  }

  Future<void> load(FractalPreset saved,
      {bool byId = false,
      bool transparentBackground = false,
      bool animateModule = false}) async {
    final result = await controller.loadState(
      module: byId ? null : registry.byId(saved.moduleId),
      moduleId: byId ? saved.moduleId : null,
      params: saved.params,
      view: saved.view,
      transparentBackground: transparentBackground,
      animateModule: animateModule,
    );
    _record(
        'loadState',
        {
          (byId ? 'moduleId' : 'module'): saved.moduleId,
          'params': saved.params,
          'view': _view(saved.view),
          'transparentBackground': transparentBackground,
          'animateModule': animateModule,
        },
        result);
    if (!result)
      throw StateError('Oracle loadState rejected: ${saved.moduleId}');
  }

  Future<void> preset(FractalPreset preset) async {
    await controller.applyPreset(preset);
    _record('applyPreset', {
      'moduleId': preset.moduleId,
      'params': preset.params,
      'view': _view(preset.view),
    });
  }

  void update(String id, Object value) => action('updateParam',
      () => controller.updateParam(id, value), {'id': id, 'value': value});
}

final _editedView = FractalViewState(
  pan: Vector2(0.25, 0.375),
  zoom: 3.0,
  rotation: Vector3(0.1, -0.2, 0.3),
);

Future<Map<String, Object?>> _capture(
  ModuleRegistry registry,
  String id,
  FractalPreset initial,
  Future<void> Function(_Session) run,
) async {
  final session = _Session(registry);
  try {
    await session.load(initial);
    await run(session);
    return {'id': id, 'steps': session.steps};
  } finally {
    session.controller.dispose();
  }
}

Future<void> _exerciseSession(
    _Session s, String id, FractalPreset mandelbrot) async {
  final c = s.controller;
  final retained = s.registry.byId(id).defaultPreset;
  final iterations = id == 'quaternion_julia_3d' ? 9 : 31;
  const palette = 3; // Valid and non-default in all four retained schemas.
  final edited = retained.copyWith(
    params: {
      ...retained.params,
      'iterations': iterations,
      'colorScheme': palette
    },
    view: _editedView,
  );
  s.select(id, animate: false, resetView: false);
  s.select('mandelbrot', animate: false, resetView: false);
  s.select(id, animate: true, resetView: true, initialParams: {
    'iterations': iterations,
  });
  await s.load(edited, transparentBackground: true);
  s.select(id,
      animate: false, resetView: false, initialParams: {'iterations': 1000});
  s.select(id, animate: false, resetView: true);
  await s.load(mandelbrot, byId: true);
  await s.load(edited, byId: true, animateModule: true);
  // Distinguish applying the full preset from leaving the loaded state alone.
  await s.preset(edited.copyWith(
    params: {...edited.params, 'iterations': iterations + 2},
    view: edited.view.copyWith(zoom: 4.0),
  ));
  await s.preset(edited.copyWith(params: {'iterations': iterations}));
  s.update('iterations', iterations + 1);
  s.update('iterations', 1000);
  s.action('resetParams', c.resetParams);
  s.action('resetView', c.resetView);
  for (final zoom in [1.005, 2.0, 16.0, 16.0, 2.0]) {
    s.action('updateZoom', () => c.updateZoom(zoom), {'zoom': zoom});
  }
  // Preserve non-default palette and Mandelbulb variant on seed replay.
  s.update('colorScheme', palette);
  if (id == 'mandelbulb') s.update('fractalType', 1);
  for (final seed in [0, 1, 42]) {
    s.action(
        'randomizeParams',
        () => c.randomizeParams(animate: false, random: Random(seed)),
        {'animate': false, 'seed': seed});
  }
  s.action('setTransparentBackground', () => c.setTransparentBackground(true),
      {'value': true});
  s.action(
      'setRotationLocked', () => c.setRotationLocked(true), {'value': true});
  s.action('setGlowEnabled', () => c.setGlowEnabled(true), {'value': true});
  s.action('setFluidModeEnabled', () => c.setFluidModeEnabled(true),
      {'value': true});
  s.action('setKaleidoscopeEnabled', () => c.setKaleidoscopeEnabled(true),
      {'value': true});
  s.action('resetSession', c.resetSession);
  await s.load(mandelbrot);
}

String _fileHash(File file) =>
    sha256.convert(file.readAsBytesSync()).toString();

Map<String, String> _sourceBindings() {
  final hashes = <String, String>{};
  void visit(String path) {
    if (hashes.containsKey(path)) return;
    final file = File(path);
    hashes[path] = _fileHash(file);
    if (!path.endsWith('.dart')) return;
    final source = file
        .readAsStringSync()
        .replaceAll(RegExp(r'/\*[\s\S]*?\*/|//[^\n]*'), '');
    // Follow the local import/export/part graph, including conditional targets.
    for (final directive
        in RegExp(r'^(?:import|export|part)\s+[^;]+;', multiLine: true)
            .allMatches(source)) {
      for (final match
          in RegExp(r'''['"]([^'"]+)['"]''').allMatches(directive[0]!)) {
        final uri = match[1]!;
        if (uri.startsWith('package:flutter_fractals/')) {
          visit(uri.replaceFirst('package:flutter_fractals/', 'lib/'));
        } else if (!uri.contains(':')) {
          visit(File.fromUri(file.uri.resolve(uri)).path);
        }
      }
    }
  }

  for (final path in [
    'test/migration/module_semantics_oracle_test.dart',
    'test/migration/support/module_semantics_oracle.dart',
    'migration/baseline/parameters.json',
    'migration/baseline/presets.json',
    'pubspec.lock',
    'fdroid/flutter.version',
  ]) {
    visit(path);
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) throw StateError('Select the pinned FLUTTER_ROOT');
  for (final path in [
    'lib/math/random.dart',
    'lib/_internal/vm/lib/math_patch.dart'
  ]) {
    hashes['dart-sdk/$path'] =
        _fileHash(File('$root/bin/cache/dart-sdk/$path'));
  }
  return hashes;
}

/// Capture the current controller with retained presets/schema and no UI input.
Future<Map<String, Object?>> buildModuleSemanticsOracle() async {
  final registry = _RetainedRegistry();
  final mandelbrot = retainedDefaultPreset('mandelbrot');
  final wall = retainedDefaultPreset('number_wall');
  final smallWall = wall.copyWith(params: {
    ...wall.params,
    'prime': '97',
    'rows': 4,
    'columns': 16,
    'columnStart': 3,
  });
  return {
    'schema': 1,
    'kind': 'ordered-module-semantics',
    'runtime': {
      'dart': Platform.version.split(' ').first,
      'flutter': File('fdroid/flutter.version').readAsStringSync().trim(),
      'target': 'Flutter test VM; controller timer animations disabled',
    },
    'source_bindings': _sourceBindings(),
    'scenarios': [
      for (final id in _families) ...[
        await _capture(registry, '$id/session', mandelbrot,
            (s) => _exerciseSession(s, id, mandelbrot)),
        await _capture(registry, '$id/number-wall', smallWall, (s) async {
          s.select(id, animate: true, resetView: false);
          await s.load(smallWall, byId: true);
          s.select(id, animate: false, resetView: true);
        }),
      ],
      for (final id in burningShipDegrees.keys)
        await _capture(registry, 'burning_ship/alias/$id', mandelbrot,
            (s) async {
          final saved = registry.byId(id).defaultPreset;
          final withoutPower = saved.copyWith(
            params: {...saved.params, 'colorScheme': 19}..remove('power'),
            view: _editedView,
          );
          s.select(id, animate: false, resetView: false);
          await s.load(withoutPower, byId: true);
          await s.load(
              withoutPower
                  .copyWith(params: {...withoutPower.params, 'power': 13.25}),
              byId: true);
          await s.preset(withoutPower.copyWith(params: {'iterations': 113}));
        }),
    ],
  };
}

/// Export only to a private, empty scratch directory outside the checkout.
void exportModuleSemanticsOracle(Map<String, Object?> document, String output) {
  if (output.isEmpty) return;
  final directory = Directory(output);
  if (!directory.isAbsolute ||
      output.split(Platform.pathSeparator).contains('..')) {
    throw ArgumentError('Output must be absolute without parent traversal');
  }
  final scratch = Directory.systemTemp.resolveSymbolicLinksSync();
  if (Platform.isLinux && Directory(scratch).statSync().mode & 0x3f != 0) {
    throw ArgumentError('Select a private TMPDIR (mode 0700)');
  }
  final root = Directory.current.resolveSymbolicLinksSync();
  void checkDestination(String resolved) {
    if (resolved == root || resolved.startsWith('$root/')) {
      throw ArgumentError('Output must be outside checkout');
    }
    if (resolved != scratch && !resolved.startsWith('$scratch/')) {
      throw ArgumentError('Output must be within private TMPDIR');
    }
  }

  // Check the nearest existing ancestor before creating any directories.
  var ancestor = directory;
  while (!ancestor.existsSync()) {
    ancestor = ancestor.parent;
  }
  checkDestination(ancestor.resolveSymbolicLinksSync());
  directory.createSync(recursive: true);
  final resolved = directory.resolveSymbolicLinksSync();
  checkDestination(resolved);
  if (directory.listSync().isNotEmpty) throw StateError('Output must be empty');
  File('$resolved/module-semantics.json')
      .writeAsStringSync(canonicalJson(document));
}
