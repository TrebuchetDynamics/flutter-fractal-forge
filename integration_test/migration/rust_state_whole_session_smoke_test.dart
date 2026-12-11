// Diagnostic fixture: qualification requires source-bound official native runs.
import 'dart:convert';
import 'dart:io';

// Fixture only: reuse flutter_test's already locked crypto dependency.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:flutter_fractals/core/services/engine/rust_engine_adapter.dart';
import 'package:flutter_fractals/core/services/engine/rust_state_session_adapter.dart';
import 'package:flutter_fractals/core/services/engine/rust_state_session_backend_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart' as n;
import 'package:integration_test/integration_test.dart';

// Calculated from actual run_state_session_smoke.py --session projections.
const _projectedHashes = {
  'modules': '3d99b11df39cdc3e2b3f9346070c2e0085bfd94c093b7c82c05becf1928ef718',
  'parameters':
      '8b70a4573020cd546a40c348883cec0227b4df3c2fd6f2af51c15b90e72b573e',
  'presets': '9681fb15074f41b7db79981240da8b6bd233f581315e62ede3224c1be49a2066',
  'capabilities':
      '6b0c7a398744451ed1e94e3b8f4dcca42869dd91db5023f86df3c6dc91b87061',
};

String _decode(String kind, String encoded) {
  if (encoded.isEmpty) throw FormatException('Missing STATE_SESSION_$kind');
  final bytes = zlib.decode(base64.decode(encoded));
  if (sha256.convert(bytes).toString() != _projectedHashes[kind]) {
    throw FormatException('Tampered STATE_SESSION_$kind');
  }
  return utf8.decode(bytes);
}

Map<String, String> _inputs() => {
      'modules': _decode(
          'modules', const String.fromEnvironment('STATE_SESSION_MODULES')),
      'parameters': _decode('parameters',
          const String.fromEnvironment('STATE_SESSION_PARAMETERS')),
      'presets': _decode(
          'presets', const String.fromEnvironment('STATE_SESSION_PRESETS')),
      'capabilities': _decode('capabilities',
          const String.fromEnvironment('STATE_SESSION_CAPABILITIES')),
    };

void _accepted(SessionResult result) {
  expect(result.admission, SessionAdmission.accepted,
      reason: '${result.error}');
}

Future<SessionWorkRead> _terminal(
    RustStateSessionAdapter adapter, String operation) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  SessionResult? last;
  while (DateTime.now().isBefore(deadline)) {
    last = await adapter.poll().timeout(const Duration(seconds: 5),
        onTimeout: () => throw StateError(
            '$operation poll stalled: ${adapter.checkpoint?.data}'));
    _accepted(last);
    final work = last.work!;
    if (work.phase == StateWorkPhase.finished ||
        work.phase == StateWorkPhase.cancelled) {
      // Completed service entries cannot be used as replacement tickets.
      adapter.cancelWork();
      return work;
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  throw StateError(
      '$operation timed out: phase=${last?.work?.phase} error=${last?.error} checkpoint=${adapter.checkpoint?.data}');
}

const _view =
    StateView(zoom: 2, panX: 0.5, panY: -0.5, rotX: 0, rotY: 0, rotZ: 0);

StateView _camera(double zoom,
        {double panX = 0,
        double panY = 0,
        double rotX = 0,
        double rotY = 0,
        double rotZ = 0}) =>
    StateView(
        zoom: zoom, panX: panX, panY: panY, rotX: rotX, rotY: rotY, rotZ: rotZ);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
      'real whole Session transport, independent timelines and scheduled work',
      (tester) async {
    expect(const bool.fromEnvironment('RUST_CORE'), isTrue);
    expect(
        await RustStateSessionAdapter.create(
            loader: () async => throw StateError('default-off loaded')),
        isNull);
    final inputs = _inputs();
    final engine = (await RustEngineAdapter.create())!;
    addTearDown(engine.shutdown);
    expect(engine.rendering, isFalse);
    // Bind the library actually mapped by the future official native run.
    final mappings = File('/proc/self/maps')
        .readAsLinesSync()
        .where((line) => line.trim().endsWith('/libfractal_bridge.so'));
    expect(mappings, isNotEmpty);
    final library = mappings.first.trim().split(RegExp(r'\s+')).last;
    // ignore: avoid_print
    print(
        'Loaded Rust SO: $library sha256=${sha256.convert(File(library).readAsBytesSync())} rendering=${engine.rendering}');
    final service = n.StateWorkService();
    addTearDown(service.dispose);
    final adapter = (await RustStateSessionAdapter.create(
        enabled: true,
        loader: () async => createRustStateSessionBackend(
            service: service,
            modules: inputs['modules']!,
            parameters: inputs['parameters']!,
            presets: inputs['presets']!,
            capabilities: inputs['capabilities']!,
            moduleId: 'mandelbrot')))!;
    addTearDown(adapter.dispose);
    final id = adapter.checkpoint!.sessionId;
    expect(id, isA<BigInt>());
    expect(adapter.checkpoint!.revision, BigInt.zero);
    Future<SessionResult> apply(SessionAction action) async {
      final before = adapter.checkpoint!;
      final result = await adapter.apply(action);
      _accepted(result);
      expect(adapter.checkpoint!.sessionId, id);
      expect(
          adapter.checkpoint!.revision, greaterThanOrEqualTo(before.revision));
      return result;
    }

    Future<void> commands(List<SessionCommand> values,
            {bool animate = false}) =>
        apply(SessionAction.commands(values, animate: animate));
    var sequence = BigInt.zero;
    Future<SessionResult> physical(List<SessionInput> values,
            {StateViewport viewport =
                const StateViewport(width: 400, height: 300)}) =>
        apply(SessionAction.physical([
          for (final input in values)
            SessionEvent(
                sequence: sequence += BigInt.one,
                consumed: false,
                sourceUs: sequence.toInt() * 10000,
                input: input)
        ], viewport: viewport));
    final initialView = adapter.checkpoint!.data['view'] as StateView;
    await physical([SessionInput.wheel(localX: 200, localY: 150, dy: -120)]);
    expect((adapter.checkpoint!.data['view'] as StateView).zoom,
        greaterThan(initialView.zoom));
    SessionInput pointer(StatePointerPhase phase, double x) =>
        SessionInput.pointer(
            id: BigInt.parse('9007199254740993'),
            localX: x,
            localY: 150,
            phase: phase,
            kind: StatePointerKind.mouse,
            buttons: BigInt.one);
    final beforeDrag = adapter.checkpoint!.data['view'] as StateView;
    await physical([
      pointer(StatePointerPhase.down, 200),
      pointer(StatePointerPhase.move, 240),
      pointer(StatePointerPhase.up, 240)
    ]);
    expect((adapter.checkpoint!.data['view'] as StateView).panX,
        isNot(beforeDrag.panX));
    final generation = adapter.checkpoint!.data['physicalGeneration'] as BigInt;
    await physical([
      SessionInput.pump(generation: generation, deltaUs: 0),
      SessionInput.pump(generation: generation, deltaUs: 16000)
    ]);
    final lastGood = adapter.checkpoint;
    final rejected = await adapter.apply(SessionAction.commands(
        [SessionCommand.unsupported('native-fixture-rejection')]));
    expect(rejected.admission, SessionAdmission.rejected);
    expect(identical(adapter.checkpoint, lastGood), isTrue);

    await commands([SessionCommand.selectModule('julia', resetView: false)],
        animate: true);
    expect(adapter.morphToken, isNotNull);
    final morphProgress = adapter.checkpoint!.data['morphProgress'];
    await apply(SessionAction.startSeededParams(-42));
    final oldParam = adapter.paramToken;
    await apply(SessionAction.startSeededParams(-43));
    expect(identical(oldParam, adapter.paramToken), isFalse);
    expect(adapter.checkpoint!.data['morphProgress'], morphProgress);
    final param = adapter.paramToken!;
    final beforeTick = adapter.checkpoint!.revision;
    await apply(SessionAction.tickParams(param));
    expect(adapter.checkpoint!.revision, beforeTick + BigInt.one);
    expect(adapter.checkpoint!.data['isMorphing'], isTrue);
    await apply(SessionAction.cancelParams(param));
    await commands(
        [SessionCommand.selectModule('mandelbrot', resetView: false)],
        animate: true);
    expect(adapter.checkpoint!.data['previousModuleId'], 'julia');
    for (var i = 0; i < 36; i++) {
      await apply(SessionAction.tickMorph(adapter.morphToken!));
    }
    expect(adapter.checkpoint!.data['isMorphing'], isFalse);
    await commands([
      SessionCommand.load(
          moduleId: 'julia',
          params: {'iterations': const SessionValue.number('160')},
          view: _view,
          transparent: true),
      SessionCommand.glowEnabled(true),
      SessionCommand.glowSigma(2.5),
      SessionCommand.fluidStrength(0.25),
    ]);
    final loaded = adapter.checkpoint!;
    expect(((loaded.data['params'] as Map)['iterations'] as SessionValue).value,
        '160');
    expect(loaded.data['view'], _view);
    expect(loaded.data['transparentBackground'], isTrue);
    expect((loaded.data['effects'] as Map)['glowSigma'], 2.5);
    expect(loaded.hiddenOwners, isNotEmpty);
    expect(() => loaded.data['moduleId'] = 'bad', throwsUnsupportedError);

    StateView camera() => adapter.checkpoint!.data['view'] as StateView;
    Map<String, num> numericParams() => {
          for (final entry
              in (adapter.checkpoint!.data['params'] as Map).entries)
            entry.key as String:
                num.parse((entry.value as SessionValue).value.toString()),
        };
    void stageC(String scenario, String step, String module,
        {StateView? view, Map<String, num>? params}) {
      final checkpoint = adapter.checkpoint!;
      final actualModule = checkpoint.data['moduleId'];
      final actualView = camera();
      final actualParams = numericParams();
      final label = '$scenario $step';
      expect(actualModule, module, reason: label);
      if (view != null) {
        expect(actualView, view, reason: label);
      }
      if (params != null) {
        expect(actualParams, params, reason: label);
      }
      // ignore: avoid_print
      print('Stage C $label accepted: module=$actualModule '
          'zoom=${actualView.zoom} pan=(${actualView.panX}, ${actualView.panY}) '
          'rotation=(${actualView.rotX}, ${actualView.rotY}, ${actualView.rotZ}) '
          'params=$actualParams');
    }

    final neutral = _camera(1);
    final orbitDefault = _camera(1, rotX: 0.3, rotY: -0.4);
    final shipDefault = _camera(0.35, panX: -0.5);
    for (final (module, selected, orbitSign, randomized, reset) in [
      // module-semantics.json: mandelbulb/session, seq 1, 20–23, 30.
      (
        'mandelbulb',
        orbitDefault,
        -1,
        {
          'bailout': 7.4,
          'colorScheme': 3,
          'fractalType': 1,
          'iterations': 100,
          'power': 7.8,
          'steps': 173,
        },
        orbitDefault
      ),
      // module-semantics.json: quaternion_julia_3d/session, seq 1, 20–22, 29.
      (
        'quaternion_julia_3d',
        orbitDefault,
        1,
        {
          'bailout': 7.4,
          'c0': 0.12,
          'c1': -0.44,
          'c2': 0.51,
          'c3': -0.39,
          'colorScheme': 3,
          'iterations': 14,
          'power': 2.4,
          'steps': 173,
          'variant': 2,
        },
        neutral
      ),
      // module-semantics.json: gaussian_prime_lattice/session, seq 1, 20–22, 29.
      (
        'gaussian_prime_lattice',
        _camera(1.4511764705882353),
        0,
        {
          'bailout': 3.9,
          'colorScheme': 3,
          'iterations': 22,
          'mode': 0,
          'scale': 29,
        },
        neutral
      ),
      // module-semantics.json: burning_ship/session, seq 1, 20–22, 29.
      (
        'burning_ship',
        shipDefault,
        0,
        {
          'bailout': 3.9,
          'colorScheme': 3,
          'iterations': 438,
          'power': 5.5,
        },
        shipDefault
      ),
    ]) {
      final scenario = '$module/session';
      await commands([SessionCommand.selectModule(module, resetView: false)]);
      stageC(scenario, 'selectModule', module, view: selected);

      // Raw checkpoints are in physical-events.json, not module-semantics.json:
      // fling/{mandelbulb,quaternion_julia_3d,mandelbrot}/16667, seq 12.
      // The 2D families share the ordinary viewer drag/wheel camera handler.
      const viewport = StateViewport(width: 300, height: 240);
      await commands([SessionCommand.view(_camera(10), adaptive: false)]);
      SessionInput touch(StatePointerPhase phase, double x, double y) =>
          SessionInput.pointer(
              id: BigInt.one,
              localX: x,
              localY: y,
              phase: phase,
              kind: StatePointerKind.touch,
              buttons:
                  phase == StatePointerPhase.up ? BigInt.zero : BigInt.one);
      await physical([
        touch(StatePointerPhase.down, 80, 80),
        for (var i = 0; i < 8; i++)
          touch(StatePointerPhase.move, 110.0 + 15 * i, 95.0 + 5 * i),
        touch(StatePointerPhase.up, 215, 130),
      ], viewport: viewport);
      if (orbitSign != 0) {
        expect(camera().rotX, closeTo(-0.6544984694978736, 1e-12),
            reason: scenario);
        expect(camera().rotY, closeTo(orbitSign * 1.413716694115407, 1e-12),
            reason: scenario);
      } else {
        expect(camera().panX, closeTo(-0.056249999999999994, 1e-12),
            reason: scenario);
        expect(camera().panY, closeTo(-0.020833333333333332, 1e-12),
            reason: scenario);
      }
      stageC(scenario, 'drag', module);
      // physical-events.json: wheel/{mandelbulb,mandelbrot}, seq 1.
      await physical([SessionInput.wheel(localX: 200, localY: 90, dy: -200)],
          viewport: viewport);
      expect(camera().zoom, closeTo(12.214027581601698, 1e-12),
          reason: scenario);
      stageC(scenario, 'wheel', module);

      if (module == 'gaussian_prime_lattice') {
        // mode=0 (Explore) in gaussian_prime_lattice/session, seq 1.
        // physical-events.json: viewer-keys/mandelbrot, seq 1, is the shared
        // Explore handler; viewer-keys/gaussian_prime_lattice records Walk.
        expect(numericParams()['mode'], 0, reason: scenario);
        await commands([
          SessionCommand.view(_camera(10, rotZ: 1.5707963267948966),
              adaptive: false)
        ]);
        final routed = await physical([
          SessionInput.focus(StateFocus.canvas),
          SessionInput.key(StateKey.left, StateKeyPhase.down),
        ], viewport: const StateViewport(width: 800, height: 600));
        expect(routed.reply!.keys, [n.StateKeyDisposition.handled]);
        expect(camera().panX, closeTo(-4.898587196589413e-18, 1e-12));
        expect(camera().panY, 0.08);
        stageC(scenario, 'Explore left (handled)', module);
      }

      await commands([
        SessionCommand.view(_camera(2), adaptive: false),
        SessionCommand.param('colorScheme', const SessionValue.number('3')),
        if (module == 'mandelbulb')
          SessionCommand.param('fractalType', const SessionValue.number('1')),
      ]);
      await apply(SessionAction.randomize(1));
      stageC(scenario, 'randomize seed=1', module,
          view: _camera(2), params: randomized);
      await commands([SessionCommand.resetSession()]);
      stageC(scenario, 'resetSession', module, view: reset);
    }

    // module-semantics.json: burning_ship/alias/burning_ship_power4, seq 1–2.
    const alias = 'burning_ship_power4';
    const aliasScenario = 'burning_ship/alias/$alias';
    await commands(
        [SessionCommand.selectModule('mandelbrot', resetView: false)]);
    await commands([SessionCommand.selectModule(alias, resetView: false)]);
    stageC(aliasScenario, 'selectModule', 'burning_ship',
        view: _camera(0.8335294117647059,
            panX: -0.4882352941176471, panY: -0.06666666666666665),
        params: {
          'bailout': 4,
          'colorScheme': 0,
          'iterations': 200,
          'power': 4
        });
    await commands([
      SessionCommand.load(
          moduleId: alias,
          params: const {
            'bailout': SessionValue.number('4'),
            'colorScheme': SessionValue.number('19'),
            'iterations': SessionValue.number('200'),
          },
          view: _camera(3,
              panX: 0.25, panY: 0.375, rotX: 0.1, rotY: -0.2, rotZ: 0.3),
          transparent: false),
    ]);
    stageC(aliasScenario, 'loadState', 'burning_ship',
        view: _camera(3,
            panX: 0.25, panY: -0.375, rotX: 0.1, rotY: -0.2, rotZ: 0.3),
        params: {
          'bailout': 4,
          'colorScheme': 19,
          'iterations': 200,
          'power': 4
        });

    // Wall module ingress itself is deferred; do not bypass the shared service.
    _accepted(await adapter.schedule(
        SessionWork.wall(SessionCommand.selectModule('number_wall', params: {
      'prime': const SessionValue.text('101'),
    }))));
    final wall = await _terminal(adapter, 'wall prime 101');
    expect(wall.phase, StateWorkPhase.finished);
    expect(wall.verifiedPrime, isTrue);
    expect(adapter.checkpoint!.data['numberWallFrame'], isNotNull);
    final retainedWall = adapter.checkpoint!;
    _accepted(await adapter
        .schedule(SessionWork.wall(SessionCommand.numberWallPrime('100'))));
    final composite = await _terminal(adapter, 'wall composite 100');
    expect(composite.verifiedPrime, isFalse);
    expect(composite.wallStatus, StateNumberWallStatus.composite);
    _accepted(await adapter.schedule(SessionWork.wall(
        SessionCommand.numberWallPrime(
            '170141183460469231731687303715884105727'),
        maxTrialDivisions: 1000000)));
    adapter.cancelWork();
    expect((await adapter.poll()).admission, SessionAdmission.rejected);

    // Cancellation revokes the ticket, not a revision already committed by begin.
    // Reconcile under the Session mutex before submitting the next mutation.
    _accepted(await adapter.refresh());

    // Keep the module's typed default camera; legacy reset clears trajectory.
    await commands(
        [SessionCommand.selectModule('thomas_attractor', resetView: false)]);
    _accepted(await adapter.schedule(const SessionWork.trajectory()));
    final trajectory = await _terminal(adapter, 'trajectory');
    expect(trajectory.phase, StateWorkPhase.finished);
    expect(adapter.checkpoint!.data['trajectoryStatus'],
        StateTrajectoryStatus.success);
    final frame = adapter.checkpoint!.data['trajectoryFrame'] as Map;
    expect(frame['sessionId'], id);
    expect(
        frame['settingsGeneration'], adapter.checkpoint!.trajectoryGeneration);
    expect(frame['points'], isNotEmpty);
    _accepted(await adapter.schedule(const SessionWork.trajectory()));
    adapter.cancelWork();
    expect((await adapter.poll()).admission, SessionAdmission.rejected);
    final retained = adapter.checkpoint!;
    await adapter.dispose();
    await adapter.dispose();
    expect((await adapter.refresh()).admission, SessionAdmission.closed);
    expect(identical(adapter.checkpoint, retained), isTrue);
    expect(loaded.data['view'], _view);
    expect(retainedWall.data['numberWallFrame'], isNotNull);
    expect(frame['points'], isNotEmpty);

    // Reuse existing fixed native u64 fixture outputs, not lossy double inputs.
    final source = n.StateSession(
        modules: inputs['modules']!,
        parameters: inputs['parameters']!,
        presets: inputs['presets']!,
        capabilities: inputs['capabilities']!,
        moduleId: 'mandelbrot');
    addTearDown(() async {
      await source.shutdownAsync();
      source.dispose();
    });
    final snapshot = await source.snapshotAsync();
    addTearDown(snapshot.dispose);
    final counters = snapshot.debugU64Fixtures();
    for (final counter in counters) {
      addTearDown(counter.dispose);
    }
    await source.shutdownAsync();
    expect(counters.map((s) => [s.sessionId(), s.revision()]), [
      [BigInt.parse('9007199254740993'), BigInt.parse('18446744073709551614')],
      [
        BigInt.parse('18446744073709551614'),
        BigInt.parse('18446744073709551615')
      ],
    ]);
  });
}
