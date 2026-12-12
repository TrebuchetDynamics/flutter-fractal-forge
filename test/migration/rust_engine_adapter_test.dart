import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/services/engine/rust_engine_adapter.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/features/renderer/policy/backend_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rustCore = bool.fromEnvironment('RUST_CORE', defaultValue: true);

  for (final platform in [TargetPlatform.linux, TargetPlatform.android]) {
    test('$platform loads Rust by default', () async {
      var loads = 0;
      final adapter = await RustEngineAdapter.create(
        targetPlatform: platform,
        loader: () async {
          loads++;
          return _Bridge();
        },
      );
      expect(adapter != null, rustCore);
      expect(loads, rustCore ? 1 : 0);
      adapter?.shutdown();
    });
  }

  test('Web follows RUST_CORE regardless of the host OS', () async {
    var loads = 0;
    final adapter = await RustEngineAdapter.create(
      isWeb: true,
      targetPlatform: TargetPlatform.iOS,
      loader: () async {
        loads++;
        return _Bridge();
      },
    );
    expect(
      RustEngineAdapter.isAvailable(
        isWeb: true,
        targetPlatform: TargetPlatform.iOS,
      ),
      rustCore,
    );
    expect(adapter != null, rustCore);
    expect(loads, rustCore ? 1 : 0);
    adapter?.shutdown();
  });

  Future<RustEngineBridge> forbiddenLoader() async =>
      throw StateError('bridge load must not happen');

  test('Windows loads by default unless built with RUST_CORE=false', () async {
    const optedOut = String.fromEnvironment('RUST_CORE') == 'false';
    final bridge = _Bridge();
    final adapter = await RustEngineAdapter.create(
      targetPlatform: TargetPlatform.windows,
      loader: optedOut ? forbiddenLoader : () async => bridge,
    );
    if (optedOut) {
      expect(adapter, isNull);
    } else {
      expect(adapter?.version, '0.1.0');
      expect(bridge.sessions, hasLength(1));
      adapter!.shutdown();
    }
  });

  for (final platform in [TargetPlatform.macOS, TargetPlatform.iOS]) {
    test(
      '${platform.name} loads by default unless built with RUST_CORE=false',
      () async {
        const optedOut = String.fromEnvironment('RUST_CORE') == 'false';
        final bridge = _Bridge();
        final adapter = await RustEngineAdapter.create(
          targetPlatform: platform,
          loader: optedOut ? forbiddenLoader : () async => bridge,
        );
        if (optedOut) {
          expect(adapter, isNull);
        } else {
          expect(adapter?.version, '0.1.0');
          expect(bridge.sessions, hasLength(1));
          adapter!.shutdown();
        }
      },
    );
  }

  test('explicit opt-out never loads Rust on Linux or Web', () async {
    expect(
      await RustEngineAdapter.create(
        enabled: false,
        targetPlatform: TargetPlatform.linux,
        loader: forbiddenLoader,
      ),
      isNull,
    );
    expect(
      await RustEngineAdapter.create(
        enabled: false,
        isWeb: true,
        targetPlatform: TargetPlatform.linux,
        loader: forbiddenLoader,
      ),
      isNull,
    );
    expect(
      const RendererBackendPolicy().decide(_legacyInput).backend,
      RendererBackend.gpu,
    );
  });

  test('TargetPlatform.fuchsia never loads Rust even when enabled', () async {
    expect(
      await RustEngineAdapter.create(
        enabled: true,
        targetPlatform: TargetPlatform.fuchsia,
        loader: forbiddenLoader,
      ),
      isNull,
    );
  });

  test('sessions expose version/capabilities, close once and remain isolated',
      () async {
    final bridge = _Bridge();
    final first = (await RustEngineAdapter.create(
      enabled: true,
      targetPlatform: TargetPlatform.linux,
      loader: () async => bridge,
    ))!;
    final second = (await RustEngineAdapter.create(
      enabled: true,
      targetPlatform: TargetPlatform.linux,
      loader: () async => bridge,
    ))!;
    expect(first.version, '0.1.0');
    expect(first.rendering, isFalse);
    final snapshot = first.snapshot();
    expect(snapshot, first.snapshot());
    expect(snapshot.revision, BigInt.zero);
    expect(
        snapshot.view,
        const ViewState(
            centerX: 0,
            centerY: 0,
            zoom: 1,
            rotationX: 0,
            rotationY: 0,
            rotationZ: 0));
    expect(snapshot.sessionId, isNot(second.snapshot().sessionId));
    first.shutdown();
    first.shutdown();
    expect(bridge.sessions.first.shutdowns, 1);
    expect(() => first.rendering, throwsStateError);
    expect(() => first.snapshot(), throwsStateError);
    expect(second.rendering, isFalse);
    second.shutdown();
  });

  test('bridge failures stay visible, without changing renderer selection',
      () async {
    final failure = StateError('native library unavailable');
    await expectLater(
      RustEngineAdapter.create(
        enabled: true,
        targetPlatform: TargetPlatform.linux,
        loader: () async => throw failure,
      ),
      throwsA(same(failure)),
    );
    final bridge = _Bridge();
    final adapter = (await RustEngineAdapter.create(
      enabled: true,
      targetPlatform: TargetPlatform.linux,
      loader: () async => bridge,
    ))!;
    bridge.sessions.single.failure = failure;
    expect(() => adapter.rendering, throwsA(same(failure)));
    expect(() => adapter.snapshot(), throwsA(same(failure)));
    adapter.shutdown();
    expect(const RendererBackendPolicy().decide(_legacyInput).backend,
        RendererBackend.gpu);
  });
}

const _legacyInput = BackendPolicyInput(
  isAndroid: false,
  isWeb: false,
  isEmulator: false,
  userMode: RendererBackendMode.auto,
  gpuHealthFailed: false,
  deepZoomNeedsCpu: false,
  dimension: FractalDimension.twoD,
);

class _Bridge implements RustEngineBridge {
  final sessions = <_Session>[];
  @override
  String engineVersion() => '0.1.0';
  @override
  RustEngineSession createEngine() {
    final session = _Session(sessions.length + 1);
    sessions.add(session);
    return session;
  }
}

class _Session implements RustEngineSession {
  _Session(this.id);
  final int id;
  @override
  EngineSnapshot snapshot() {
    if (failure != null) throw failure!;
    return EngineSnapshot(
        sessionId: BigInt.from(id),
        revision: BigInt.zero,
        view: const ViewState(
            centerX: 0,
            centerY: 0,
            zoom: 1,
            rotationX: 0,
            rotationY: 0,
            rotationZ: 0));
  }

  int shutdowns = 0;
  Object? failure;
  @override
  bool get rendering {
    if (failure != null) throw failure!;
    return false;
  }

  @override
  void shutdown() => shutdowns++;
}
