import 'package:flutter/foundation.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart' as rust;

export 'package:fractal_engine_bridge/fractal_engine_bridge.dart'
    show EngineSnapshot, ViewState;

/// Only the probe crosses this seam. Rendering/state stay with the legacy owner.
abstract interface class RustEngineBridge {
  String engineVersion();
  RustEngineSession createEngine();
}

abstract interface class RustEngineSession {
  bool get rendering;
  rust.EngineSnapshot snapshot();
  void shutdown();
}

class RustEngineAdapter {
  RustEngineAdapter._(this.version, this._session);

  final String version;
  final RustEngineSession _session;
  bool _closed = false;

  static const _enabled = bool.fromEnvironment('RUST_CORE', defaultValue: true);

  /// Whether the Rust bridge is enabled on a platform that bundles it.
  static bool isAvailable({
    bool enabled = _enabled,
    bool isWeb = kIsWeb,
    TargetPlatform? targetPlatform,
  }) {
    final target = targetPlatform ?? defaultTargetPlatform;
    return enabled &&
        (isWeb ||
            target == TargetPlatform.linux ||
            target == TargetPlatform.android ||
            target == TargetPlatform.windows ||
            target == TargetPlatform.macOS ||
            target == TargetPlatform.iOS);
  }

  /// Opens a probe session, or returns null without loading the bridge.
  static Future<RustEngineAdapter?> create({
    bool enabled = _enabled,
    bool isWeb = kIsWeb,
    TargetPlatform? targetPlatform,
    Future<RustEngineBridge> Function()? loader,
  }) async {
    if (!isAvailable(
      enabled: enabled,
      isWeb: isWeb,
      targetPlatform: targetPlatform,
    )) {
      return null;
    }
    final bridge = await (loader ?? _loadRustEngine)();
    final version = bridge.engineVersion();
    return RustEngineAdapter._(version, bridge.createEngine());
  }

  bool get rendering {
    if (_closed) throw StateError('Rust engine session is closed');
    return _session.rendering;
  }

  rust.EngineSnapshot snapshot() {
    if (_closed) throw StateError('Rust engine session is closed');
    return _session.snapshot();
  }

  void shutdown() {
    if (_closed) return;
    _session.shutdown();
    _closed = true;
  }
}

/// Initializes FRB's native library or WebAssembly transport for this platform.
Future<RustEngineBridge> _loadRustEngine() async {
  await rust.initializeRustEngineBridge();
  return _Bridge();
}

class _Bridge implements RustEngineBridge {
  @override
  String engineVersion() => rust.engineVersion();

  @override
  RustEngineSession createEngine() => _Session(rust.createEngine());
}

class _Session implements RustEngineSession {
  _Session(this._engine);
  final rust.EngineHandle _engine;

  @override
  bool get rendering => false;

  @override
  rust.EngineSnapshot snapshot() => rust.engineSnapshot(engine: _engine);

  @override
  void shutdown() => _engine.dispose();
}
