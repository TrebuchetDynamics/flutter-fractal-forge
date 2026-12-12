import 'package:fractal_engine_bridge/fractal_engine_bridge.dart' as rust;

import 'rust_engine_adapter.dart';

/// Initializes FRB's native library or WebAssembly transport for this platform.
Future<RustEngineBridge> loadRustEngine() async {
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
  void shutdown() {
    _engine.dispose();
  }
}
