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

  /// Whether this platform bundles and should use the Rust bridge.
  static bool isEnabled({bool? enabled, bool isWeb = kIsWeb}) {
    if (kIsWeb || isWeb) return false;
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows =>
        enabled ?? const bool.fromEnvironment('RUST_CORE', defaultValue: true),
      TargetPlatform.linux || TargetPlatform.android =>
        enabled ?? const bool.fromEnvironment('RUST_CORE'),
      _ => false,
    };
  }

  static Future<RustEngineAdapter?> create({
    bool? enabled,
    bool isWeb = kIsWeb,
    Future<RustEngineBridge> Function()? loader,
  }) async {
    if (!isEnabled(enabled: enabled, isWeb: isWeb)) return null;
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
