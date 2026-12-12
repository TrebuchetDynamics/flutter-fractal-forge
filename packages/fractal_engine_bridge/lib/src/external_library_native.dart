import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

/// Apple builds link the bridge into the executable instead of shipping a dylib.
ExternalLibrary? appleProcessLibrary() => Platform.isMacOS || Platform.isIOS
    ? ExternalLibrary.process(iKnowHowToUseIt: true)
    : null;
