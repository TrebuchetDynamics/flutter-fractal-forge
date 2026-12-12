import 'dart:convert';

import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_fractals/core/services/storage/history_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/models/history/history_entry.dart';
import 'package:vector_math/vector_math_64.dart';

HistoryEntry _entry({
  String moduleId = 'mandelbrot',
  double zoom = 1,
  Map<String, Object> params = const <String, Object>{},
}) {
  return HistoryEntry(
    id: 'entry-$moduleId-$zoom-${params.length}',
    moduleId: moduleId,
    view: FractalViewState(
      pan: Vector2.zero(),
      zoom: zoom,
      rotation: Vector3.zero(),
    ),
    params: params,
    visitedAt: DateTime.utc(2024),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('legacy history favorite loads and writes byte-for-byte', () {
    const legacy =
        '{"id":"h1","moduleId":"mandelbrot","view":'
        '{"panX":-0.75,"panY":0.25,"zoom":2.0,"rotX":0.1,"rotY":0.2,'
        '"rotZ":0.3},"params":{},"visitedAt":"2026-01-01T00:00:00.000Z",'
        '"name":"Favorite"}';
    final entry = HistoryEntry.fromJson(
      jsonDecode(legacy) as Map<String, Object?>,
    );
    expect(entry.view.pan, Vector2(-0.75, 0.25));
    expect(entry.view.zoom, 2);
    expect(entry.view.rotation, Vector3(0.1, 0.2, 0.3));
    expect(entry.view.deepAnchor, isNull);
    expect(jsonEncode(entry.toJson()), legacy);
  });

  test(
    'history and favorites persist the exact effective deep centre',
    () async {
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
      SharedPreferences.setMockInitialValues({});
      final store = await HistoryStore.create();
      final prefs = await SharedPreferences.getInstance();
      final entry = HistoryEntry.fromState(
        moduleId: 'mandelbrot',
        view: view,
        params: const {},
        name: 'Favorite',
      );
      final moved = entry.copyWith(
        view: view.copyWith(deepAnchor: anchor.translate(1e-31, 0)),
      );
      await store.saveHistory([entry]);
      await store.saveFavorites([entry]);
      for (final (key, load) in [
        (HistoryStore.historyKey, store.loadHistory),
        ('exploration_favorites', store.loadFavorites),
      ]) {
        final saved =
            (jsonDecode(prefs.getString(key)!) as List).single
                as Map<String, Object?>;
        final savedView = saved['view'] as Map<String, Object?>;
        expect(savedView['panX'], x);
        expect(savedView['panY'], y);
        final restored = load().single.view;
        final (dx, dy) = center.toDecimalStrings();
        expect(savedView['deepX'], dx);
        expect(savedView['deepY'], dy);
        expect(
          DeepPoint.parse(
            savedView['deepX'] as String,
            savedView['deepY'] as String,
            bits: center.bits,
          ),
          center,
        );
        expect(restored.pan, Vector2(x, y));
        expect(restored.zoom, 1e29);
        expect(restored.rotation, view.rotation);
        expect(restored.deepAnchor, isNull);

        savedView['deepX'] = 'broken';
        savedView['panX'] = -0.75;
        await prefs.setString(key, jsonEncode([saved]));
        final fallback = load().single.view;
        expect(fallback.pan, Vector2(-0.75, y));
        expect(fallback.zoom, view.zoom);
        expect(fallback.deepAnchor, isNull);
      }
      expect(entry.isSameLocation(moved), isFalse);
    },
  );

  group('HistoryEntry location identity', () {
    test('treats matching module, view, and params as the same location', () {
      final first = _entry(params: {'iterations': 100, 'bailout': 4.0});
      final second = _entry(params: {'bailout': 4.0, 'iterations': 100});

      expect(first.isSameLocation(second), isTrue);
    });

    test('treats parameter changes as a different location', () {
      final first = _entry(params: {'iterations': 100});
      final second = _entry(params: {'iterations': 250});

      expect(first.isSameLocation(second), isFalse);
    });

    test('treats JSON-like list parameter values as replayable values', () {
      final first = _entry(params: {
        'paletteStops': [0.0, 0.5, 1.0],
      });
      final second = _entry(params: {
        'paletteStops': [0.0, 0.5, 1.0],
      });

      expect(first.isSameLocation(second), isTrue);
    });

    test('treats view changes as a different location', () {
      final first = _entry(zoom: 1);
      final second = _entry(zoom: 2);

      expect(first.isSameLocation(second), isFalse);
    });

    test('snapshots mutable view vectors and params when created from state',
        () {
      final pan = Vector2(1, 2);
      final rotation = Vector3(3, 4, 5);
      final params = <String, Object>{'iterations': 100};
      final entry = HistoryEntry.fromState(
        moduleId: 'mandelbrot',
        view: FractalViewState(pan: pan, zoom: 6, rotation: rotation),
        params: params,
      );

      pan.setValues(7, 8);
      rotation.setValues(9, 10, 11);
      params['iterations'] = 250;

      expect(entry.view.pan.x, 1);
      expect(entry.view.pan.y, 2);
      expect(entry.view.rotation.x, 3);
      expect(entry.view.rotation.y, 4);
      expect(entry.view.rotation.z, 5);
      expect(entry.params, {'iterations': 100});
    });

    test('constructor snapshots mutable view and freezes nested params', () {
      final pan = Vector2(1, 2);
      final rotation = Vector3(3, 4, 5);
      final paletteStops = <Object?>[
        0.0,
        <String, Object?>{
          'position': 0.5,
          'rgb': <Object?>[32, 64, 128],
        },
      ];
      final params = <String, Object>{'paletteStops': paletteStops};

      final entry = HistoryEntry(
        id: 'entry',
        moduleId: 'mandelbrot',
        view: FractalViewState(pan: pan, zoom: 6, rotation: rotation),
        params: params,
        visitedAt: DateTime.utc(2024),
      );

      pan.setValues(7, 8);
      rotation.setValues(9, 10, 11);
      (paletteStops[1] as Map<String, Object?>)['position'] = 0.75;
      ((paletteStops[1] as Map<String, Object?>)['rgb'] as List<Object?>)[0] =
          255;
      paletteStops.add(1.0);

      expect(entry.view.pan.x, 1);
      expect(entry.view.pan.y, 2);
      expect(entry.view.rotation.x, 3);
      expect(entry.view.rotation.y, 4);
      expect(entry.view.rotation.z, 5);
      expect(entry.params, {
        'paletteStops': [
          0.0,
          {
            'position': 0.5,
            'rgb': [32, 64, 128],
          },
        ],
      });
      expect(
        () => entry.params['paletteStops'] = <Object?>[],
        throwsUnsupportedError,
      );
      expect(
        () => (entry.params['paletteStops'] as List<Object?>).add(1.0),
        throwsUnsupportedError,
      );
      expect(
        () => ((entry.params['paletteStops'] as List<Object?>)[1]
            as Map<String, Object?>)['position'] = 0.75,
        throwsUnsupportedError,
      );
    });

    test('serializes nested map parameter keys as JSON object keys', () {
      final entry = HistoryEntry.fromState(
        moduleId: 'mandelbrot',
        view: FractalViewState(
          pan: Vector2.zero(),
          zoom: 6,
          rotation: Vector3.zero(),
        ),
        params: <String, Object>{
          'metadata': <Object, Object>{1: 'one'},
        },
      );

      final encoded = jsonEncode(entry.toJson());
      final decoded = jsonDecode(encoded) as Map<String, Object?>;
      final restored = HistoryEntry.fromJson(decoded);

      expect(restored.params, {
        'metadata': {'1': 'one'},
      });
    });

    test('drops stale top-level null params while preserving replayable entry',
        () {
      final restored = HistoryEntry.fromJson({
        'id': 'entry-with-stale-param',
        'moduleId': 'mandelbrot',
        'view': <String, Object?>{
          'panX': 0,
          'panY': 0,
          'zoom': 1,
          'rotX': 0,
          'rotY': 0,
          'rotZ': 0,
        },
        'params': <String, Object?>{
          'iterations': 120,
          'staleNull': null,
          'paletteStops': <Object?>[
            0.0,
            null,
            <String, Object?>{'position': null},
          ],
        },
        'visitedAt': '2024-01-01T00:00:00.000Z',
        'name': null,
      });

      expect(restored.id, 'entry-with-stale-param');
      expect(restored.params, {
        'iterations': 120,
        'paletteStops': [
          0.0,
          null,
          {'position': null},
        ],
      });
    });

    test('deep-snapshots nested JSON-like params when created from state', () {
      final paletteStops = <Object?>[
        0.0,
        <String, Object?>{
          'position': 0.5,
          'rgb': <Object?>[32, 64, 128],
        },
        1.0,
      ];
      final params = <String, Object>{'paletteStops': paletteStops};

      final entry = HistoryEntry.fromState(
        moduleId: 'mandelbrot',
        view: FractalViewState(
          pan: Vector2.zero(),
          zoom: 6,
          rotation: Vector3.zero(),
        ),
        params: params,
      );

      (paletteStops[1] as Map<String, Object?>)['position'] = 0.75;
      ((paletteStops[1] as Map<String, Object?>)['rgb'] as List<Object?>)[0] =
          255;
      paletteStops.add(2.0);

      expect(entry.params, {
        'paletteStops': [
          0.0,
          {
            'position': 0.5,
            'rgb': [32, 64, 128],
          },
          1.0,
        ],
      });
    });

    test('snapshots replacement view and params when copied', () {
      final replacementPan = Vector2(1, 2);
      final replacementRotation = Vector3(3, 4, 5);
      final replacementStops = <Object?>[
        0.0,
        <String, Object?>{
          'position': 0.5,
          'rgb': <Object?>[32, 64, 128],
        },
      ];
      final replacementParams = <String, Object>{
        'paletteStops': replacementStops,
      };

      final copied = _entry().copyWith(
        view: FractalViewState(
          pan: replacementPan,
          zoom: 6,
          rotation: replacementRotation,
        ),
        params: replacementParams,
      );

      replacementPan.setValues(7, 8);
      replacementRotation.setValues(9, 10, 11);
      (replacementStops[1] as Map<String, Object?>)['position'] = 0.75;
      ((replacementStops[1] as Map<String, Object?>)['rgb']
          as List<Object?>)[0] = 255;
      replacementStops.add(1.0);

      expect(copied.view.pan.x, 1);
      expect(copied.view.pan.y, 2);
      expect(copied.view.rotation.x, 3);
      expect(copied.view.rotation.y, 4);
      expect(copied.view.rotation.z, 5);
      expect(copied.params, {
        'paletteStops': [
          0.0,
          {
            'position': 0.5,
            'rgb': [32, 64, 128],
          },
        ],
      });
    });
  });
}
