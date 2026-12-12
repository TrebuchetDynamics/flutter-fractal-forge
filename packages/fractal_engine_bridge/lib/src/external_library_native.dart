import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

/// macOS links the bridge into the executable instead of shipping a dylib.
ExternalLibrary? macOSProcessLibrary() =>
    Platform.isMacOS ? ExternalLibrary.process(iKnowHowToUseIt: true) : null;
