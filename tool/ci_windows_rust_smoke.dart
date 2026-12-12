import 'package:fractal_engine_bridge/fractal_engine_bridge.dart' as native;

// Compiled beside the app so the default loader finds the installed DLL the
// same way it does for the Windows runner, without launching a window.
Future<void> main() async {
  await native.initializeRustEngineBridge();
  final version = native.engineVersion();
  if (version != '0.1.0') {
    throw StateError('Expected Rust engine version 0.1.0, got $version');
  }
  final engine = native.createEngine();
  try {
    final snapshot = native.engineSnapshot(engine: engine);
    if (snapshot.revision != BigInt.zero) {
      throw StateError('Expected a new Rust engine session at revision zero');
    }
  } finally {
    engine.dispose();
  }
  print(version);
}
