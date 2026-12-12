import 'package:flutter/foundation.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart'
    show EngineSnapshot;

export 'package:fractal_engine_bridge/fractal_engine_bridge.dart'
    show EngineSnapshot, ViewState;

import 'rust_engine_loader_stub.dart'
    if (dart.library.io) 'rust_engine_loader_native.dart' as platform;

/// Only the probe crosses this seam. Rendering/state stay with the legacy owner.
abstract interface class RustEngineBridge {
  String engineVersion();
  RustEngineSession createEngine();
}

abstract interface class RustEngineSession {
  bool get rendering;
  EngineSnapshot snapshot();
  void shutdown();
}

class RustEngineAdapter {
  RustEngineAdapter._(this.version, this._session);

  final String version;
  final RustEngineSession _session;
  bool _closed = false;

  static const _enabled = bool.fromEnvironment('RUST_CORE', defaultValue: true);

  /// Whether the native bridge is enabled on a platform that bundles it.
  static bool isAvailable({
    bool enabled = _enabled,
    bool isWeb = kIsWeb,
    TargetPlatform? targetPlatform,
  }) {
    final target = targetPlatform ?? defaultTargetPlatform;
    return enabled &&
        !kIsWeb &&
        !isWeb &&
        (target == TargetPlatform.linux ||
            target == TargetPlatform.android ||
            target == TargetPlatform.windows ||
            target == TargetPlatform.macOS);
  }

  /// Opens a probe session, or returns null without loading native code.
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
    final bridge = await (loader ?? platform.loadRustEngine)();
    final version = bridge.engineVersion();
    return RustEngineAdapter._(version, bridge.createEngine());
  }

  bool get rendering {
    if (_closed) throw StateError('Rust engine session is closed');
    return _session.rendering;
  }

  EngineSnapshot snapshot() {
    if (_closed) throw StateError('Rust engine session is closed');
    return _session.snapshot();
  }

  void shutdown() {
    if (_closed) return;
    _session.shutdown();
    _closed = true;
  }
}
