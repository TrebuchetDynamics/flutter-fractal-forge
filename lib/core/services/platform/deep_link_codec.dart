import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_fractals/core/models/attractor_trajectory_settings.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:vector_math/vector_math_64.dart';

/// A camera keyframe reconstructed against the link's main state.
typedef DeepLinkKeyframe = ({
  FractalViewState view,
  Map<String, Object> params
});

/// The ordered camera points and duration carried by a share link.
typedef DeepLinkLoop = ({Duration duration, List<DeepLinkKeyframe> points});

/// Parsed deep link data containing fractal configuration.
///
/// This class represents the configuration extracted from a deep link URL
/// like `fractalforge://view?type=mandelbrot&zoom=10&x=0.5`.
///
/// {@category Services}
class DeepLinkData {
  /// The fractal module ID (e.g., 'mandelbrot', 'julia', 'mandelbulb').
  final String type;

  /// Explicit trajectory settings from the link, if present and valid.
  final OrbitTrajectorySettings? trajectory;

  /// The camera loop, if the optional payload was present and valid.
  late final DeepLinkLoop? loop;

  /// The legacy zoom parameter. [toViewState] can use a higher deep zoom.
  final double? zoom;

  /// Pan X coordinate (2D fractals).
  final double? x;

  /// Pan Y coordinate (2D fractals).
  final double? y;

  /// Rotation X angle in radians (3D fractals).
  final double? rotX;

  /// Rotation Y angle in radians (3D fractals).
  final double? rotY;

  /// Rotation Z angle in radians (3D fractals).
  final double? rotZ;

  /// Number of iterations.
  final int? iterations;

  /// Bailout radius.
  final double? bailout;

  /// Color scheme index.
  final int? colorScheme;

  /// Power parameter (for fractals like Mandelbulb).
  final double? power;

  /// Julia set real constant (c.x) from the public `juliaX` URL alias.
  final double? juliaX;

  /// Julia set imaginary constant (c.y) from the public `juliaY` URL alias.
  final double? juliaY;

  /// Runtime parameters from `p.*`, readable `param.*`, or the legacy `p` payload.
  final Map<String, Object> extraParams;

  /// Transparent background export/rendering flag.
  final bool? transparentBackground;

  /// Whether gesture-based 3D rotation is locked.
  final bool? rotationLocked;

  /// Glow post-effect controls.
  final bool? glowEnabled;
  final double? glowSigma;
  final double? glowIntensity;
  final bool? fluidModeEnabled;
  final double? fluidStrength;

  /// Kaleidoscope post-effect controls.
  final bool? kaleidoscopeEnabled;
  final int? kaleidoscopeSectors;
  final bool? kaleidoscopeMirror;
  final double? kaleidoscopeRotation;
  final int? kaleidoscopeMirrorMode;

  final FractalViewState _view;

  DeepLinkData({
    required this.type,
    String? loopPayload,
    String? deepX,
    String? deepY,
    double? deepZoom,
    this.trajectory,
    this.zoom,
    this.x,
    this.y,
    this.rotX,
    this.rotY,
    this.rotZ,
    this.iterations,
    this.bailout,
    this.colorScheme,
    this.power,
    this.juliaX,
    this.juliaY,
    this.extraParams = const {},
    this.transparentBackground,
    this.rotationLocked,
    this.glowEnabled,
    this.glowSigma,
    this.glowIntensity,
    this.fluidModeEnabled,
    this.fluidStrength,
    this.kaleidoscopeEnabled,
    this.kaleidoscopeSectors,
    this.kaleidoscopeMirror,
    this.kaleidoscopeRotation,
    this.kaleidoscopeMirrorMode,
  }) : _view = restoreSavedView(
          moduleId: type,
          panX: x ?? 0.0,
          panY: y ?? 0.0,
          zoom: zoom ?? 1.0,
          deepX: deepX,
          deepY: deepY,
          deepZoom: deepZoom,
        ).copyWith(
          rotation: Vector3(rotX ?? 0.0, rotY ?? 0.0, rotZ ?? 0.0),
          trajectory: trajectory ?? OrbitTrajectorySettings.defaultsForOrNull(type),
        ) {
    loop = DeepLinkCodec._decodeLoop(loopPayload, this);
  }

  /// Creates a [FractalViewState] from the parsed deep link data.
  FractalViewState toViewState() => _view.copyWith();

  /// Extracts fractal parameters from the deep link data.
  ///
  /// Returns a map of parameter IDs to values.
  Map<String, Object> toParams() {
    final params = <String, Object>{...extraParams};

    if (iterations != null) params['iterations'] = iterations!;
    if (bailout != null) params['bailout'] = bailout!;
    if (colorScheme != null) params['colorScheme'] = colorScheme!;
    if (power != null) params['power'] = power!;
    _DeepLinkJuliaConstantParams.addRuntimeParams(
      params,
      real: juliaX,
      imaginary: juliaY,
    );

    return params;
  }

  @override
  String toString() {
    return 'DeepLinkData(type: $type, zoom: $zoom, x: $x, y: $y, '
        'rotX: $rotX, rotY: $rotY, rotZ: $rotZ, iterations: $iterations, '
        'bailout: $bailout, colorScheme: $colorScheme, power: $power, '
        'juliaX: $juliaX, juliaY: $juliaY)';
  }
}

enum _DeepLinkRouteKind {
  customSchemeView,
  universalLinkView,
  rejected,
}

/// Shared view-route path contract for custom-scheme and universal links.
class _DeepLinkViewRoutePath {
  static const String pathOnlyView = DeepLinkCodec.host;
  static const String absoluteView = '/${DeepLinkCodec.host}';

  const _DeepLinkViewRoutePath._();

  /// A URI path that addresses the view route itself, with or without the
  /// canonical trailing slash some universal-link providers append.
  static bool isAbsoluteViewPath(String path) {
    return path == absoluteView || path == '$absoluteView/';
  }

  static bool isAuthorityRoot(String path) {
    return path.isEmpty || path == '/';
  }

  static bool isPathOnlyCustomSchemeView(String path) {
    return path == pathOnlyView || isAbsoluteViewPath(path);
  }
}

/// Normalized custom-scheme route shape.
///
/// `fractalforge://view?...` uses `view` as URI authority/host, while
/// `fractalforge:/view?...` and `fractalforge:view?...` are path-only forms.
/// Keep those shapes distinct so a non-view authority cannot smuggle a view
/// route through its path (for example `fractalforge://other/view?...`).
class _DeepLinkCustomRouteShape {
  final String host;
  final String path;

  const _DeepLinkCustomRouteShape({
    required this.host,
    required this.path,
  });

  factory _DeepLinkCustomRouteShape.fromUri(Uri uri) {
    return _DeepLinkCustomRouteShape(host: uri.host, path: uri.path);
  }

  bool get hasAuthority => host.isNotEmpty;

  bool get isViewRoute {
    if (hasAuthority) {
      return host == DeepLinkCodec.host &&
          _DeepLinkViewRoutePath.isAuthorityRoot(path);
    }
    return _DeepLinkViewRoutePath.isPathOnlyCustomSchemeView(path);
  }
}

class _DeepLinkRoute {
  static const allowedWebHosts = {
    'fractal.trebuchetdynamics.com',
    'fractalforge.app',
    'www.fractalforge.app',
  };

  final _DeepLinkRouteKind kind;

  const _DeepLinkRoute._(this.kind);

  bool get isAccepted => kind != _DeepLinkRouteKind.rejected;

  factory _DeepLinkRoute.fromUri(Uri uri) {
    if (uri.scheme == DeepLinkCodec.scheme) {
      return _DeepLinkRoute._(
        _isCustomViewRoute(uri)
            ? _DeepLinkRouteKind.customSchemeView
            : _DeepLinkRouteKind.rejected,
      );
    }

    if (uri.scheme == 'https' && allowedWebHosts.contains(uri.host)) {
      return _DeepLinkRoute._(
        _isWebViewRoute(uri)
            ? _DeepLinkRouteKind.universalLinkView
            : _DeepLinkRouteKind.rejected,
      );
    }

    return const _DeepLinkRoute._(_DeepLinkRouteKind.rejected);
  }

  static bool _isCustomViewRoute(Uri uri) {
    return _DeepLinkCustomRouteShape.fromUri(uri).isViewRoute;
  }

  static bool _isWebViewRoute(Uri uri) {
    return _DeepLinkViewRoutePath.isAuthorityRoot(uri.path) ||
        _DeepLinkViewRoutePath.isAbsoluteViewPath(uri.path);
  }
}

class _DeepLinkModuleId {
  static final RegExp _safePattern = RegExp(r'^[a-z0-9_]+$');

  const _DeepLinkModuleId._();

  static bool isSafe(String moduleId) => _safePattern.hasMatch(moduleId);

  static String requireSafeForBuild(String moduleId) {
    if (!isSafe(moduleId)) {
      throw ArgumentError.value(
        moduleId,
        'moduleId',
        'Deep-link module IDs must match ${_safePattern.pattern}',
      );
    }
    return moduleId;
  }
}

class _DeepLinkQuery {
  static const aliases = {
    't': 'type',
    'z': 'zoom',
    'rx': 'rotX',
    'ry': 'rotY',
    'rz': 'rotZ',
  };

  static final recognizedNames = {
    'type',
    'dx',
    'dy',
    'dz',
    DeepLinkCodec._paramsPayloadName,
    DeepLinkCodec._trajectoryPayloadName,
    DeepLinkCodec._loopPayloadName,
    for (final param in DeepLinkCodec._allQueryParams) param.name,
    ...aliases.keys,
  };

  final Map<String, String> _params;

  const _DeepLinkQuery._(this._params);

  factory _DeepLinkQuery.fromUri(Uri uri) {
    final duplicatedRecognizedKeys = uri.queryParametersAll.entries.where(
      (entry) =>
          (recognizedNames.contains(entry.key) ||
              entry.key.startsWith('param.') ||
              entry.key.startsWith('p.')) &&
          entry.value.length > 1,
    );
    if (duplicatedRecognizedKeys.isNotEmpty) {
      throw FormatException(
        'Duplicate deep-link query parameter: '
        '${duplicatedRecognizedKeys.first.key}',
      );
    }

    final params = Map<String, String>.of(uri.queryParameters);
    for (final entry in aliases.entries) {
      final aliasValue = params.remove(entry.key);
      if (aliasValue == null) continue;
      if (params.containsKey(entry.value)) {
        throw FormatException(
          'Duplicate deep-link query parameter: ${entry.value}',
        );
      }
      params[entry.value] = aliasValue;
    }

    return _DeepLinkQuery._(params);
  }

  String? operator [](String name) => _params[name];
}

abstract interface class _DeepLinkQueryParamContract {
  String get name;
}

class _BoundedDoubleQueryParam implements _DeepLinkQueryParamContract {
  @override
  final String name;
  final double min;
  final double max;

  const _BoundedDoubleQueryParam(this.name, this.min, this.max);

  double? parse(_DeepLinkQuery query) {
    return DeepLinkCodec._parseBoundedDouble(query[name], min, max, name);
  }

  String? format(
    Object? value, {
    bool preservePrecision = false,
    double compactTolerance = 0.0,
  }) {
    final parsed = DeepLinkCodec._tryFiniteDouble(value);
    if (parsed == null || !_contains(parsed)) {
      return null;
    }
    return DeepLinkCodec._formatDouble(
      parsed,
      preservePrecision: preservePrecision,
      compactTolerance: compactTolerance,
    );
  }

  bool _contains(double value) => value >= min && value <= max;
}

class _BoolQueryParam implements _DeepLinkQueryParamContract {
  @override
  final String name;

  const _BoolQueryParam(this.name);

  bool? parse(_DeepLinkQuery query) {
    final value = query[name];
    if (value == null) return null;
    return switch (value.toLowerCase()) {
      'true' || '1' => true,
      'false' || '0' => false,
      _ => null,
    };
  }

  String? format(bool value) => value.toString();
}

class _BoundedIntQueryParam implements _DeepLinkQueryParamContract {
  @override
  final String name;
  final int min;
  final int max;

  const _BoundedIntQueryParam(this.name, this.min, this.max);

  int? parse(_DeepLinkQuery query) {
    return DeepLinkCodec._parseBoundedInt(query[name], min, max, name);
  }

  String? format(Object? value) {
    final parsed = _DeepLinkIntegerValue.tryParseObject(value);
    if (parsed == null || !_contains(parsed)) {
      return null;
    }
    return parsed.toString();
  }

  bool _contains(int value) => value >= min && value <= max;
}

class _DeepLinkIntegerValue {
  static const double _maxSafeIntegerDouble = 9007199254740991.0;

  const _DeepLinkIntegerValue._();

  /// Mirrors runtime module int-param readers for generated and incoming links:
  /// persisted parameter maps and hand-authored URLs may carry slider-originated
  /// doubles, but replay needs integer query values.
  static int? tryParseObject(Object? value) {
    return switch (value) {
      int v => v,
      double v => _roundSafeDouble(v),
      String v => tryParseText(v),
      _ => null,
    };
  }

  static int? tryParseText(String? value) {
    if (value == null) return null;
    return int.tryParse(value) ?? _roundSafeDouble(double.tryParse(value));
  }

  static int? _roundSafeDouble(double? value) {
    if (value == null || !_isSafeIntegerDouble(value)) return null;
    return value.round();
  }

  static bool _isSafeIntegerDouble(double value) {
    return value.isFinite && value.abs() <= _maxSafeIntegerDouble;
  }
}

/// Mapping between public deep-link Julia aliases and runtime module params.
///
/// Share URLs use compact, stable query names (`juliaX`/`juliaY`), while
/// render modules expose controls as `juliaCReal`/`juliaCImag`. Keeping the
/// mapping explicit prevents generated links and applied deep links from
/// silently dropping Julia constants.
class _DeepLinkJuliaConstantParams {
  static const String urlReal = 'juliaX';
  static const String urlImaginary = 'juliaY';
  static const String runtimeReal = 'juliaCReal';
  static const String runtimeImaginary = 'juliaCImag';

  const _DeepLinkJuliaConstantParams._();

  static void addRuntimeParams(
    Map<String, Object> params, {
    required double? real,
    required double? imaginary,
  }) {
    if (real != null) params[runtimeReal] = real;
    if (imaginary != null) params[runtimeImaginary] = imaginary;
  }

  /// Generated links should prefer actual runtime parameter names but still
  /// accept already URL-shaped maps for compatibility with existing callers.
  static Object? realValueForBuild(Map<String, Object> params) {
    return params[runtimeReal] ?? params[urlReal];
  }

  static Object? imaginaryValueForBuild(Map<String, Object> params) {
    return params[runtimeImaginary] ?? params[urlImaginary];
  }
}

class _DeepLinkViewQueryBounds {
  // Mirrors the controller's default minimum zoom so generated links can
  // replay valid zoomed-out views instead of dropping them back to 1.0x.
  static const double minReplayableZoom = 1e-9;

  // Keep the legacy bound for links without deep coordinates.
  static const double maxAcceptedZoom = 1e15;
  static const double maxDeepZoom = 1e30;
  static const double minCoordinate = -1e10;
  static const double maxCoordinate = 1e10;

  const _DeepLinkViewQueryBounds._();
}

/// Stateless parsing and serialization for deep links and browser addresses.
///
/// {@category Services}
class DeepLinkCodec {
  static const String scheme = 'fractalforge';
  static const String host = 'view';

  // Omitted visual fields are restored to these values by the viewer.
  static const bool defaultTransparentBackground = false;
  static const bool defaultRotationLocked = false;
  static const bool defaultGlowEnabled = false;
  static const double defaultGlowSigma = 1.0;
  static const double defaultGlowIntensity = 0.35;
  static const bool defaultFluidModeEnabled = false;
  static const double defaultFluidStrength = 1.0;
  static const bool defaultKaleidoscopeEnabled = false;
  static const int defaultKaleidoscopeSectors = 8;
  static const bool defaultKaleidoscopeMirror = true;
  static const double defaultKaleidoscopeRotation = 0.0;
  static const int defaultKaleidoscopeMirrorMode = 0;

  static const int maxLinkLength = 4096;
  static const int maxPayloadLength = 3000;
  static const int maxParameterCount = 128;
  static const int maxStringLength = 256;

  static const _zoomParam = _BoundedDoubleQueryParam(
    'zoom',
    _DeepLinkViewQueryBounds.minReplayableZoom,
    _DeepLinkViewQueryBounds.maxAcceptedZoom,
  );
  static const _xParam = _BoundedDoubleQueryParam(
    'x',
    _DeepLinkViewQueryBounds.minCoordinate,
    _DeepLinkViewQueryBounds.maxCoordinate,
  );
  static const _yParam = _BoundedDoubleQueryParam(
    'y',
    _DeepLinkViewQueryBounds.minCoordinate,
    _DeepLinkViewQueryBounds.maxCoordinate,
  );
  static const _rotXParam = _BoundedDoubleQueryParam(
    'rotX',
    _DeepLinkViewQueryBounds.minCoordinate,
    _DeepLinkViewQueryBounds.maxCoordinate,
  );
  static const _rotYParam = _BoundedDoubleQueryParam(
    'rotY',
    _DeepLinkViewQueryBounds.minCoordinate,
    _DeepLinkViewQueryBounds.maxCoordinate,
  );
  static const _rotZParam = _BoundedDoubleQueryParam(
    'rotZ',
    _DeepLinkViewQueryBounds.minCoordinate,
    _DeepLinkViewQueryBounds.maxCoordinate,
  );
  static const _iterationsParam = _BoundedIntQueryParam('iterations', 1, 10000);
  static const _bailoutParam = _BoundedDoubleQueryParam('bailout', 1.0, 1e10);
  static const _colorSchemeParam =
      _BoundedIntQueryParam('colorScheme', 0, 9999);
  static const _powerParam = _BoundedDoubleQueryParam('power', 1, 20);
  static const _juliaXParam = _BoundedDoubleQueryParam(
    _DeepLinkJuliaConstantParams.urlReal,
    -1e10,
    1e10,
  );
  static const _juliaYParam = _BoundedDoubleQueryParam(
    _DeepLinkJuliaConstantParams.urlImaginary,
    -1e10,
    1e10,
  );
  static const _transparentParam = _BoolQueryParam('transparent');
  static const _rotationLockedParam = _BoolQueryParam('rotationLocked');
  static const _glowEnabledParam = _BoolQueryParam('glowEnabled');
  static const _glowSigmaParam =
      _BoundedDoubleQueryParam('glowSigma', 0.1, 5.0);
  static const _glowIntensityParam =
      _BoundedDoubleQueryParam('glowIntensity', 0.0, 1.0);
  static const _fluidModeEnabledParam = _BoolQueryParam('fluidModeEnabled');
  static const _fluidStrengthParam =
      _BoundedDoubleQueryParam('fluidStrength', 0.0, 2.0);
  static const _kaleidoscopeEnabledParam =
      _BoolQueryParam('kaleidoscopeEnabled');
  static const _kaleidoscopeSectorsParam =
      _BoundedIntQueryParam('kaleidoscopeSectors', 4, 16);
  static const _kaleidoscopeMirrorParam = _BoolQueryParam('kaleidoscopeMirror');
  static const _kaleidoscopeRotationParam = _BoundedDoubleQueryParam(
    'kaleidoscopeRotation',
    _DeepLinkViewQueryBounds.minCoordinate,
    _DeepLinkViewQueryBounds.maxCoordinate,
  );
  static const _kaleidoscopeMirrorModeParam =
      _BoundedIntQueryParam('kaleidoscopeMirrorMode', 0, 3);

  /// Keeps common Vector3 float32 artifacts (for example `0.3` becoming
  /// `0.3000000119`) from leaking into share URLs while still preserving
  /// rotation values where six-decimal formatting would visibly change input.
  static const double _rotationCompactTolerance = 5e-8;

  static const String _paramsPayloadName = 'p';
  static const String _trajectoryPayloadName = 'tr';
  static const String _loopPayloadName = 'l';
  static const int _maxLoopPayloadLength = 1500;
  static const int _maxLoopPoints = 8;
  static const _loopCameraFields = {
    'z': _zoomParam,
    'x': _xParam,
    'y': _yParam,
    'rx': _rotXParam,
    'ry': _rotYParam,
    'rz': _rotZParam,
  };

  static const List<_DeepLinkQueryParamContract> _allQueryParams = [
    _zoomParam,
    _xParam,
    _yParam,
    _rotXParam,
    _rotYParam,
    _rotZParam,
    _iterationsParam,
    _bailoutParam,
    _colorSchemeParam,
    _powerParam,
    _juliaXParam,
    _juliaYParam,
    _transparentParam,
    _rotationLockedParam,
    _glowEnabledParam,
    _glowSigmaParam,
    _glowIntensityParam,
    _fluidModeEnabledParam,
    _fluidStrengthParam,
    _kaleidoscopeEnabledParam,
    _kaleidoscopeSectorsParam,
    _kaleidoscopeMirrorParam,
    _kaleidoscopeRotationParam,
    _kaleidoscopeMirrorModeParam,
  ];

  /// Parses a platform-provided deep-link payload into [DeepLinkData].
  ///
  /// Native channels are expected to send URI strings, but malformed payloads
  /// are ignored instead of crashing the method-channel handler.
  static DeepLinkData? parseIncomingLink(
    Object? link, {
    List<String>? validFractalTypes,
  }) {
    if (link is! String || link.isEmpty || !_acceptLinkLength(link.length)) {
      return null;
    }

    try {
      return _parseUri(
        Uri.parse(link),
        validFractalTypes: validFractalTypes,
      );
    } catch (e) {
      // Malformed URI, ignore.
      AppLogger.instance
          .warn('deeplink', 'Failed to parse URI', data: {'error': '$e'});
      return null;
    }
  }

  /// Parses the address of this web app, including localhost/preview hosts.
  /// Native/universal-link inputs still go through the strict host allowlist.
  static DeepLinkData? parseBrowserUri(Uri uri) {
    if (!_acceptLinkLength(uri.toString().length)) return null;
    if (uri.scheme != 'https' && uri.scheme != 'http') return _parseUri(uri);
    return _parseUri(Uri(scheme: scheme, host: host, query: uri.query));
  }

  /// Parses a URI into [DeepLinkData].
  ///
  /// Returns null if the URI is not a valid fractalforge deep link or
  /// if the fractal type is not recognized.
  static DeepLinkData? parseUri(Uri uri, {List<String>? validFractalTypes}) {
    if (!_acceptLinkLength(uri.toString().length)) return null;
    return _parseUri(uri, validFractalTypes: validFractalTypes);
  }

  static bool _acceptLinkLength(int length) {
    if (length <= maxLinkLength) return true;
    AppLogger.instance
        .warn('deeplink', 'Deep link exceeds maxLinkLength ($maxLinkLength)');
    return false;
  }

  static DeepLinkData? _parseUri(Uri uri, {List<String>? validFractalTypes}) {
    final route = _DeepLinkRoute.fromUri(uri);
    if (!route.isAccepted) {
      return null;
    }

    final _DeepLinkQuery query;
    try {
      query = _DeepLinkQuery.fromUri(uri);
    } on FormatException catch (e) {
      AppLogger.instance.warn('deeplink', 'Rejected malformed query',
          data: {'error': e.message});
      return null;
    }

    final type = query['type'];
    // Reject missing or unsafe type strings (defense-in-depth).
    if (type == null || !_DeepLinkModuleId.isSafe(type)) {
      return null;
    }
    if (validFractalTypes != null && !validFractalTypes.contains(type)) {
      return null;
    }

    final Map<String, Object> extraParams;
    try {
      extraParams = _decodeModuleParams(query);
    } on FormatException catch (e) {
      AppLogger.instance.warn('deeplink', e.message);
      return null;
    }

    final deepZoom = double.tryParse(query['dz'] ?? '');
    return DeepLinkData(
      type: type,
      deepX: query['dx'],
      deepY: query['dy'],
      deepZoom: deepZoom != null &&
              deepZoom > _DeepLinkViewQueryBounds.maxAcceptedZoom &&
              deepZoom <= _DeepLinkViewQueryBounds.maxDeepZoom
          ? deepZoom
          : null,
      loopPayload: query[_loopPayloadName],
      trajectory: _decodeTrajectory(query[_trajectoryPayloadName], type),
      zoom: _zoomParam.parse(query),
      x: _xParam.parse(query),
      y: _yParam.parse(query),
      rotX: _rotXParam.parse(query),
      rotY: _rotYParam.parse(query),
      rotZ: _rotZParam.parse(query),
      iterations: _iterationsParam.parse(query),
      bailout: _bailoutParam.parse(query),
      colorScheme: _colorSchemeParam.parse(query),
      power: _powerParam.parse(query),
      juliaX: _juliaXParam.parse(query),
      juliaY: _juliaYParam.parse(query),
      extraParams: extraParams,
      transparentBackground: _transparentParam.parse(query),
      rotationLocked: _rotationLockedParam.parse(query),
      glowEnabled: _glowEnabledParam.parse(query),
      glowSigma: _glowSigmaParam.parse(query),
      glowIntensity: _glowIntensityParam.parse(query),
      fluidModeEnabled: _fluidModeEnabledParam.parse(query),
      fluidStrength: _fluidStrengthParam.parse(query),
      kaleidoscopeEnabled: _kaleidoscopeEnabledParam.parse(query),
      kaleidoscopeSectors: _kaleidoscopeSectorsParam.parse(query),
      kaleidoscopeMirror: _kaleidoscopeMirrorParam.parse(query),
      kaleidoscopeRotation: _kaleidoscopeRotationParam.parse(query),
      kaleidoscopeMirrorMode: _kaleidoscopeMirrorModeParam.parse(query),
    );
  }

  /// Builds a shareable deep link URL from the current fractal state.
  ///
  /// The [moduleId] specifies the fractal type, [params] contains the
  /// fractal parameters, and [view] contains the camera and trajectory state.
  static Uri buildUri({
    required String moduleId,
    required Map<String, Object> params,
    required FractalViewState view,
    bool transparentBackground = defaultTransparentBackground,
    bool rotationLocked = defaultRotationLocked,
    bool glowEnabled = defaultGlowEnabled,
    double glowSigma = defaultGlowSigma,
    double glowIntensity = defaultGlowIntensity,
    bool fluidModeEnabled = defaultFluidModeEnabled,
    double fluidStrength = defaultFluidStrength,
    bool kaleidoscopeEnabled = defaultKaleidoscopeEnabled,
    int kaleidoscopeSectors = defaultKaleidoscopeSectors,
    bool kaleidoscopeMirror = defaultKaleidoscopeMirror,
    double kaleidoscopeRotation = defaultKaleidoscopeRotation,
    int kaleidoscopeMirrorMode = defaultKaleidoscopeMirrorMode,
    bool includeDefaults = false,
    bool includeReadableParams = true,
  }) {
    final queryParams = <String, String>{
      'type': _DeepLinkModuleId.requireSafeForBuild(moduleId),
    };

    _addViewStateQueryParams(
      queryParams,
      view,
      includeDefaults: includeDefaults,
    );
    final trajectory = view.trajectory;
    if (trajectory != null &&
        trajectory.isCompatibleWith(moduleId) &&
        trajectory != OrbitTrajectorySettings.defaultsForOrNull(moduleId)) {
      queryParams[_trajectoryPayloadName] = _encodeTrajectory(trajectory);
    }

    // Add readable aliases for common params unless the caller wants the
    // shortest replay URL. The compact `p` payload below already contains all
    // runtime params.
    if (includeReadableParams) {
      _addBoundedIntQueryParam(
          queryParams, _iterationsParam, params['iterations']);
      _addBoundedDoubleQueryParam(
          queryParams, _bailoutParam, params['bailout']);
      _addBoundedIntQueryParam(
        queryParams,
        _colorSchemeParam,
        params['colorScheme'],
      );
      _addBoundedDoubleQueryParam(queryParams, _powerParam, params['power']);
      _addBoundedDoubleQueryParam(
        queryParams,
        _juliaXParam,
        _DeepLinkJuliaConstantParams.realValueForBuild(params),
        preservePrecision: true,
      );
      _addBoundedDoubleQueryParam(
        queryParams,
        _juliaYParam,
        _DeepLinkJuliaConstantParams.imaginaryValueForBuild(params),
        preservePrecision: true,
      );
    }
    _addParamsPayload(queryParams, params);
    if (includeDefaults) {
      _addBoolQueryParam(queryParams, _transparentParam, transparentBackground);
      _addBoolQueryParam(queryParams, _rotationLockedParam, rotationLocked);
      _addBoolQueryParam(queryParams, _glowEnabledParam, glowEnabled);
      _addBoundedDoubleQueryParam(queryParams, _glowSigmaParam, glowSigma);
      _addBoundedDoubleQueryParam(
          queryParams, _glowIntensityParam, glowIntensity);
      _addBoolQueryParam(queryParams, _fluidModeEnabledParam, fluidModeEnabled);
      _addBoundedDoubleQueryParam(
          queryParams, _fluidStrengthParam, fluidStrength,
          preservePrecision: true);
      _addBoolQueryParam(
          queryParams, _kaleidoscopeEnabledParam, kaleidoscopeEnabled);
      _addBoundedIntQueryParam(
          queryParams, _kaleidoscopeSectorsParam, kaleidoscopeSectors);
      _addBoolQueryParam(
          queryParams, _kaleidoscopeMirrorParam, kaleidoscopeMirror);
      _addBoundedDoubleQueryParam(
        queryParams,
        _kaleidoscopeRotationParam,
        kaleidoscopeRotation,
        preservePrecision: true,
      );
      _addBoundedIntQueryParam(
          queryParams, _kaleidoscopeMirrorModeParam, kaleidoscopeMirrorMode);
    } else {
      _addNonDefaultBoolQueryParam(
        queryParams,
        _transparentParam,
        transparentBackground,
        defaultValue: defaultTransparentBackground,
      );
      _addNonDefaultBoolQueryParam(
        queryParams,
        _rotationLockedParam,
        rotationLocked,
        defaultValue: defaultRotationLocked,
      );
      _addNonDefaultBoolQueryParam(
        queryParams,
        _glowEnabledParam,
        glowEnabled,
        defaultValue: defaultGlowEnabled,
      );
      _addNonDefaultBoundedDoubleQueryParam(
        queryParams,
        _glowSigmaParam,
        glowSigma,
        defaultValue: defaultGlowSigma,
      );
      _addNonDefaultBoundedDoubleQueryParam(
        queryParams,
        _glowIntensityParam,
        glowIntensity,
        defaultValue: defaultGlowIntensity,
      );
      _addNonDefaultBoolQueryParam(
        queryParams,
        _fluidModeEnabledParam,
        fluidModeEnabled,
        defaultValue: defaultFluidModeEnabled,
      );
      _addNonDefaultBoundedDoubleQueryParam(
        queryParams,
        _fluidStrengthParam,
        fluidStrength,
        defaultValue: defaultFluidStrength,
        preservePrecision: true,
      );
      _addNonDefaultBoolQueryParam(
        queryParams,
        _kaleidoscopeEnabledParam,
        kaleidoscopeEnabled,
        defaultValue: defaultKaleidoscopeEnabled,
      );
      _addNonDefaultBoundedIntQueryParam(
        queryParams,
        _kaleidoscopeSectorsParam,
        kaleidoscopeSectors,
        defaultValue: defaultKaleidoscopeSectors,
      );
      _addNonDefaultBoolQueryParam(
        queryParams,
        _kaleidoscopeMirrorParam,
        kaleidoscopeMirror,
        defaultValue: defaultKaleidoscopeMirror,
      );
      _addNonDefaultBoundedDoubleQueryParam(
        queryParams,
        _kaleidoscopeRotationParam,
        kaleidoscopeRotation,
        defaultValue: defaultKaleidoscopeRotation,
        preservePrecision: true,
      );
      _addNonDefaultBoundedIntQueryParam(
        queryParams,
        _kaleidoscopeMirrorModeParam,
        kaleidoscopeMirrorMode,
        defaultValue: defaultKaleidoscopeMirrorMode,
      );
    }

    return Uri(
      scheme: scheme,
      host: host,
      queryParameters: queryParams,
    );
  }

  /// Adds view-state fields to generated links.
  ///
  /// View state is one replay contract: zoom, pan, and 3D rotation values all
  /// need significant digits preserved so shared links restore the same camera
  /// instead of a rounded approximation.
  static void _addViewStateQueryParams(
    Map<String, String> queryParams,
    FractalViewState view, {
    bool includeDefaults = false,
  }) {
    final center = view.deepAnchor == null ? null : view.effectiveCenter(0);
    final pan = view.pan;
    final (panX, panY) = center?.toDouble() ?? (pan.x, pan.y);
    var zoom = view.zoom;
    if (center != null) {
      final (x, y) = center.toDecimalStrings(preserveDouble: true);
      queryParams['dx'] = x;
      queryParams['dy'] = y;
      if (zoom.isFinite && zoom > _DeepLinkViewQueryBounds.maxAcceptedZoom) {
        queryParams['dz'] = zoom.toString();
        zoom = _DeepLinkViewQueryBounds.maxAcceptedZoom;
      }
    }
    // Use the same bounded contracts as parsing so generated links do not
    // round-trip through clamped or invalid camera values.
    if (includeDefaults) {
      _addBoundedDoubleQueryParam(
        queryParams,
        _zoomParam,
        zoom,
        preservePrecision: true,
      );
      _addBoundedDoubleQueryParam(
        queryParams,
        _xParam,
        panX,
        preservePrecision: true,
      );
      _addBoundedDoubleQueryParam(
        queryParams,
        _yParam,
        panY,
        preservePrecision: true,
      );
      _addBoundedDoubleQueryParam(
        queryParams,
        _rotXParam,
        view.rotation.x,
        preservePrecision: true,
        compactTolerance: _rotationCompactTolerance,
      );
      _addBoundedDoubleQueryParam(
        queryParams,
        _rotYParam,
        view.rotation.y,
        preservePrecision: true,
        compactTolerance: _rotationCompactTolerance,
      );
      _addBoundedDoubleQueryParam(
        queryParams,
        _rotZParam,
        view.rotation.z,
        preservePrecision: true,
        compactTolerance: _rotationCompactTolerance,
      );
      return;
    }

    _addNonDefaultBoundedDoubleQueryParam(
      queryParams,
      _zoomParam,
      zoom,
      defaultValue: 1.0,
      preservePrecision: true,
    );
    _addNonDefaultBoundedDoubleQueryParam(
      queryParams,
      _xParam,
      panX,
      preservePrecision: true,
    );
    _addNonDefaultBoundedDoubleQueryParam(
      queryParams,
      _yParam,
      panY,
      preservePrecision: true,
    );
    _addNonDefaultBoundedDoubleQueryParam(
      queryParams,
      _rotXParam,
      view.rotation.x,
      preservePrecision: true,
      compactTolerance: _rotationCompactTolerance,
    );
    _addNonDefaultBoundedDoubleQueryParam(
      queryParams,
      _rotYParam,
      view.rotation.y,
      preservePrecision: true,
      compactTolerance: _rotationCompactTolerance,
    );
    _addNonDefaultBoundedDoubleQueryParam(
      queryParams,
      _rotZParam,
      view.rotation.z,
      preservePrecision: true,
      compactTolerance: _rotationCompactTolerance,
    );
  }

  /// Builds a web-compatible URL for sharing.
  ///
  /// Uses the verified web domain for universal link support.
  /// Compact links round the camera and omit default module parameters.
  /// With [readable], use long camera names and preserve every module parameter.
  static Uri buildWebUri({
    required String moduleId,
    required Map<String, Object> params,
    required FractalViewState view,
    bool transparentBackground = defaultTransparentBackground,
    bool rotationLocked = defaultRotationLocked,
    bool glowEnabled = defaultGlowEnabled,
    double glowSigma = defaultGlowSigma,
    double glowIntensity = defaultGlowIntensity,
    bool fluidModeEnabled = defaultFluidModeEnabled,
    double fluidStrength = defaultFluidStrength,
    bool kaleidoscopeEnabled = defaultKaleidoscopeEnabled,
    int kaleidoscopeSectors = defaultKaleidoscopeSectors,
    bool kaleidoscopeMirror = defaultKaleidoscopeMirror,
    double kaleidoscopeRotation = defaultKaleidoscopeRotation,
    int kaleidoscopeMirrorMode = defaultKaleidoscopeMirrorMode,
    bool includeDefaults = false,
    bool readable = false,
  }) {
    final customUri = buildUri(
      moduleId: moduleId,
      params: const {},
      view: view,
      transparentBackground: transparentBackground,
      rotationLocked: rotationLocked,
      glowEnabled: glowEnabled,
      glowSigma: glowSigma,
      glowIntensity: glowIntensity,
      fluidModeEnabled: fluidModeEnabled,
      fluidStrength: fluidStrength,
      kaleidoscopeEnabled: kaleidoscopeEnabled,
      kaleidoscopeSectors: kaleidoscopeSectors,
      kaleidoscopeMirror: kaleidoscopeMirror,
      kaleidoscopeRotation: kaleidoscopeRotation,
      kaleidoscopeMirrorMode: kaleidoscopeMirrorMode,
      includeDefaults: includeDefaults,
      includeReadableParams: false,
    );
    final query = Map<String, String>.of(customUri.queryParameters);
    if (readable) {
      for (final (param, value) in [
        (_rotXParam, view.rotation.x),
        (_rotYParam, view.rotation.y),
        (_rotZParam, view.rotation.z),
        (_glowSigmaParam, glowSigma),
        (_glowIntensityParam, glowIntensity),
        (_kaleidoscopeRotationParam, kaleidoscopeRotation),
      ]) {
        if (query.containsKey(param.name)) {
          _addBoundedDoubleQueryParam(query, param, value,
              preservePrecision: true);
        }
      }
      for (final entry in params.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key))) {
        final value = entry.value;
        if (value is bool ||
            value is int ||
            value is String ||
            (value is double && value.isFinite)) {
          query['param.${entry.key}'] = jsonEncode(value);
        }
      }
    } else {
      _roundCompactView(query, view);
      _addCompactModuleParams(query, moduleId, params);
    }
    return Uri(
      scheme: 'https',
      host: 'fractal.trebuchetdynamics.com',
      path: '/view',
      queryParameters: readable ? query : _shortenWebQueryNames(query),
    );
  }

  static Map<String, String> _shortenWebQueryNames(
    Map<String, String> queryParameters,
  ) {
    const aliases = {
      'type': 't',
      'zoom': 'z',
      'rotX': 'rx',
      'rotY': 'ry',
      'rotZ': 'rz',
    };
    return {
      for (final entry in queryParameters.entries)
        aliases[entry.key] ?? entry.key: entry.value,
    };
  }

  static void _roundCompactView(
    Map<String, String> query,
    FractalViewState view,
  ) {
    void shorten(String name, String rounded) {
      final original = query[name];
      if (original != null && rounded.length < original.length) {
        query[name] = rounded;
      }
    }

    final zoom = double.tryParse(query['zoom'] ?? '') ?? 1.0;
    shorten('zoom', _stripDecimalZeros(zoom.toStringAsPrecision(7)));
    // 0.01 pixel on a 4096-pixel short edge, even at the requested zoom.
    final decimals = math.max(0, (math.log(zoom * 409600) / math.ln10).ceil());
    // Exact dx/dy/dz never go through compact rounding. For an anchored
    // view, view.pan is an offset, not the legacy centre written to x/y.
    if (decimals <= 17 && view.deepAnchor == null) {
      final pan = view.pan;
      if (query.containsKey('x')) {
        shorten('x', _stripDecimalZeros(pan.x.toStringAsFixed(decimals)));
      }
      if (query.containsKey('y')) {
        shorten('y', _stripDecimalZeros(pan.y.toStringAsFixed(decimals)));
      }
    }
    final rotation = view.rotation;
    for (final (name, value) in [
      ('rotX', rotation.x),
      ('rotY', rotation.y),
      ('rotZ', rotation.z),
    ]) {
      if (query.containsKey(name)) {
        shorten(name, _stripDecimalZeros(value.toStringAsFixed(6)));
      }
    }
  }

  // Schema defaults are used only for encoding, never to infer a parsed type.
  static final _modulesById = {
    for (final module in ModuleRegistry().modules) module.id: module,
  };

  static void _addCompactModuleParams(
    Map<String, String> query,
    String moduleId,
    Map<String, Object> params,
  ) {
    if (params.isEmpty) return;
    final schema = _modulesById[moduleId]?.parameters;
    final defaults = {
      if (schema != null)
        for (final param in schema) param.id: param.defaultValue,
    };
    for (final entry in params.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key))) {
      final id = entry.key;
      final value = entry.value;
      final defaultValue = defaults[id];
      final String encoded;
      if (value is num && value.isFinite) {
        encoded = _formatParameterNumber(value);
        // Curated palettes may replay 0 instead of the schema's colorScheme.
        if (id != 'colorScheme' &&
            defaultValue is num &&
            num.parse(encoded) ==
                num.parse(_formatParameterNumber(defaultValue))) {
          continue;
        }
      } else if (value is String || (value is bool && value != defaultValue)) {
        // Missing strings (such as Number Walls' prime) may replay as empty.
        encoded = jsonEncode(value);
      } else {
        continue;
      }
      query['p.$id'] = encoded;
    }
  }

  static String _formatParameterNumber(num value) => value is int
      ? value.toString()
      : _stripDecimalZeros(value.toStringAsPrecision(12));

  static String _stripDecimalZeros(String text) {
    final exponentStart = text.indexOf('e');
    var mantissa =
        exponentStart == -1 ? text : text.substring(0, exponentStart);
    if (mantissa.contains('.')) {
      mantissa = mantissa.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    if (mantissa == '-0') mantissa = '0';
    if (exponentStart == -1) return mantissa;
    return '$mantissa${text.substring(exponentStart).replaceFirst('+', '')}';
  }

  /// Adds a loop relative to the base link's first keyframe. Returns null
  /// when the loop does not fit, so the caller can still use the base link.
  static Uri? tryAddLoop(Uri base, DeepLinkLoop loop) {
    if (loop.points.isEmpty || loop.points.length > _maxLoopPoints) return null;
    final first = loop.points.first;
    final firstCamera = _compactLoopCamera(first.view);
    final deltas = <Map<String, Object>>[];
    for (final point in loop.points.skip(1)) {
      final camera = _compactLoopCamera(point.view);
      final delta = <String, Object>{
        for (final entry in camera.entries)
          if (entry.value != firstCamera[entry.key]) entry.key: entry.value,
      };
      for (final entry in point.params.entries) {
        if (_loopCameraFields.containsKey(entry.key)) continue;
        final value = _loopParamValue(entry.value);
        if (value != null &&
            value != _loopParamValue(first.params[entry.key])) {
          if (value is String && value.length > maxStringLength) return null;
          delta[entry.key] = value;
        }
      }
      deltas.add(delta);
    }
    final payload = base64Url
        .encode(utf8.encode(jsonEncode({
          'd': loop.duration.inSeconds,
          'k': deltas,
        })))
        .replaceAll('=', '');
    if (payload.length > _maxLoopPayloadLength) return null;
    final uri = base.replace(queryParameters: {
      ...base.queryParameters,
      _loopPayloadName: payload,
    });
    return uri.toString().length <= maxLinkLength ? uri : null;
  }

  static Map<String, num> _compactLoopCamera(FractalViewState view) {
    final query = <String, String>{};
    // Include defaults so a point can explicitly return to the default camera.
    _addViewStateQueryParams(query, view, includeDefaults: true);
    _roundCompactView(query, view);
    return {
      for (final entry in _loopCameraFields.entries)
        if (query[entry.value.name] case final String text)
          entry.key: num.parse(text),
    };
  }

  static Object? _loopParamValue(Object? value) => switch (value) {
        num v when v.isFinite => num.parse(_formatParameterNumber(v)),
        bool v => v,
        String v => v,
        _ => null,
      };

  static DeepLinkLoop? _decodeLoop(String? value, DeepLinkData base) {
    if (value == null) return null;
    try {
      _checkLimit(value.length, _maxLoopPayloadLength, 'loop payload length');
      final json =
          jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(value))));
      if (json case {'d': final int seconds, 'k': final List<Object?> deltas}
          when seconds >= 1 &&
              seconds <= 15 &&
              deltas.length < _maxLoopPoints) {
        final view = base.toViewState();
        final schema = _modulesById[base.type]?.parameters;
        final params = Map<String, Object>.unmodifiable({
          // Compact links omit ordinary schema defaults. Color palettes and
          // strings are always explicit in generated links.
          if (schema != null)
            for (final param in schema)
              if (param.id != 'colorScheme' && param.defaultValue is! String)
                param.id: param.defaultValue,
          ...base.toParams(),
        });
        return (
          duration: Duration(seconds: seconds),
          points: List<DeepLinkKeyframe>.unmodifiable([
            (view: view, params: params),
            for (final delta in deltas) _applyLoopDelta(delta, view, params),
          ]),
        );
      }
    } on FormatException {
      // A broken optional payload must not prevent opening the main state.
    }
    AppLogger.instance.warn('deeplink', 'Ignored invalid camera loop');
    return null;
  }

  static DeepLinkKeyframe _applyLoopDelta(
    Object? delta,
    FractalViewState baseView,
    Map<String, Object> baseParams,
  ) {
    if (delta is! Map<String, Object?>) {
      throw const FormatException('Expected a keyframe delta object');
    }
    final params = {...baseParams};
    final camera = <String, double>{};
    for (final entry in delta.entries) {
      final field = _loopCameraFields[entry.key];
      final value = entry.value;
      if (field != null) {
        if (value is! num || !value.isFinite) {
          throw const FormatException('Expected a finite camera value');
        }
        camera[entry.key] = value.clamp(field.min, field.max).toDouble();
      } else {
        final param = _decodeParamValue(value);
        if (param != null) params[entry.key] = param;
      }
    }
    final pan = baseView.pan;
    final rotation = baseView.rotation;
    return (
      view: baseView.copyWith(
        zoom: camera['z'],
        pan: Vector2(camera['x'] ?? pan.x, camera['y'] ?? pan.y),
        rotation: Vector3(camera['rx'] ?? rotation.x,
            camera['ry'] ?? rotation.y, camera['rz'] ?? rotation.z),
      ),
      params: Map.unmodifiable(params),
    );
  }

  static String _encodeTrajectory(OrbitTrajectorySettings trajectory) {
    final seed = trajectory.seed;
    final stepSize = num.parse(_formatDouble(trajectory.stepSize));
    final payload = {
      ...trajectory.toJson(),
      'seed': [
        for (final coordinate in [seed.x, seed.y, seed.z])
          num.parse(_formatDouble(coordinate))
      ],
      // A positive step below the compact precision must not become invalid.
      'stepSize': stepSize == 0 ? trajectory.stepSize : stepSize,
    };
    return base64Url
        .encode(utf8.encode(jsonEncode(payload)))
        .replaceAll('=', '');
  }

  static OrbitTrajectorySettings? _decodeTrajectory(
    String? value,
    String moduleId,
  ) {
    if (value == null) return null;
    try {
      final json = utf8.decode(base64Url.decode(base64Url.normalize(value)));
      final trajectory = decodeOrbitTrajectorySettings(jsonDecode(json));
      // Check the work cap without adding untrusted counts, which can overflow.
      if (trajectory != null &&
          trajectory.burnInSteps <=
              OrbitTrajectorySettings.maximumSteps - trajectory.retainedSteps &&
          trajectory.isCompatibleWith(moduleId)) {
        return trajectory;
      }
    } on FormatException {
      // Invalid encoding or shape.
    } on ArgumentError {
      // Invalid settings rejected by the model.
    }
    AppLogger.instance.warn('deeplink', 'Ignored invalid trajectory settings',
        data: {'parameter': _trajectoryPayloadName});
    return null;
  }

  static void _addParamsPayload(
    Map<String, String> queryParams,
    Map<String, Object> params,
  ) {
    final payload = <String, Object>{};
    for (final entry in params.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key))) {
      final value = entry.value;
      final key = _payloadKeyAliases[entry.key] ?? entry.key;
      if (value is bool || value is int || value is String) {
        payload[key] = value;
      } else if (value is double && value.isFinite) {
        payload[key] = value;
      }
    }
    if (payload.isEmpty) return;
    queryParams[_paramsPayloadName] =
        base64Url.encode(utf8.encode(jsonEncode(payload))).replaceAll('=', '');
  }

  static const Map<String, String> _payloadKeyAliases = {
    'iterations': '~i',
    'bailout': '~b',
    'colorScheme': '~c',
    'power': '~d',
    'juliaCReal': '~r',
    'juliaCImag': '~m',
  };

  static final Map<String, String> _payloadKeyAliasesReversed = {
    for (final entry in _payloadKeyAliases.entries) entry.value: entry.key,
  };

  static Map<String, Object> _decodeModuleParams(_DeepLinkQuery query) {
    final readable = query._params.entries.where(
        (entry) => entry.key.startsWith('param.') && entry.key.length > 6);
    final plain = query._params.entries
        .where((entry) => entry.key.startsWith('p.') && entry.key.length > 2);
    final plainCount = readable.length + plain.length;
    _checkLimit(plainCount, maxParameterCount, 'maxParameterCount');
    final compact = _decodeParamsPayload(query[_paramsPayloadName]);
    // Count all encodings before filtering values or applying overrides.
    _checkLimit(
        plainCount + compact.length, maxParameterCount, 'maxParameterCount');

    final result = <String, Object>{};
    for (final entry in compact.entries) {
      final value = _decodeParamValue(entry.value);
      if (value != null) {
        result[_payloadKeyAliasesReversed[entry.key] ?? entry.key] = value;
      }
    }
    // Explicit values override the payload; the readable spelling wins ties.
    for (final (entries, prefixLength) in [(plain, 2), (readable, 6)]) {
      for (final entry in entries) {
        final Object? decoded;
        try {
          decoded = jsonDecode(entry.value);
        } on FormatException {
          continue;
        }
        final value = _decodeParamValue(decoded);
        if (value != null) result[entry.key.substring(prefixLength)] = value;
      }
    }
    return result;
  }

  static Map<String, Object?> _decodeParamsPayload(String? value) {
    if (value == null || value.isEmpty) return const {};
    _checkLimit(value.length, maxPayloadLength, 'maxPayloadLength');
    try {
      final padded =
          value.padRight(value.length + (4 - value.length % 4) % 4, '=');
      final decoded = jsonDecode(utf8.decode(base64Url.decode(padded)));
      return decoded is Map<String, Object?> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  static Object? _decodeParamValue(Object? value) {
    if (value is String) {
      _checkLimit(value.length, maxStringLength, 'maxStringLength');
      return value;
    }
    return switch (value) {
      bool v => v,
      int v => v,
      double v when v.isFinite => v,
      _ => null,
    };
  }

  static void _checkLimit(int length, int max, String name) {
    if (length > max) throw FormatException('Deep link exceeds $name ($max)');
  }

  static double? _parseBoundedDouble(
      String? v, double min, double max, String paramName) {
    if (v == null) return null;
    final d = double.tryParse(v);
    if (d == null || d.isNaN || d.isInfinite) {
      AppLogger.instance.warn('deeplink', 'Ignored invalid numeric value',
          data: {'parameter': paramName, 'value': v});
      return null;
    }
    final clamped = d.clamp(min, max);
    if (clamped != d) {
      AppLogger.instance.info('deeplink', 'Clamped numeric value', data: {
        'parameter': paramName,
        'value': d,
        'min': min,
        'max': max,
        'clamped': clamped,
      });
    }
    return clamped;
  }

  static int? _parseBoundedInt(String? v, int min, int max, String paramName) {
    if (v == null) return null;
    final i = _DeepLinkIntegerValue.tryParseText(v);
    if (i == null) {
      AppLogger.instance.warn('deeplink', 'Ignored invalid integer value',
          data: {'parameter': paramName, 'value': v});
      return null;
    }
    final clamped = i.clamp(min, max);
    if (clamped != i) {
      AppLogger.instance.info('deeplink', 'Clamped integer value', data: {
        'parameter': paramName,
        'value': i,
        'min': min,
        'max': max,
        'clamped': clamped,
      });
    }
    return clamped;
  }

  static String _formatDouble(
    double value, {
    bool preservePrecision = false,
    double compactTolerance = 0.0,
  }) {
    // Keep integer-looking values compact without truncating significant deep-zoom
    // view coordinates that need more than six decimal places to round-trip.
    if (value == value.truncateToDouble()) {
      return value.toInt().toString();
    }

    final compactFixed =
        value.toStringAsFixed(6).replaceAll(RegExp(r'\.?0+$'), '');
    final compactValue = double.tryParse(compactFixed);
    final compactWithinTolerance = compactValue != null &&
        compactTolerance > 0.0 &&
        (compactValue - value).abs() <= compactTolerance;
    if (!preservePrecision || compactValue == value || compactWithinTolerance) {
      return compactFixed;
    }

    return value.toString();
  }

  static void _addBoundedDoubleQueryParam(
    Map<String, String> queryParams,
    _BoundedDoubleQueryParam param,
    Object? value, {
    bool preservePrecision = false,
    double compactTolerance = 0.0,
  }) {
    final formatted = param.format(
      value,
      preservePrecision: preservePrecision,
      compactTolerance: compactTolerance,
    );
    if (formatted != null) {
      queryParams[param.name] = formatted;
    }
  }

  static void _addNonDefaultBoundedDoubleQueryParam(
    Map<String, String> queryParams,
    _BoundedDoubleQueryParam param,
    Object? value, {
    double defaultValue = 0.0,
    bool preservePrecision = false,
    double compactTolerance = 0.0,
  }) {
    final parsed = _tryFiniteDouble(value);
    if (parsed == null || parsed == defaultValue) return;
    _addBoundedDoubleQueryParam(
      queryParams,
      param,
      parsed,
      preservePrecision: preservePrecision,
      compactTolerance: compactTolerance,
    );
  }

  static void _addBoundedIntQueryParam(
    Map<String, String> queryParams,
    _BoundedIntQueryParam param,
    Object? value,
  ) {
    final formatted = param.format(value);
    if (formatted != null) {
      queryParams[param.name] = formatted;
    }
  }

  static void _addNonDefaultBoundedIntQueryParam(
    Map<String, String> queryParams,
    _BoundedIntQueryParam param,
    Object? value, {
    int defaultValue = 0,
  }) {
    final parsed = _DeepLinkIntegerValue.tryParseObject(value);
    if (parsed == null || parsed == defaultValue) return;
    _addBoundedIntQueryParam(queryParams, param, parsed);
  }

  static void _addBoolQueryParam(
    Map<String, String> queryParams,
    _BoolQueryParam param,
    bool value,
  ) {
    final formatted = param.format(value);
    if (formatted != null) {
      queryParams[param.name] = formatted;
    }
  }

  static void _addNonDefaultBoolQueryParam(
    Map<String, String> queryParams,
    _BoolQueryParam param,
    bool value, {
    bool defaultValue = false,
  }) {
    if (value == defaultValue) return;
    final formatted = param.format(value);
    if (formatted != null) {
      queryParams[param.name] = formatted;
    }
  }

  static double? _tryFiniteDouble(Object? value) {
    final parsed = switch (value) {
      double v => v,
      int v => v.toDouble(),
      String v => double.tryParse(v),
      _ => null,
    };
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return null;
    }
    return parsed;
  }
}
