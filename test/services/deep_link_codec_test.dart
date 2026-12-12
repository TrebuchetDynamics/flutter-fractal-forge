import 'dart:math' as math;

import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/services/platform/deep_link_codec.dart'
    as codec;
import 'package:flutter_fractals/core/services/platform/deep_link_service.dart'
    as legacy;
import 'package:vector_math/vector_math_64.dart';

void main() {
  test('full and compact links preserve the exact deep camera', () {
    final anchor = DeepPoint.parse(
      '-1.7490251040983431437590214358213',
      '-0.0000000000000000000001',
      bits: 200,
    );
    final view = FractalViewState(
      deepAnchor: anchor,
      pan: Vector2(3e-31, 0),
      zoom: 1e29,
      rotation: Vector3(0.1, 0.2, 0.3),
    );
    final center = anchor.translate(3e-31, 0);
    final (x, y) = center.toDouble();
    final (dx, dy) = center.toDecimalStrings();
    for (final (uri, zoomKey) in [
      (
        legacy.DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {},
          view: view,
        ),
        'zoom',
      ),
      (
        legacy.DeepLinkService.buildWebUri(
          moduleId: 'mandelbrot',
          params: {},
          view: view,
          readable: true,
        ),
        'zoom',
      ),
      (
        legacy.DeepLinkService.buildWebUri(
          moduleId: 'mandelbrot',
          params: {},
          view: view,
        ),
        'z',
      ),
    ]) {
      final query = uri.queryParameters;
      expect(query['dx'], dx);
      expect(query['dy'], dy);
      expect(
        DeepPoint.parse(query['dx']!, query['dy']!, bits: center.bits),
        center,
      );
      expect(double.parse(query[zoomKey]!), 1e15);
      expect(double.parse(query['dz']!), view.zoom);
      expect(double.parse(query['x']!), x);
      expect(double.parse(query['y']!), y);
      final restored = legacy.DeepLinkService.parseIncomingLink(
        uri.toString(),
      )!.toViewState();
      expect(restored.pan, Vector2(x, y));
      expect(restored.zoom, view.zoom);
      expect(restored.rotation, view.rotation);
      expect(restored.deepAnchor, isNull);
    }

    final compact = legacy.DeepLinkService.buildWebUri;
    const fullPrecisionZoom = 1.2345678901234568e29;
    final precise = compact(
      moduleId: 'mandelbrot',
      params: {},
      view: view.copyWith(zoom: fullPrecisionZoom),
    );
    expect(double.parse(precise.queryParameters['dz']!), fullPrecisionZoom);
    final ordinary = compact(
      moduleId: 'mandelbrot',
      params: {},
      view: view.copyWith(zoom: 1e15),
    );
    expect(ordinary.queryParameters['dx'], dx);
    expect(ordinary.queryParameters['dz'], isNull);
  });

  test(
    'restoring a saved centre does not move to the other double at a tie',
    () {
      // At 1e-22 the double spacing is 2^-126. Put each coordinate on a
      // binary64 midpoint where the unconstrained decimal rounds the wrong way.
      final halfUlp = math.pow(2.0, -127).toDouble();
      final anchor = DeepPoint.fromDouble(1e-22, -1e-22, 200);
      final view = FractalViewState(
        deepAnchor: anchor,
        pan: Vector2(7 * halfUlp, -9 * halfUlp),
        zoom: 1e29,
        rotation: Vector3.zero(),
      );
      final center = view.effectiveCenter(0);
      final (x, y) = center.toDouble();
      final uri = legacy.DeepLinkService.buildWebUri(
        moduleId: 'mandelbrot',
        params: {},
        view: view,
      );
      final query = uri.queryParameters;
      expect(DeepPoint.parse(query['dx']!, query['dy']!, bits: 200), center);
      final restored = legacy.DeepLinkService.parseIncomingLink(
        uri.toString(),
      )!.toViewState();
      expect(restored.pan, Vector2(x, y));
      expect(restored.deepAnchor, isNull);
    },
  );

  test('inbound extended zoom requires both valid deep coordinates', () {
    const base = 'fractalforge://view?type=mandelbrot&zoom=1e20&x=0.5&y=0.25';
    final parse = legacy.DeepLinkService.parseIncomingLink;
    for (final extras in ['', '&dz=1e29']) {
      final restored = parse('$base$extras')!.toViewState();
      expect(restored.zoom, 1e15);
      expect(restored.pan, Vector2(0.5, 0.25));
    }
    for (final extras in [
      '&dx=broken&dy=1e-22',
      '&dx=-175e-2',
      '&dx=1e400&dy=1e-22',
    ]) {
      final before = AppLogger.instance.length;
      final restored = parse('$base&dz=1e29$extras')!.toViewState();
      expect(restored.zoom, 1e15);
      expect(restored.pan, Vector2(0.5, 0.25));
      expect(restored.deepAnchor, isNull);
      expect(
        AppLogger.instance.entries
            .skip(before)
            .where((e) => e.level == LogLevel.warn)
            .map((e) => e.message),
        ['Ignored invalid saved deep centre; using legacy view'],
      );
    }
    const valid = '$base&dx=-175e-2&dy=1e-22';
    expect(parse('$valid&dz=1e30')!.toViewState().zoom, 1e30);
    expect(parse('$valid&dz=1e31')!.toViewState().zoom, 1e15);
    expect(parse('$valid&dz=NaN')!.toViewState().zoom, 1e15);
    expect(parse('$valid&dz=1e30')!.toViewState().pan, Vector2(-1.75, 1e-22));
    expect(parse(('$valid&padding=').padRight(4097, 'a')), isNull);
  });

  test('stateless codec and legacy facade preserve the same link contract', () {
    // The old import must expose the very same DTO, not a wrapper or copy.
    expect(legacy.DeepLinkData, codec.DeepLinkData);
    for (final row in [
      (
        link: 'fractalforge://view?type=julia&zoom=1e-9'
            '&x=-0.743643887037151&juliaX=-0.7&iterations=120.5',
        expected: codec.DeepLinkData(
          type: 'julia',
          zoom: 1e-9,
          x: -0.743643887037151,
          juliaX: -0.7,
          iterations: 121,
        ),
        browserOnly: false,
      ),
      (
        link: 'https://fractalforge.app/view/?t=julia&z=7'
            '&param.custom=0.125&param.enabled=true&param.label=%22blue%22',
        expected: codec.DeepLinkData(
          type: 'julia',
          zoom: 7,
          extraParams: {'custom': 0.125, 'enabled': true, 'label': 'blue'},
        ),
        browserOnly: false,
      ),
      (
        link: 'http://localhost:8880/?type=julia&zoom=7',
        expected: codec.DeepLinkData(type: 'julia', zoom: 7),
        browserOnly: true,
      ),
      (
        link: 'fractalforge:view?type=julia&zoom=NaN&iterations=99999&p=!',
        expected: codec.DeepLinkData(type: 'julia', iterations: 10000),
        browserOnly: false,
      ),
      (
        link: 'fractalforge://view?type=julia&zoom=5&zoom=abc',
        expected: null,
        browserOnly: false,
      ),
      (
        link: 'fractalforge://view?type=julia&t=julia',
        expected: null,
        browserOnly: false,
      ),
      (
        link: 'fractalforge://view?type=%',
        expected: null,
        browserOnly: false,
      ),
    ]) {
      final uri = Uri.parse(row.link);
      for (final parse in [
        codec.DeepLinkCodec.parseIncomingLink,
        legacy.DeepLinkService.parseIncomingLink,
      ]) {
        _expectData(parse(row.link), row.browserOnly ? null : row.expected);
        expect(parse(row.link, validFractalTypes: ['mandelbrot']), isNull);
        expect(parse(42), isNull);
      }
      for (final parse in [
        codec.DeepLinkCodec.parseUri,
        legacy.DeepLinkService.parseUri,
      ]) {
        _expectData(parse(uri), row.browserOnly ? null : row.expected);
        expect(parse(uri, validFractalTypes: ['mandelbrot']), isNull);
      }
      for (final parse in [
        codec.DeepLinkCodec.parseBrowserUri,
        legacy.DeepLinkService.parseBrowserUri,
      ]) {
        _expectData(parse(uri), row.expected);
      }
    }

    final view = FractalViewState(
      pan: Vector2(-0.743643887037151, 0.13182590420533),
      zoom: 1e9,
      rotation: Vector3.zero(),
    );
    const camera = 'zoom=1000000000&x=-0.743643887037151&y=0.13182590420533';
    const compactCamera = 'z=1e9&x=-0.743643887037151&y=0.13182590420533';
    const params = <String, Object>{
      'custom': 0.125,
      'enabled': true,
      'label': 'blue'
    };
    // Literal JSON {"custom":0.125,"enabled":true,"label":"blue"}, base64url.
    const payload =
        'eyJjdXN0b20iOjAuMTI1LCJlbmFibGVkIjp0cnVlLCJsYWJlbCI6ImJsdWUifQ';
    for (final build in [
      codec.DeepLinkCodec.buildUri,
      legacy.DeepLinkService.buildUri,
    ]) {
      expect(
        build(moduleId: 'julia', params: params, view: view).toString(),
        'fractalforge://view?type=julia&$camera&p=$payload',
      );
    }
    for (final build in [
      codec.DeepLinkCodec.buildWebUri,
      legacy.DeepLinkService.buildWebUri,
    ]) {
      expect(
        build(moduleId: 'julia', params: params, view: view).toString(),
        'https://fractal.trebuchetdynamics.com/view?t=julia&$compactCamera'
        '&p.custom=0.125&p.enabled=true&p.label=%22blue%22',
      );
      expect(
        build(moduleId: 'julia', params: params, view: view, readable: true)
            .toString(),
        'https://fractal.trebuchetdynamics.com/view?type=julia&$camera'
        '&param.custom=0.125&param.enabled=true&param.label=%22blue%22',
      );
      final restored = codec.DeepLinkCodec.parseUri(
        build(
          moduleId: 'julia',
          params: params,
          view: FractalViewState.initial(),
          includeDefaults: true,
        ),
      )!;
      expect(restored.toParams(), params);
      expect(restored.toViewState().zoom, 1);
      expect(restored.transparentBackground, isFalse);
      expect(restored.kaleidoscopeMirror, isTrue);
    }
  });
}

void _expectData(codec.DeepLinkData? actual, codec.DeepLinkData? expected) {
  if (expected == null) {
    expect(actual, isNull);
    return;
  }
  expect(actual, isA<legacy.DeepLinkData>());
  expect(actual.toString(), expected.toString());
  expect(actual!.toParams(), expected.toParams());
  expect(actual.toViewState().zoom, expected.toViewState().zoom);
  expect(actual.toViewState().pan, expected.toViewState().pan);
  expect(actual.toViewState().rotation, expected.toViewState().rotation);
}
