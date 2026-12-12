import 'src/external_library_stub.dart'
    if (dart.library.io) 'src/external_library_native.dart';
import 'src/rust/frb_generated.dart';

export 'src/rust/api.dart';
export 'src/rust/frb_generated.dart' show RustLib, RustLibApi;

Future<void>? _initialization;

/// Share FRB's transport, never an Engine session.
Future<void> initializeRustEngineBridge() =>
    _initialization ??
    (RustLib.instance.initialized
        ? Future.value()
        : (_initialization =
            RustLib.init(externalLibrary: appleProcessLibrary())));
