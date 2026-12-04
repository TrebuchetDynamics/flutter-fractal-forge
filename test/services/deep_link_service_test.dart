import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/core/models/attractor_trajectory_settings.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_fractals/core/services/platform/deep_link_service.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_fractals/features/viewer/export/viewer_export_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeepLinkService', () {
    group('camera loop links', () {
      late FractalController controller;
      late LooperPoint a;
      late LooperPoint b;
      late LooperPoint c;

      setUp(() {
        final registry = ModuleRegistry();
        controller = FractalController(registry)
          ..selectModule(registry.byId('julia'), animate: false);
        addTearDown(controller.dispose);
        a = LooperPoint(
          view: FractalViewState.initial().copyWith(zoom: 1.2345678901234),
          params: {...controller.params, 'juliaCReal': -0.567890123456789},
        );
        b = LooperPoint(
          view: a.view.copyWith(
            zoom: 121.125678901234,
            pan: Vector2(0.12345678901234, -0.23456789012345),
          ),
          params: a.params,
        );
        c = LooperPoint(
          view: a.view,
          params: {...a.params, 'juliaCReal': -0.123456789012345},
        );
      });

      ({Uri uri, bool loopOmitted}) build(List<LooperPoint> points,
          {bool readable = false}) {
        return buildViewerShareUri(
          moduleId: 'julia',
          view: points.first.view,
          params: points.first.params,
          controller: controller,
          readable: readable,
          loop: LooperPlan(
            module: controller.module,
            points: points,
            duration: const Duration(seconds: 9),
          ),
        );
      }

      String payload(Object value) =>
          base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');

      test('round-trips Julia keyframes as deltas relative to A', () {
        for (final readable in [false, true]) {
          final points = [a, b, c];
          final link = build(points, readable: readable);
          expect(link.loopOmitted, isFalse);
          final raw = link.uri.queryParameters['l']!;
          expect(raw, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
          final decoded = jsonDecode(
              utf8.decode(base64Url.decode(base64Url.normalize(raw)))) as Map;
          expect(decoded.keys, unorderedEquals(['d', 'k']));
          expect(decoded['d'], 9);
          final deltas = decoded['k'] as List;
          expect((deltas[0] as Map).keys, unorderedEquals(['z', 'x', 'y']));
          expect((deltas[1] as Map).keys, ['juliaCReal']);

          final loop = DeepLinkService.parseUri(link.uri)!.loop!;
          expect(loop.duration, const Duration(seconds: 9));
          expect(loop.points, hasLength(3));
          for (var i = 0; i < points.length; i++) {
            final actual = loop.points[i];
            final expected = points[i];
            expect(actual.view.zoom,
                closeTo(expected.view.zoom, expected.view.zoom * 5e-7));
            expect(
                (actual.view.pan.x - expected.view.pan.x).abs() *
                    expected.view.zoom *
                    4096,
                lessThan(0.01));
            expect(
                (actual.view.pan.y - expected.view.pan.y).abs() *
                    expected.view.zoom *
                    4096,
                lessThan(0.01));
            expect(actual.view.rotation, expected.view.rotation);
            expect(actual.params.keys, unorderedEquals(expected.params.keys));
            for (final entry in expected.params.entries) {
              final value = entry.value;
              expect(
                  actual.params[entry.key],
                  value is double
                      ? closeTo(value, value.abs() * 5e-12)
                      : value);
            }
          }
        }
      });

      test('eight points fit; empty deltas preserve equivalent points', () {
        final link = build(List.filled(8, a));
        expect(link.loopOmitted, isFalse);
        expect(link.uri.queryParameters['l'],
            payload({'d': 9, 'k': List.filled(7, {})}));
        final loop = DeepLinkService.parseUri(link.uri)!.loop!;
        expect(loop.points, hasLength(8));
        for (final point in loop.points) {
          expect(point.view.zoom, loop.points.first.view.zoom);
          expect(point.view.pan, loop.points.first.view.pan);
          expect(point.view.rotation, loop.points.first.view.rotation);
          expect(point.params, loop.points.first.params);
        }
      });

      test('omits the loop at each size limit and still links to A', () {
        LooperPoint withParams(Map<String, Object> params) =>
            LooperPoint(view: a.view, params: {...a.params, ...params});
        final longDelta = {for (var i = 0; i < 6; i++) 'param$i': 'x' * 200};
        final bigA =
            withParams({for (var i = 0; i < 15; i++) 'shared$i': 'x' * 230});
        final bigB = LooperPoint(
          view: a.view,
          params: {
            ...bigA.params,
            for (var i = 0; i < 4; i++) 'shared$i': 'y' * 230
          },
        );
        expect(build([bigA, bigA]).loopOmitted, isFalse);
        expect(
            build([
              a,
              withParams({for (var i = 0; i < 4; i++) 'shared$i': 'y' * 230})
            ]).loopOmitted,
            isFalse);
        for (final points in [
          List.filled(9, a),
          [a, withParams(longDelta)],
          [
            a,
            withParams({'label': 'x' * 257})
          ],
          [bigA, bigB]
        ]) {
          final link = build(points);
          expect(link.loopOmitted, isTrue);
          expect(link.uri.queryParameters, isNot(contains('l')));
          final data = DeepLinkService.parseUri(link.uri)!;
          expect(data.type, 'julia');
          expect(data.toViewState().zoom,
              closeTo(a.view.zoom, a.view.zoom * 5e-7));
          expect(data.loop, isNull);
        }
      });

      test('invalid loop payloads do not invalidate the main state', () {
        for (final invalid in [
          '*',
          base64Url.encode(utf8.encode('not json')),
          'a' * 1501,
          payload({
            'd': 0,
            'k': [{}]
          }),
          payload({
            'd': 16,
            'k': [{}]
          }),
          payload({
            'd': 9.5,
            'k': [{}]
          }),
          payload({'d': 9, 'k': List.filled(8, {})}),
          payload({
            'd': 9,
            'k': [0]
          }),
          payload({
            'd': 9,
            'k': [
              {'z': '3'}
            ]
          }),
        ]) {
          final data = DeepLinkService.parseIncomingLink(
              'fractalforge://view?t=julia&z=2&l=$invalid')!;
          expect(data.toViewState().zoom, 2);
          expect(data.loop, isNull, reason: invalid);
        }
        final valid = payload({
          'd': 9,
          'k': [{}]
        });
        expect(
            DeepLinkService.parseIncomingLink(
                'fractalforge://view?t=julia&l=$valid&l=$valid'),
            isNull);
      });
    });

    group('lifecycle', () {
      const channel = MethodChannel('com.fractalforge/deeplink');

      Future<void> deliverLink(String query) async {
        final encoded = const StandardMethodCodec().encodeMethodCall(
          MethodCall('onDeepLink', 'fractalforge://view?$query'),
        );
        final completer = Completer<ByteData?>();
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(channel.name, encoded, completer.complete);
        await completer.future;
      }

      tearDown(() async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      test('drains buffered links once, then broadcasts live links', () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async => null);
        final service = DeepLinkService();
        addTearDown(service.dispose);
        await service.initialize();
        await deliverLink('type=mandelbrot');
        await deliverLink('type=julia');
        await deliverLink('type=mandelbrot&unused=${'a' * 4097}');

        final first = <String>[];
        final second = <String>[];
        final stream = service.linkStream;
        final firstSub = stream.listen((link) => first.add(link.type));
        final secondSub = stream.listen((link) => second.add(link.type));
        await Future<void>.delayed(Duration.zero);
        expect(first, ['mandelbrot', 'julia']);
        expect(second, isEmpty);

        await deliverLink('type=mandelbulb');
        await Future<void>.delayed(Duration.zero);
        expect(first, ['mandelbrot', 'julia', 'mandelbulb']);
        expect(second, ['mandelbulb']);
        await firstSub.cancel();
        await secondSub.cancel();

        final resub = stream.listen((link) => second.add(link.type));
        await Future<void>.delayed(Duration.zero);
        expect(second, ['mandelbulb']);
        await resub.cancel();
      });

      test('dispose ignores late platform deep links', () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async => null);
        final service = DeepLinkService();
        final events = <DeepLinkData>[];
        final sub = service.linkStream.listen(events.add);

        await service.initialize();
        service.dispose();
        await sub.cancel();

        await deliverLink('type=mandelbrot');

        expect(events, isEmpty);
      });
    });

    group('parseIncomingLink', () {
      test('parses string payloads from platform channels', () {
        final data = DeepLinkService.parseIncomingLink(
          'fractalforge://view?type=mandelbrot&zoom=5',
        );

        expect(data, isNotNull);
        expect(data!.type, 'mandelbrot');
        expect(data.zoom, 5.0);
      });

      test('ignores malformed or non-string platform payloads', () {
        expect(DeepLinkService.parseIncomingLink(null), isNull);
        expect(DeepLinkService.parseIncomingLink(42), isNull);
        expect(DeepLinkService.parseIncomingLink(''), isNull);
        expect(
          DeepLinkService.parseIncomingLink('fractalforge://view?type=%'),
          isNull,
        );
      });
    });

    group('share link limits', () {
      String encodePayload(String json) =>
          base64Url.encode(utf8.encode(json)).replaceAll('=', '');

      Uri linkWith(Map<String, String> query) => Uri(
            scheme: 'fractalforge',
            host: 'view',
            queryParameters: {'type': 'mandelbrot', ...query},
          );

      void expectRefusal(DeepLinkData? Function() parse, String limit) {
        final logger = AppLogger.instance;
        final before = logger.entries;
        expect(parse(), isNull);
        final added = logger.entries.where((entry) => !before.contains(entry));
        expect(added, hasLength(1));
        expect(added.single.level, LogLevel.warn);
        expect(added.single.category, 'deeplink');
        expect(added.single.message, contains(limit));
      }

      test('caps the complete incoming URL, including unknown query values',
          () {
        final prefix = '${linkWith({})}&unused=';
        final atLimit = prefix.padRight(4096, 'a');
        final overLimit = '${atLimit}a';
        expect(DeepLinkService.parseIncomingLink(atLimit)?.type, 'mandelbrot');
        expect(
            DeepLinkService.parseUri(Uri.parse(atLimit))?.type, 'mandelbrot');
        expectRefusal(() => DeepLinkService.parseIncomingLink(overLimit),
            'maxLinkLength');
        expectRefusal(() => DeepLinkService.parseUri(Uri.parse(overLimit)),
            'maxLinkLength');

        // URI normalization strips the default HTTPS port. The platform
        // entry point must still check the string it was given.
        final raw = 'https://fractal.trebuchetdynamics.com:443/view'
                '?type=mandelbrot&unused='
            .padRight(4097, 'a');
        expect(DeepLinkService.parseUri(Uri.parse(raw))?.type, 'mandelbrot');
        expectRefusal(
            () => DeepLinkService.parseIncomingLink(raw), 'maxLinkLength');
      });

      test('caps the browser address before its host and path are removed', () {
        const prefix = 'http://localhost:8880/view?type=mandelbrot&unused=';
        final atLimit = prefix.padRight(4096, 'a');
        expect(DeepLinkService.parseBrowserUri(Uri.parse(atLimit))?.type,
            'mandelbrot');
        expectRefusal(
            () => DeepLinkService.parseBrowserUri(Uri.parse('${atLimit}a')),
            'maxLinkLength');
      });

      test('caps the encoded payload before attempting to decode it', () {
        // JSON allows trailing whitespace. 2250 bytes encode to 3000 chars.
        final atLimit = encodePayload('{"iterations":100}'.padRight(2250));
        expect(atLimit, hasLength(3000));
        DeepLinkData? parse(String payload) =>
            DeepLinkService.parseUri(linkWith({'p': payload}));
        expect(parse(atLimit)?.extraParams, {'iterations': 100});
        // This length is also invalid base64: it must refuse, not ignore p.
        expectRefusal(() => parse('${atLimit}a'), 'maxPayloadLength');
      });

      test('caps readable and compact parameter counts together', () {
        for (final mixed in [false, true]) {
          final readable = mixed ? 127 : 128;
          final atLimit = {
            // Count both entries even when the readable value overrides p.
            if (mixed) 'p': encodePayload('{"k0":1}'),
            for (var i = 0; i < readable; i++) 'param.k$i': '2',
          };
          final parsed = DeepLinkService.parseUri(linkWith(atLimit));
          expect(parsed?.extraParams, hasLength(readable));
          expect(parsed?.extraParams['k0'], 2);
          expectRefusal(
              () => DeepLinkService.parseUri(
                  linkWith({...atLimit, 'param.k$readable': '2'})),
              'maxParameterCount');
        }
      });

      test('counts p.* with both legacy parameter encodings', () {
        final atLimit = {
          'p': encodePayload('{"k0":1}'),
          'param.k0': '3',
          for (var i = 0; i < 126; i++) 'p.k$i': '2',
        };
        expect(DeepLinkService.parseUri(linkWith(atLimit))?.extraParams,
            hasLength(126));
        expectRefusal(
            () => DeepLinkService.parseUri(
                linkWith({...atLimit, 'p.k126': '[]'})),
            'maxParameterCount');
        expectRefusal(
            () => DeepLinkService.parseUri(
                linkWith({'p.prime': jsonEncode('7' * 257)})),
            'maxStringLength');
      });

      test('caps decoded string values in either parameter encoding', () {
        for (final compact in [false, true]) {
          DeepLinkData? parse(String prime, {bool override = false}) =>
              DeepLinkService.parseUri(linkWith({
                'type': 'number_wall',
                if (compact) 'p': encodePayload(jsonEncode({'prime': prime})),
                if (!compact || override)
                  'param.prime': jsonEncode(override ? '7' : prime),
              }));
          final atLimit = '7'.padRight(256, '1');
          expect(parse(atLimit)?.extraParams['prime'], atLimit);
          expectRefusal(() => parse('${atLimit}1'), 'maxStringLength');
          if (compact) {
            expectRefusal(
                () => parse('${atLimit}1', override: true), 'maxStringLength');
          }
        }
      });

      test('all registered defaults fit and replay in both web link forms', () {
        for (final module in ModuleRegistry().modules) {
          final preset = module.defaultPreset;
          for (final readable in [false, true]) {
            final reason =
                '${module.id} (${readable ? 'readable' : 'compact'})';
            final uri = DeepLinkService.buildWebUri(
              moduleId: module.id,
              params: preset.params,
              view: preset.view,
              readable: readable,
              includeDefaults: readable,
            );
            expect(uri.toString().length, lessThanOrEqualTo(4096),
                reason: reason);
            final payload = uri.queryParameters['p'] ?? '';
            expect(payload.length, lessThanOrEqualTo(3000), reason: reason);
            final parsed = readable
                ? DeepLinkService.parseBrowserUri(uri)
                : DeepLinkService.parseUri(uri);
            expect(parsed?.type, module.id, reason: reason);
            if (readable) {
              expect(parsed!.extraParams, preset.params, reason: reason);
            } else {
              _expectParameterReplay({
                for (final param in module.parameters)
                  if (preset.params.containsKey(param.id))
                    param.id: param.defaultValue,
                ...parsed!.extraParams,
              }, preset.params, reason: reason);
            }
            expect(parsed.extraParams.length, lessThanOrEqualTo(128),
                reason: reason);
            for (final value in parsed.extraParams.values.whereType<String>()) {
              expect(value.length, lessThanOrEqualTo(256), reason: reason);
            }
          }
        }
      });
    });

    group('trajectory share links', () {
      final defaults = OrbitTrajectorySettings.defaultsFor('lorenz_2d');
      final trajectory = defaults.copyWith(
        seed: const OrbitPoint(-0.25, 0.75, 1),
        stepSize: 0.012345,
      );

      test('round-trips non-default settings in the session JSON shape', () {
        final view =
            FractalViewState.initial().copyWith(trajectory: trajectory);
        final web = DeepLinkService.buildWebUri(
          moduleId: 'lorenz_2d',
          params: const {},
          view: view,
        );
        final native = DeepLinkService.buildUri(
          moduleId: 'lorenz_2d',
          params: const {},
          view: view,
        );
        for (final uri in [web, native]) {
          final payload = uri.queryParametersAll['tr']!.single;
          expect(payload, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
          final padded = base64Url.normalize(payload);
          expect(jsonDecode(utf8.decode(base64Url.decode(padded))),
              trajectory.toJson());
          final data = DeepLinkService.parseUri(uri)!;
          expect(data.trajectory, trajectory);
          expect(data.toViewState().trajectory, trajectory);
        }
      });

      test('rounds the seed and step size to six decimal places', () {
        final uri = DeepLinkService.buildWebUri(
          moduleId: 'lorenz_2d',
          params: const {},
          view: FractalViewState.initial().copyWith(
            trajectory: trajectory.copyWith(
              seed: const OrbitPoint(-0.123456789, 0.75, 1),
              stepSize: 0.0123456789,
            ),
          ),
        );
        expect(
            DeepLinkService.parseUri(uri)!.toViewState().trajectory,
            trajectory.copyWith(
              seed: const OrbitPoint(-0.123457, 0.75, 1),
              stepSize: 0.012346,
            ));
      });

      test('does not round a valid positive step down to zero', () {
        final smallStep = trajectory.copyWith(stepSize: 0.0000001);
        final uri = DeepLinkService.buildWebUri(
          moduleId: 'lorenz_2d',
          params: const {},
          view: FractalViewState.initial().copyWith(trajectory: smallStep),
        );
        expect(
            DeepLinkService.parseUri(uri)!.toViewState().trajectory, smallStep);
      });

      test('omits tr for default trajectories and non-trajectory modules', () {
        for (final (moduleId, settings) in [
          ('lorenz_2d', defaults),
          ('mandelbrot', null),
          ('mandelbrot', trajectory),
        ]) {
          final uri = DeepLinkService.buildWebUri(
            moduleId: moduleId,
            params: const {},
            view: FractalViewState.initial().copyWith(trajectory: settings),
          );
          expect(uri.queryParameters, isNot(contains('tr')));
          expect(DeepLinkService.parseUri(uri)!.toViewState().trajectory,
              OrbitTrajectorySettings.defaultsForOrNull(moduleId));
        }
      });

      test('an old Lorenz link opens the default trajectory', () {
        final data = DeepLinkService.parseIncomingLink(
            'fractalforge://view?type=lorenz_2d')!;
        expect(data.trajectory, isNull);
        expect(data.toViewState().trajectory, defaults);
      });

      test('ignores invalid tr, warning exactly once per link', () {
        final logger = AppLogger.instance;
        for (final payload in [
          '%%%',
          base64Url.encode(utf8.encode('not JSON')),
          base64Url.encode(utf8.encode('null')),
          base64Url.encode(utf8.encode('{"version":1}')),
          base64Url.encode(utf8.encode(jsonEncode({
            ...trajectory.toJson(),
            'stepSize': 0,
          }))),
          // A native int can overflow when the model sums both step counts.
          base64Url.encode(utf8.encode(jsonEncode(trajectory.toJson())
              .replaceFirst('"burnInSteps":${trajectory.burnInSteps}',
                  '"burnInSteps":9223372036854775807'))),
          base64Url.encode(utf8.encode(jsonEncode(
              OrbitTrajectorySettings.defaultsFor('four_wing').toJson()))),
        ]) {
          final before = logger.entries;
          final data = DeepLinkService.parseIncomingLink(
              'fractalforge://view?type=lorenz_2d&tr=$payload')!;
          expect(data.trajectory, isNull);
          expect(data.toViewState().trajectory, defaults);
          final added =
              logger.entries.where((entry) => !before.contains(entry));
          expect(added, hasLength(1));
          expect(added.single.level, LogLevel.warn);
          expect(added.single.category, 'deeplink');
          expect(added.single.message, 'Ignored invalid trajectory settings');
        }
      });

      test('rejects duplicate tr parameters', () {
        expect(
          DeepLinkService.parseIncomingLink(
              'fractalforge://view?type=lorenz_2d&tr=a&tr=b'),
          isNull,
        );
      });
    });

    group('parseUri', () {
      test('parses basic fractalforge:// URL', () {
        final uri = Uri.parse('fractalforge://view?type=mandelbrot');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.type, 'mandelbrot');
      });

      test('parses URL with zoom and pan parameters', () {
        final uri = Uri.parse(
            'fractalforge://view?type=mandelbrot&zoom=10&x=-0.5&y=0.1');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.type, 'mandelbrot');
        expect(data.zoom, 10.0);
        expect(data.x, -0.5);
        expect(data.y, 0.1);
      });

      test('parses URL with 3D rotation parameters', () {
        final uri = Uri.parse(
            'fractalforge://view?type=mandelbulb&rotX=0.5&rotY=0.3&rotZ=0.1');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.type, 'mandelbulb');
        expect(data.rotX, 0.5);
        expect(data.rotY, 0.3);
        expect(data.rotZ, 0.1);
      });

      test('parses URL with fractal parameters', () {
        final uri = Uri.parse(
            'fractalforge://view?type=julia&iterations=200&colorScheme=2&juliaX=-0.7&juliaY=0.27');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.type, 'julia');
        expect(data.iterations, 200);
        expect(data.colorScheme, 2);
        expect(data.juliaX, -0.7);
        expect(data.juliaY, 0.27);
      });

      test('parses decimal integer parameters like generated links do', () {
        final uri = Uri.parse(
          'fractalforge://view?type=mandelbrot&iterations=120.5&colorScheme=2.0',
        );
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.iterations, 121);
        expect(data.colorScheme, 2);
      });

      test('returns null for non-fractalforge scheme', () {
        final uri = Uri.parse('https://example.com/view?type=mandelbrot');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('returns null for missing type parameter', () {
        final uri = Uri.parse('fractalforge://view?zoom=10');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('parses https://fractal.trebuchetdynamics.com universal link', () {
        final uri = Uri.parse(
            'https://fractal.trebuchetdynamics.com/?type=mandelbrot&zoom=5');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.type, 'mandelbrot');
        expect(data.zoom, 5.0);
      });

      test('characterizes accepted deep-link route variants', () {
        final acceptedLinks = [
          'fractalforge://view?type=mandelbrot',
          'fractalforge://view/?type=mandelbrot',
          'fractalforge:/view?type=mandelbrot',
          'fractalforge:view?type=mandelbrot',
          'https://fractal.trebuchetdynamics.com/?type=mandelbrot',
          'https://fractal.trebuchetdynamics.com/view?type=mandelbrot',
          'https://fractal.trebuchetdynamics.com/view/?type=mandelbrot',
          'https://fractalforge.app/?type=mandelbrot',
          'https://fractalforge.app/view?type=mandelbrot',
          'https://fractalforge.app/view/?type=mandelbrot',
          'https://www.fractalforge.app/?type=mandelbrot',
          'https://www.fractalforge.app/view?type=mandelbrot',
          'https://www.fractalforge.app/view/?type=mandelbrot',
        ];

        for (final link in acceptedLinks) {
          expect(
            DeepLinkService.parseUri(Uri.parse(link))?.type,
            'mandelbrot',
            reason: link,
          );
        }
      });

      test('rejects custom-scheme route authority/path ambiguity', () {
        final rejectedLinks = [
          'fractalforge://other/view?type=mandelbrot',
          'fractalforge://view/settings?type=mandelbrot',
          'fractalforge://view/view?type=mandelbrot',
        ];

        for (final link in rejectedLinks) {
          expect(
            DeepLinkService.parseUri(Uri.parse(link)),
            isNull,
            reason: link,
          );
        }
      });

      test('rejects https universal links outside the view route', () {
        final uri = Uri.parse(
            'https://fractalforge.app/settings?type=mandelbrot&zoom=5');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('rejects duplicate recognized parameters instead of guessing', () {
        final uri = Uri.parse(
          'fractalforge://view?type=mandelbrot&type=julia&zoom=5',
        );
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('rejects duplicate optional parameters instead of truncating', () {
        final uri = Uri.parse(
          'fractalforge://view?type=mandelbrot&zoom=5&zoom=abc',
        );
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('ignores duplicate unrecognized parameters', () {
        final uri = Uri.parse(
          'fractalforge://view?type=mandelbrot&utm=a&utm=b&zoom=5',
        );
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.type, 'mandelbrot');
        expect(data.zoom, 5.0);
      });

      test('rejects duplicates for every generated deep-link parameter', () {
        final generated = DeepLinkService.buildUri(
          moduleId: 'julia',
          params: const {
            'iterations': 200,
            'bailout': 4.5,
            'colorScheme': 2,
            'power': 8.0,
            'juliaX': -0.7,
            'juliaY': 0.27,
          },
          view: FractalViewState(
            pan: Vector2(-0.5, 0.25),
            zoom: 5.0,
            rotation: Vector3(0.1, 0.2, 0.3),
          ),
        );

        for (final paramName in generated.queryParameters.keys) {
          final duplicated = generated.replace(
            query: '${generated.query}&$paramName=duplicate',
          );

          expect(
            DeepLinkService.parseUri(duplicated),
            isNull,
            reason: '$paramName must be part of duplicate detection',
          );
        }
      });
    });

    group('buildUri', () {
      test('builds basic URL with type only', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {},
          view: FractalViewState.initial(),
        );

        expect(uri.scheme, 'fractalforge');
        expect(uri.host, 'view');
        expect(uri.queryParameters['type'], 'mandelbrot');
      });

      test('rejects unsafe module IDs before generating unreplayable links',
          () {
        expect(
          () => DeepLinkService.buildUri(
            moduleId: 'mandelbrot<script>',
            params: const {},
            view: FractalViewState.initial(),
          ),
          throwsArgumentError,
        );
      });

      test('includes zoom when not default', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {},
          view: FractalViewState(
            pan: Vector2.zero(),
            zoom: 5.0,
            rotation: Vector3.zero(),
          ),
        );

        expect(uri.queryParameters['zoom'], '5');
      });

      test('includes pan coordinates when not zero', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {},
          view: FractalViewState(
            pan: Vector2(-0.5, 0.25),
            zoom: 1.0,
            rotation: Vector3.zero(),
          ),
        );

        expect(uri.queryParameters['x'], '-0.5');
        expect(uri.queryParameters['y'], '0.25');
      });

      test('includes rotation for 3D fractals', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbulb',
          params: {},
          view: FractalViewState(
            pan: Vector2.zero(),
            zoom: 1.0,
            rotation: Vector3(0.5, 0.3, 0.1),
          ),
        );

        expect(uri.queryParameters['rotX'], '0.5');
        expect(uri.queryParameters['rotY'], '0.3');
        expect(uri.queryParameters['rotZ'], '0.1');
      });

      test('includes fractal parameters', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {
            'iterations': 200,
            'colorScheme': 2,
            'bailout': 4.5,
          },
          view: FractalViewState.initial(),
        );

        expect(uri.queryParameters['iterations'], '200');
        expect(uri.queryParameters['colorScheme'], '2');
        expect(uri.queryParameters['bailout'], '4.5');
      });

      test('includes a compact payload for all runtime params', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {
            'iterations': 200,
            'colorScheme': 2,
            'orbitTrapEnabled': true,
            'customFloat': 0.125,
          },
          view: FractalViewState.initial(),
        );

        expect(uri.queryParameters['p'], isNotEmpty);
        final parsed = DeepLinkService.parseUri(uri)!;
        expect(parsed.toParams()['orbitTrapEnabled'], isTrue);
        expect(parsed.toParams()['customFloat'], 0.125);
        expect(parsed.toParams()['iterations'], 200);
        expect(parsed.toParams()['colorScheme'], 2);
      });

      test('web share URL keeps params only in compact p.* fields', () {
        final view = FractalViewState(
          pan: Vector2(0.01360885426402092, -0.11394243687391281),
          zoom: 0.47309564631537143,
          rotation: Vector3.zero(),
        );
        const params = {
          'iterations': 181,
          'bailout': 4.25,
          'colorScheme': 0,
          'power': 7.5,
        };
        final uri = DeepLinkService.buildWebUri(
          moduleId: 'f0100_multibrot_d_6_5',
          params: params,
          view: view,
        );

        expect(uri.queryParameters['t'], 'f0100_multibrot_d_6_5');
        expect(uri.queryParameters['z'], '0.4730956');
        expect(uri.queryParameters['type'], isNull);
        expect(uri.queryParameters['zoom'], isNull);
        expect(uri.queryParameters['p'], isNull);
        for (final entry in params.entries) {
          expect(uri.queryParameters[entry.key], isNull);
          expect(uri.queryParameters['p.${entry.key}'], '${entry.value}');
        }

        final parsed = DeepLinkService.parseUri(uri)!;
        _expectParameterReplay(parsed.toParams(), params);
        _expectCompactViewReplay(parsed.toViewState(), view);
      });

      test('includes controller-only visual state', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: const {},
          view: FractalViewState.initial(),
          transparentBackground: true,
          rotationLocked: true,
          glowEnabled: true,
          glowSigma: 2.5,
          glowIntensity: 0.75,
          kaleidoscopeEnabled: true,
          kaleidoscopeSectors: 12,
          kaleidoscopeMirror: false,
          kaleidoscopeRotation: 0.125,
          kaleidoscopeMirrorMode: 2,
        );

        final parsed = DeepLinkService.parseUri(uri)!;
        expect(parsed.transparentBackground, isTrue);
        expect(parsed.rotationLocked, isTrue);
        expect(parsed.glowEnabled, isTrue);
        expect(parsed.glowSigma, 2.5);
        expect(parsed.glowIntensity, 0.75);
        expect(parsed.kaleidoscopeEnabled, isTrue);
        expect(parsed.kaleidoscopeSectors, 12);
        expect(parsed.kaleidoscopeMirror, isFalse);
        expect(parsed.kaleidoscopeRotation, 0.125);
        expect(parsed.kaleidoscopeMirrorMode, 2);
      });

      test('can include default camera and visual state for exact shared links',
          () {
        final uri = DeepLinkService.buildWebUri(
          moduleId: 'talis',
          params: const {
            'iterations': 500,
            'bailout': 4.0,
            'colorScheme': 14,
          },
          view: FractalViewState.initial(),
          includeDefaults: true,
        );

        expect(uri.queryParameters['z'], '1');
        expect(uri.queryParameters['x'], '0');
        expect(uri.queryParameters['y'], '0');
        expect(uri.queryParameters['rx'], '0');
        expect(uri.queryParameters['ry'], '0');
        expect(uri.queryParameters['rz'], '0');
        expect(uri.queryParameters['transparent'], 'false');
        expect(uri.queryParameters['rotationLocked'], 'false');
        expect(uri.queryParameters['glowEnabled'], 'false');
        expect(uri.queryParameters['glowSigma'], '1');
        expect(uri.queryParameters['glowIntensity'], '0.35');
        expect(uri.queryParameters['kaleidoscopeEnabled'], 'false');
        expect(uri.queryParameters['kaleidoscopeSectors'], '8');
        expect(uri.queryParameters['kaleidoscopeMirror'], 'true');
        expect(uri.queryParameters['kaleidoscopeRotation'], '0');
        expect(uri.queryParameters['kaleidoscopeMirrorMode'], '0');

        final parsed = DeepLinkService.parseUri(uri)!;
        expect(parsed.toParams()['iterations'], 500);
        expect(
            parsed.toParams(), isNot(contains('bailout'))); // Schema default.
        expect(parsed.toParams()['colorScheme'], 14);
        expect(parsed.toViewState().zoom, 1.0);
        expect(parsed.transparentBackground, isFalse);
        expect(parsed.kaleidoscopeMirror, isTrue);
      });

      test('uses runtime Julia parameter names when building URL aliases', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'julia',
          params: {
            'juliaCReal': -0.7,
            'juliaCImag': 0.27015,
          },
          view: FractalViewState.initial(),
        );

        expect(uri.queryParameters['juliaX'], '-0.7');
        expect(uri.queryParameters['juliaY'], '0.27015');
      });

      test('formats finite double-valued integer params like runtime readers',
          () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {
            'iterations': 120.5,
            'colorScheme': 2.0,
          },
          view: FractalViewState.initial(),
        );

        expect(uri.queryParameters['iterations'], '121');
        expect(uri.queryParameters['colorScheme'], '2');
      });

      test('omits unsupported parameter values instead of minting fallbacks',
          () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {
            'iterations': true,
            'colorScheme': Object(),
            'bailout': 'not-a-number',
            'power': double.nan,
            'juliaX': double.infinity,
            'juliaY': false,
          },
          view: FractalViewState.initial(),
        );

        expectNoQueryParameters(uri, const [
          'iterations',
          'colorScheme',
          'bailout',
          'power',
          'juliaX',
          'juliaY',
        ]);
      });

      test('omits out-of-range parameters instead of creating clamped links',
          () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {
            'iterations': 10001,
            'colorScheme': -1,
            'bailout': 0.5,
            'power': 21,
            'juliaX': 10000000001,
            'juliaY': -10000000001,
          },
          view: FractalViewState.initial(),
        );

        expectNoQueryParameters(uri, const [
          'iterations',
          'colorScheme',
          'bailout',
          'power',
          'juliaX',
          'juliaY',
        ]);
      });

      test(
          'omits invalid view values instead of throwing or minting clamped links',
          () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: const {},
          view: FractalViewState(
            pan: Vector2(double.nan, 1e20),
            zoom: double.infinity,
            rotation: Vector3(double.negativeInfinity, 0.5, -1e20),
          ),
        );

        expectNoQueryParameters(uri, const ['zoom', 'x', 'y', 'rotX', 'rotZ']);
        expect(uri.queryParameters['rotY'], '0.5');
      });

      test('omits default values for cleaner URLs', () {
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: {},
          view: FractalViewState.initial(),
        );

        // Default values should not be included
        expectNoQueryParameters(uri, const ['zoom', 'x', 'y', 'rotX']);
      });
    });

    group('DeepLinkData', () {
      test('toViewState creates correct FractalViewState', () {
        final data = DeepLinkData(
          type: 'mandelbrot',
          zoom: 5.0,
          x: -0.5,
          y: 0.25,
          rotX: 0.1,
          rotY: 0.2,
          rotZ: 0.3,
        );

        final viewState = data.toViewState();

        expect(viewState.zoom, closeTo(5.0, 0.001));
        expect(viewState.pan.x, closeTo(-0.5, 0.001));
        expect(viewState.pan.y, closeTo(0.25, 0.001));
        expect(viewState.rotation.x, closeTo(0.1, 0.001));
        expect(viewState.rotation.y, closeTo(0.2, 0.001));
        expect(viewState.rotation.z, closeTo(0.3, 0.001));
      });

      test('toViewState handles null values with defaults', () {
        final data = DeepLinkData(type: 'mandelbrot');

        final viewState = data.toViewState();

        expect(viewState.zoom, 1.0);
        expect(viewState.pan.x, 0.0);
        expect(viewState.pan.y, 0.0);
        expect(viewState.rotation.x, 0.0);
        expect(viewState.rotation.y, 0.0);
        expect(viewState.rotation.z, 0.0);
      });

      test('toParams extracts fractal parameters', () {
        final data = DeepLinkData(
          type: 'mandelbrot',
          iterations: 200,
          colorScheme: 2,
          bailout: 4.5,
          power: 8.0,
        );

        final params = data.toParams();

        expect(params['iterations'], 200);
        expect(params['colorScheme'], 2);
        expect(params['bailout'], 4.5);
        expect(params['power'], 8.0);
      });

      test('maps URL Julia constants to runtime module parameter IDs', () {
        final data = DeepLinkService.parseUri(
          Uri.parse(
            'fractalforge://view?type=julia&juliaX=-0.7&juliaY=0.27015',
          ),
        );

        final params = data!.toParams();

        expect(params['juliaCReal'], -0.7);
        expect(params['juliaCImag'], 0.27015);
        expectNoKeys(params, const ['juliaX', 'juliaY']);
      });

      test('toParams omits null values', () {
        final data = DeepLinkData(
          type: 'mandelbrot',
          iterations: 200,
        );

        final params = data.toParams();

        expect(params.containsKey('iterations'), isTrue);
        expectNoKeys(params, const ['colorScheme', 'bailout']);
      });
    });

    test('browser locations support previews without loosening native links',
        () {
      final uri = Uri.parse('http://localhost:8880/?type=julia&zoom=7');
      expect(DeepLinkService.parseUri(uri), isNull);
      final parsed = DeepLinkService.parseBrowserUri(uri)!;
      expect(parsed.type, 'julia');
      expect(parsed.zoom, 7);
    });

    group('buildWebUri', () {
      test('compacts and replays the owner’s legacy Mix Julia link', () {
        const legacyUrl = 'https://fractal.trebuchetdynamics.com/'
            '?t=mix_julia_2_3&z=0.3250739192503873&x=0.09752664471279832'
            '&y=0.06258142281285735&rz=-0.20336745728842753'
            '&p=eyJ-YiI6Ni43MzA3MiwifmMiOjEsIn5pIjo0NDYsImp1bGlhSW1hZyI6LTAuMjMyODY0MDAwMDAwMDAwMDIsImp1bGlhTW9kZSI6MC4wLCJqdWxpYVJlYWwiOi0wLjgxNzczNiwibWl4QSI6MC44Nzc3MiwibWl4QiI6LTIuNTQ1MDQsIm1peEQiOi0wLjMsIm1peEYiOjQuNTkwNjQsIm1peEciOjAuNTU0OTYsIm1peEgiOjAuNDc2MjQsIm1peEsiOjEuMzQyMDgwMDAwMDAwMDAwMn0';
        final original = DeepLinkService.parseIncomingLink(legacyUrl)!;
        final params = original.toParams();
        expect(original.type, 'mix_julia_2_3');
        expect(params, {
          'bailout': 6.73072,
          'colorScheme': 1,
          'iterations': 446,
          'juliaImag': -0.23286400000000002,
          'juliaMode': 0.0,
          'juliaReal': -0.817736,
          'mixA': 0.87772,
          'mixB': -2.54504,
          'mixD': -0.3,
          'mixF': 4.59064,
          'mixG': 0.55496,
          'mixH': 0.47624,
          'mixK': 1.3420800000000002,
        });
        final view = original.toViewState();
        final uri = DeepLinkService.buildWebUri(
          moduleId: original.type,
          params: params,
          view: view,
        );
        expect(uri.toString().length, lessThanOrEqualTo(320));
        expect(uri.queryParameters['p'], isNull);
        expect(uri.queryParameters['p.juliaImag'], '-0.232864');
        expect(uri.queryParameters['p.juliaMode'], '0');
        expect(uri.queryParameters['x'], '0.097527');
        expect(uri.queryParameters['y'], '0.062581');
        expect(uri.queryParameters['rz'], '-0.203367');
        final parsed = DeepLinkService.parseUri(uri)!;
        expect(parsed.type, original.type);
        _expectParameterReplay(parsed.toParams(), params);
        _expectCompactViewReplay(parsed.toViewState(), view);
      });

      test('omits rounded schema defaults but always writes colorScheme', () {
        final registry = ModuleRegistry();
        for (final id in ['mandelbrot', 'burning_ship', 'newton_z3']) {
          final defaults = {
            for (final param in registry.byId(id).parameters)
              param.id: param.defaultValue,
          };
          final iterations = defaults['iterations']! as num;
          final bailout = defaults['bailout']! as num;
          for (final edited in [false, true]) {
            final uri = DeepLinkService.buildWebUri(
              moduleId: id,
              params: {
                ...defaults,
                if (edited) ...{
                  'iterations': iterations + 1,
                  'bailout': bailout + 1e-13,
                },
              },
              view: FractalViewState.initial(),
            );
            expect(uri.queryParameters['p'], isNull, reason: id);
            expect(uri.queryParameters.keys.where((k) => k.startsWith('p.')),
                unorderedEquals(['p.colorScheme', if (edited) 'p.iterations']),
                reason: id);
            expect(DeepLinkService.parseUri(uri)!.toParams(), {
              'colorScheme': defaults['colorScheme'],
              if (edited) 'iterations': iterations + 1,
            });
          }
        }
      });

      test('always writes a default string and round-trips a changed bool', () {
        final module = ModuleRegistry().byId('number_wall');
        final defaults = {
          for (final param in module.parameters) param.id: param.defaultValue,
        };
        for (final edited in [false, true]) {
          final uri = DeepLinkService.buildWebUri(
            moduleId: module.id,
            params: {...defaults, if (edited) 'showGrid': true},
            view: FractalViewState.initial(),
          );
          expect(uri.queryParameters['p.prime'], jsonEncode(defaults['prime']));
          expect(uri.queryParameters['p.showGrid'], edited ? 'true' : isNull);
          expect(DeepLinkService.parseUri(uri)!.toParams(), {
            'colorScheme': defaults['colorScheme'],
            'prime': defaults['prime'],
            'source': defaults['source'],
            if (edited) 'showGrid': true,
          });
        }
      });

      test('compact web pan keeps full precision at zoom 1e12', () {
        final view = FractalViewState(
          pan: Vector2(-0.7436438870371512, 0.13182590420533016),
          zoom: 1e12,
          rotation: Vector3.zero(),
        );
        final uri = DeepLinkService.buildWebUri(
          moduleId: 'mandelbrot',
          params: const {},
          view: view,
        );
        expect(uri.queryParameters['x'], '-0.7436438870371512');
        expect(uri.queryParameters['y'], '0.13182590420533016');
        _expectCompactViewReplay(
            DeepLinkService.parseUri(uri)!.toViewState(), view);
      });

      test('compact view keeps shorter text and can round pan to whole units',
          () {
        for (final zoom in [1e-9, 2e-7]) {
          final view = FractalViewState(
            pan: Vector2(120.45, 1e-9),
            zoom: zoom,
            rotation: Vector3(1e-7, 0, 0),
          );
          final uri = DeepLinkService.buildWebUri(
            moduleId: 'mandelbrot',
            params: const {},
            view: view,
          );
          expect(uri.queryParameters['z'], zoom.toString());
          expect(uri.queryParameters['x'], '120');
          expect(uri.queryParameters['y'], '0');
          _expectCompactViewReplay(
              DeepLinkService.parseUri(uri)!.toViewState(), view);
        }
      });

      test('prefixed scalars are typed and not clamped by the codec', () {
        const base = 'https://fractal.trebuchetdynamics.com/view?';
        const params = {
          'power': -8,
          'iterations': 20000,
          'c': false,
          'd': 'blue & gold',
        };
        for (final prefix in ['p.', 'param.']) {
          final uri = Uri.parse('${base}t=julia&z=2').replace(
            queryParameters: {
              't': 'julia',
              'z': '2',
              for (final e in params.entries)
                '$prefix${e.key}': jsonEncode(e.value),
              '${prefix}k': '[]',
            },
          );
          final parsed = DeepLinkService.parseUri(uri)!;
          expect(parsed.type, 'julia');
          expect(parsed.zoom, 2);
          expect(parsed.toParams(), params);
        }
        final long = DeepLinkService.parseIncomingLink(
          '${base}type=julia&zoom=2&rotZ=0.25&iterations=190&juliaX=-0.4',
        )!;
        expect(long.type, 'julia');
        expect(long.zoom, 2);
        expect(long.rotZ, 0.25);
        expect(long.toParams(), {'iterations': 190, 'juliaCReal': -0.4});
      });

      test('explicit parameters override p; readable spelling wins ties', () {
        const base = 'https://fractal.trebuchetdynamics.com/view?t=julia';
        final payload = base64Url.encode(utf8.encode('{"~i":100}'));
        for (final order in [
          'p.iterations=200&param.iterations=300',
          'param.iterations=300&p.iterations=200',
        ]) {
          final parsed =
              DeepLinkService.parseIncomingLink('$base&$order&p=$payload');
          expect(parsed?.toParams(), {'iterations': 300});
        }
        final parsed = DeepLinkService.parseIncomingLink(
          '$base&p=$payload&p.iterations=200&param.iterations=null',
        );
        expect(parsed?.toParams(), {'iterations': 200});
        expect(DeepLinkService.parseIncomingLink('$base&p.a=1&p.a=2'), isNull);
      });

      test('readable web URLs preserve every parameter and visual setting', () {
        final params = <String, Object>{
          'iterations': 321,
          'power': 42.5,
          'orbitTrapEnabled': true,
          'label': 'blue & gold = #1',
          'custom': 0.123456789012345,
        };
        final view = FractalViewState(
          pan: Vector2(-0.743643887037151, 0.13182590420533),
          zoom: 1e9,
          rotation: Vector3(0.123456789, -0.25, 0.5),
        );
        final uri = DeepLinkService.buildWebUri(
          moduleId: 'mandelbrot',
          params: params,
          view: view,
          readable: true,
          includeDefaults: true,
          fluidModeEnabled: true,
          fluidStrength: 1.75,
          glowEnabled: true,
          glowSigma: 2.123456789,
          glowIntensity: 0.7123456789,
          kaleidoscopeEnabled: true,
          kaleidoscopeSectors: 12,
          kaleidoscopeMirror: false,
          kaleidoscopeRotation: 0.75123456789,
          kaleidoscopeMirrorMode: 2,
          rotationLocked: true,
          transparentBackground: true,
        );
        expect(uri.queryParameters['type'], 'mandelbrot');
        expect(uri.queryParameters['zoom'], '1000000000');
        expect(uri.queryParameters['param.iterations'], '321');
        expect(uri.queryParameters['p'], isNull);
        final restored = DeepLinkService.parseUri(uri)!;
        expect(restored.toParams(), params);
        expect(restored.toViewState().pan, view.pan);
        expect(restored.toViewState().zoom, view.zoom);
        expect(restored.toViewState().rotation, view.rotation);
        expect(restored.fluidModeEnabled, isTrue);
        expect(restored.fluidStrength, 1.75);
        expect(restored.glowEnabled, isTrue);
        expect(restored.glowSigma, 2.123456789);
        expect(restored.glowIntensity, 0.7123456789);
        expect(restored.kaleidoscopeEnabled, isTrue);
        expect(restored.kaleidoscopeSectors, 12);
        expect(restored.kaleidoscopeMirror, isFalse);
        expect(restored.kaleidoscopeRotation, 0.75123456789);
        expect(restored.kaleidoscopeMirrorMode, 2);
        expect(restored.rotationLocked, isTrue);
        expect(restored.transparentBackground, isTrue);
      });

      test(
          'readable parameters reject duplicate keys and ignore invalid values',
          () {
        expect(
            DeepLinkService.parseUri(Uri.parse(
              'https://fractal.trebuchetdynamics.com/?type=julia&param.a=1&param.a=2',
            )),
            isNull);
        final parsed = DeepLinkService.parseUri(Uri.parse(
          'https://fractal.trebuchetdynamics.com/?type=julia&param.a=%5B1%5D&param.b=NaN&param.c=false',
        ))!;
        expect(parsed.toParams(), {'c': false});
      });

      test('creates https URL on the Android App Link route', () {
        final uri = DeepLinkService.buildWebUri(
          moduleId: 'mandelbrot',
          params: {'iterations': 100},
          view: FractalViewState.initial(),
        );

        expect(uri.scheme, 'https');
        expect(uri.host, 'fractal.trebuchetdynamics.com');
        expect(uri.path, '/view');
        expect(uri.queryParameters['t'], 'mandelbrot');
        expect(uri.queryParameters['type'], isNull);
        expect(uri.queryParameters['iterations'], isNull);
        expect(DeepLinkService.parseUri(uri)!.toParams()['iterations'], 100);
      });
    });

    group('round-trip', () {
      test('URL can be built and parsed back to same data', () {
        final originalView = FractalViewState(
          pan: Vector2(-0.747, 0.1),
          zoom: 25.0,
          rotation: Vector3.zero(),
        );
        final originalParams = {
          'iterations': 350,
          'colorScheme': 1,
          'bailout': 4.0,
        };

        // Build URL
        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: originalParams,
          view: originalView,
        );

        // Parse it back
        final parsed = DeepLinkService.parseUri(uri);

        expect(parsed, isNotNull);
        expect(parsed!.type, 'mandelbrot');
        expect(parsed.zoom, 25.0);
        expect(parsed.x, closeTo(-0.747, 0.001));
        expect(parsed.y, closeTo(0.1, 0.001));
        expect(parsed.iterations, 350);
        expect(parsed.colorScheme, 1);
      });

      test('deep zoom round-trip preserves significant pan digits', () {
        final originalView = FractalViewState(
          pan: Vector2(-0.743643887037151, 0.13182590420533),
          zoom: 1250000000000.0,
          rotation: Vector3.zero(),
        );

        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: const {},
          view: originalView,
        );

        final parsed = DeepLinkService.parseUri(uri);

        expect(parsed, isNotNull);
        expect(parsed!.x, closeTo(originalView.pan.x, 1e-15));
        expect(parsed.y, closeTo(originalView.pan.y, 1e-15));
        expect(parsed.zoom, originalView.zoom);
      });

      test('minimum controller zoom round-trip preserves zoomed-out view', () {
        final originalView = FractalViewState(
          pan: Vector2.zero(),
          zoom: 1e-9,
          rotation: Vector3.zero(),
        );

        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbrot',
          params: const {},
          view: originalView,
        );

        final parsed = DeepLinkService.parseUri(uri);

        expect(uri.queryParameters['zoom'], '1e-9');
        expect(parsed, isNotNull);
        expect(parsed!.zoom, closeTo(originalView.zoom, 1e-15));
      });

      test('3D rotation round-trip preserves significant digits', () {
        final originalView = FractalViewState(
          pan: Vector2.zero(),
          zoom: 1.0,
          rotation: Vector3(
            0.123456789012345,
            -0.987654321098765,
            0.333333333333333,
          ),
        );

        final uri = DeepLinkService.buildUri(
          moduleId: 'mandelbulb',
          params: const {},
          view: originalView,
        );

        final parsed = DeepLinkService.parseUri(uri);

        expect(parsed, isNotNull);
        expect(parsed!.rotX, closeTo(originalView.rotation.x, 1e-15));
        expect(parsed.rotY, closeTo(originalView.rotation.y, 1e-15));
        expect(parsed.rotZ, closeTo(originalView.rotation.z, 1e-15));
      });

      test('complete round-trip with all parameters preserves values', () {
        final originalView = FractalViewState(
          pan: Vector2(0.3, -0.15),
          zoom: 42.0,
          rotation: Vector3(0.5, 0.3, 0.1),
        );
        final originalParams = {
          'iterations': 500,
          'colorScheme': 3,
          'bailout': 8.0,
          'power': 8.0,
          'juliaX': -0.7,
          'juliaY': 0.27,
        };

        final uri = DeepLinkService.buildUri(
          moduleId: 'julia',
          params: originalParams,
          view: originalView,
        );

        final parsed = DeepLinkService.parseUri(uri);

        expect(parsed, isNotNull);
        expect(parsed!.type, 'julia');
        expect(parsed.zoom, closeTo(42.0, 0.001));
        expect(parsed.x, closeTo(0.3, 0.001));
        expect(parsed.y, closeTo(-0.15, 0.001));
        expect(parsed.rotX, closeTo(0.5, 0.001));
        expect(parsed.rotY, closeTo(0.3, 0.001));
        expect(parsed.rotZ, closeTo(0.1, 0.001));
        expect(parsed.iterations, 500);
        expect(parsed.colorScheme, 3);
        expect(parsed.bailout, closeTo(8.0, 0.001));
        expect(parsed.power, closeTo(8.0, 0.001));
        expect(parsed.juliaX, closeTo(-0.7, 0.001));
        expect(parsed.juliaY, closeTo(0.27, 0.001));
      });

      test('Julia constant round-trip preserves significant digits', () {
        final originalParams = {
          'juliaX': -0.743643887037151,
          'juliaY': 0.13182590420533,
        };

        final uri = DeepLinkService.buildUri(
          moduleId: 'julia',
          params: originalParams,
          view: FractalViewState.initial(),
        );

        final parsed = DeepLinkService.parseUri(uri);

        expect(parsed, isNotNull);
        expect(parsed!.juliaX, closeTo(originalParams['juliaX']!, 1e-15));
        expect(parsed.juliaY, closeTo(originalParams['juliaY']!, 1e-15));
      });
    });

    group('parameter validation — bounds clamping', () {
      test('valid deep link with all parameters is parsed correctly', () {
        final uri = Uri.parse(
          'fractalforge://view?type=mandelbulb'
          '&zoom=50&x=-1.5&y=2.3'
          '&rotX=0.5&rotY=0.3&rotZ=0.1'
          '&iterations=500&bailout=6.0&colorScheme=3'
          '&power=8&juliaX=-0.7&juliaY=0.27',
        );
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.type, 'mandelbulb');
        expect(data.zoom, closeTo(50.0, 0.001));
        expect(data.x, closeTo(-1.5, 0.001));
        expect(data.y, closeTo(2.3, 0.001));
        expect(data.rotX, closeTo(0.5, 0.001));
        expect(data.rotY, closeTo(0.3, 0.001));
        expect(data.rotZ, closeTo(0.1, 0.001));
        expect(data.iterations, 500);
        expect(data.bailout, closeTo(6.0, 0.001));
        expect(data.colorScheme, 3);
        expect(data.power, closeTo(8.0, 0.001));
        expect(data.juliaX, closeTo(-0.7, 0.001));
        expect(data.juliaY, closeTo(0.27, 0.001));
      });

      test('missing optional parameters return null (not crash)', () {
        final uri = Uri.parse('fractalforge://view?type=mandelbrot');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.type, 'mandelbrot');
        expect(data.zoom, isNull);
        expect(data.x, isNull);
        expect(data.y, isNull);
        expect(data.rotX, isNull);
        expect(data.rotY, isNull);
        expect(data.rotZ, isNull);
        expect(data.iterations, isNull);
        expect(data.bailout, isNull);
        expect(data.colorScheme, isNull);
        expect(data.power, isNull);
        expect(data.juliaX, isNull);
        expect(data.juliaY, isNull);
      });

      test('malformed zoom value "abc" returns null for zoom', () {
        final uri = Uri.parse('fractalforge://view?type=mandelbrot&zoom=abc');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.zoom, isNull);
      });

      test('malformed iterations value "xyz" returns null for iterations', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&iterations=xyz');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.iterations, isNull);
      });

      test('malformed bailout value "notanumber" returns null for bailout', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&bailout=notanumber');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.bailout, isNull);
      });

      test('zoom above 1e15 is clamped to 1e15', () {
        final uri = Uri.parse(
            'fractalforge://view?type=mandelbrot&zoom=9999999999999999');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.zoom, closeTo(1e15, 1e10));
      });

      test('zoom below replay minimum is clamped to 1e-9', () {
        final uri = Uri.parse(
            'fractalforge://view?type=mandelbrot&zoom=0.000000000001');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.zoom, closeTo(1e-9, 1e-15));
      });

      test('iterations above 10000 is clamped to 10000', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&iterations=99999');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.iterations, 10000);
      });

      test('negative iterations is clamped to 1', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&iterations=-50');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.iterations, 1);
      });

      test('bailout below minimum (1.0) is clamped to 1.0', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&bailout=0.001');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.bailout, closeTo(1.0, 1e-6));
      });

      test('bailout above 1e10 is clamped to 1e10', () {
        final uri = Uri.parse(
            'fractalforge://view?type=mandelbrot&bailout=99999999999');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.bailout, closeTo(1e10, 1e6));
      });

      test('pan x beyond 1e10 is clamped to 1e10', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&x=99999999999');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.x, closeTo(1e10, 1e6));
      });

      test('pan x below -1e10 is clamped to -1e10', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&x=-99999999999');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.x, closeTo(-1e10, 1e6));
      });

      test('pan y beyond 1e10 is clamped to 1e10', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&y=50000000000');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.y, closeTo(1e10, 1e6));
      });

      test('pan y below -1e10 is clamped to -1e10', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&y=-50000000000');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.y, closeTo(-1e10, 1e6));
      });

      test('module ID with uppercase letters is rejected', () {
        final uri = Uri.parse('fractalforge://view?type=Mandelbrot');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('module ID with special characters is rejected', () {
        final uri = Uri.parse('fractalforge://view?type=../etc/passwd');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('module ID with spaces is rejected', () {
        final uri = Uri.parse('fractalforge://view?type=mandel+brot');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('empty type parameter is rejected', () {
        final uri = Uri.parse('fractalforge://view?type=');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('fractalforge:// URL with empty path returns null', () {
        final uri = Uri.parse('fractalforge://other?type=mandelbrot');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNull);
      });

      test('zoom of exactly 1e-9 is accepted (at min boundary)', () {
        final uri = Uri.parse('fractalforge://view?type=mandelbrot&zoom=1e-9');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.zoom, closeTo(1e-9, 1e-15));
      });

      test('zoom of exactly 1e15 is accepted (at max boundary)', () {
        final uri = Uri.parse(
            'fractalforge://view?type=mandelbrot&zoom=1000000000000000');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.zoom, closeTo(1e15, 1e10));
      });

      test('iterations of exactly 1 is accepted (at min boundary)', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&iterations=1');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.iterations, 1);
      });

      test('iterations of exactly 10000 is accepted (at max boundary)', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&iterations=10000');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.iterations, 10000);
      });

      test('NaN string for zoom returns null', () {
        final uri = Uri.parse('fractalforge://view?type=mandelbrot&zoom=NaN');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.zoom, isNull);
      });

      test('Infinity string for zoom returns null', () {
        final uri =
            Uri.parse('fractalforge://view?type=mandelbrot&zoom=Infinity');
        final data = DeepLinkService.parseUri(uri);

        expect(data, isNotNull);
        expect(data!.zoom, isNull);
      });
    });
  });
}

void expectNoQueryParameters(Uri uri, Iterable<String> names) {
  expectNoKeys(uri.queryParameters, names);
}

void expectNoKeys(Map<String, Object?> values, Iterable<String> names) {
  for (final name in names) {
    expect(values.containsKey(name), isFalse, reason: name);
  }
}

void _expectParameterReplay(
  Map<String, Object> actual,
  Map<String, Object> expected, {
  String? reason,
}) {
  expect(actual.keys, unorderedEquals(expected.keys), reason: reason);
  for (final entry in expected.entries) {
    final value = entry.value;
    expect(actual[entry.key],
        value is num ? closeTo(value, value.abs() * 1e-11) : value,
        reason: '${reason ?? 'compact replay'}: ${entry.key}');
  }
}

void _expectCompactViewReplay(
    FractalViewState actual, FractalViewState expected) {
  expect(actual.zoom, closeTo(expected.zoom, expected.zoom * 1e-6));
  final tolerance = 0.01 / (expected.zoom * 4096);
  expect(actual.pan.x, closeTo(expected.pan.x, tolerance));
  expect(actual.pan.y, closeTo(expected.pan.y, tolerance));
  expect(actual.rotation.x, closeTo(expected.rotation.x, 1e-6));
  expect(actual.rotation.y, closeTo(expected.rotation.y, 1e-6));
  expect(actual.rotation.z, closeTo(expected.rotation.z, 1e-6));
}
