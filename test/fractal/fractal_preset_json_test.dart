import 'dart:convert';

import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  test('legacy preset loads and writes byte-for-byte', () {
    const legacy =
        '[{"id":"p1","moduleId":"mandelbrot","name":"Saved",'
        '"params":{},"view":{"panX":-0.75,"panY":0.25,"zoom":2.0,'
        '"rotX":0.1,"rotY":0.2,"rotZ":0.3},'
        '"createdAt":"2026-01-01T00:00:00.000Z","isBuiltIn":false,'
        '"thumbnailPath":null}]';
    final presets = FractalPreset.listFromPrefs(legacy);
    expect(presets.single.view.pan, Vector2(-0.75, 0.25));
    expect(presets.single.view.zoom, 2);
    expect(presets.single.view.rotation, Vector3(0.1, 0.2, 0.3));
    expect(presets.single.view.deepAnchor, isNull);
    expect(FractalPreset.listToPrefs(presets), legacy);
  });

  test('preset payload saves the exact effective deep centre', () {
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
    final preset = FractalPreset(
      id: 'p1',
      moduleId: 'mandelbrot',
      name: 'Saved',
      params: const {},
      view: view,
      createdAt: DateTime.utc(2026),
    );
    final payload = FractalPreset.listToPrefs([preset]);
    final saved = (jsonDecode(payload) as List).single as Map<String, Object?>;
    final savedView = saved['view'] as Map<String, Object?>;
    expect(savedView['panX'], x);
    expect(savedView['panY'], y);
    final restored = FractalPreset.listFromPrefs(payload).single.view;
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

    final before = AppLogger.instance.length;
    savedView['deepX'] = false;
    savedView['panX'] = -0.75;
    final fallback = FractalPreset.fromJson(saved).view;
    expect(fallback.pan, Vector2(-0.75, y));
    expect(fallback.zoom, view.zoom);
    expect(fallback.deepAnchor, isNull);
    expect(AppLogger.instance.entries.skip(before).map((e) => e.message), [
      'Ignored invalid saved deep centre; using legacy view',
    ]);
  });

  group('FractalPreset JSON', () {
    test('toJson/fromJson round-trips core fields', () {
      final preset = FractalPreset(
        id: 'p1',
        moduleId: 'mandelbrot',
        name: 'Test',
        params: const {
          'iterations': 123,
          'bailout': 4.5,
          'colorScheme': 2,
        },
        view: FractalViewState(
          pan: Vector2(1.25, -3.5),
          zoom: 2.0,
          rotation: Vector3(0.1, 0.2, 0.3),
        ),
        createdAt: DateTime(2026, 1, 2, 3, 4, 5),
        isBuiltIn: true,
        thumbnailPath: 'thumb.png',
      );

      final decoded = FractalPreset.fromJson(preset.toJson());

      expect(decoded.id, preset.id);
      expect(decoded.moduleId, preset.moduleId);
      expect(decoded.name, preset.name);
      expect(decoded.params, preset.params);
      expect(decoded.isBuiltIn, isTrue);
      expect(decoded.thumbnailPath, 'thumb.png');
      // JSON decoding can round-trip through 32-bit floats on some platforms/engines.
      // Keep tolerance slightly loose to avoid flaky CI failures.
      const eps = 1e-6;
      expect(decoded.view.pan.x, closeTo(1.25, eps));
      expect(decoded.view.pan.y, closeTo(-3.5, eps));
      expect(decoded.view.zoom, closeTo(2.0, eps));
      expect(decoded.view.rotation.x, closeTo(0.1, eps));
      expect(decoded.view.rotation.y, closeTo(0.2, eps));
      expect(decoded.view.rotation.z, closeTo(0.3, eps));
      expect(decoded.createdAt.toIso8601String(),
          preset.createdAt.toIso8601String());
    });

    test('fromJson tolerates missing view fields and invalid createdAt', () {
      final decoded = FractalPreset.fromJson({
        'id': 'p2',
        'moduleId': 'mandelbrot',
        'name': 'Broken',
        'params': <String, Object>{'iterations': 1},
        // view intentionally omitted
        'createdAt': 'not-a-date',
      });

      expect(decoded.view.zoom, 1.0);
      expect(decoded.view.pan, equals(Vector2.zero()));
      expect(decoded.view.rotation, equals(Vector3.zero()));
      // Should fall back to "now" and not throw.
      expect(decoded.createdAt, isA<DateTime>());
    });

    test('keeps preset when persisted params contain stale nulls', () {
      final decoded = FractalPreset.fromJson({
        'id': 'stale-null-param',
        'moduleId': 'mandelbrot',
        'name': 'Stale Null Param',
        'params': <String, Object?>{
          'iterations': 120,
          'staleNull': null,
          'colorStops': <Object?>[
            0.0,
            null,
            <String, Object?>{'position': null},
          ],
        },
        'view': <String, Object?>{
          'panX': 0,
          'panY': 0,
          'zoom': 1,
          'rotX': 0,
          'rotY': 0,
          'rotZ': 0,
        },
        'createdAt': '2026-01-01T00:00:00.000Z',
      });

      expect(decoded.id, 'stale-null-param');
      expect(decoded.params, {
        'iterations': 120,
        'colorStops': [
          0.0,
          null,
          {'position': null},
        ],
      });
    });

    test('copyWith can explicitly clear an optional thumbnail path', () {
      final preset = FractalPreset(
        id: 'p1',
        moduleId: 'mandelbrot',
        name: 'With thumbnail',
        params: const {},
        view: FractalViewState.initial(),
        createdAt: DateTime(2026, 1, 1),
        thumbnailPath: 'thumb.png',
      );

      final copied = preset.copyWith(clearThumbnailPath: true);

      expect(copied.thumbnailPath, isNull);
      expect(copied.id, preset.id);
      expect(copied.moduleId, preset.moduleId);
    });

    test('snapshots mutable view vectors and nested params', () {
      final pan = Vector2(1, 2);
      final rotation = Vector3(3, 4, 5);
      final colorStops = <Object?>[
        0.0,
        <Object, Object?>{
          1: 'one',
          'rgb': <Object?>[32, 64, 128],
        },
      ];
      final params = <String, Object>{'colorStops': colorStops};

      final preset = FractalPreset(
        id: 'p1',
        moduleId: 'mandelbrot',
        name: 'Snapshot',
        params: params,
        view: FractalViewState(pan: pan, zoom: 6, rotation: rotation),
        createdAt: DateTime(2026, 1, 1),
      );

      pan.setValues(7, 8);
      rotation.setValues(9, 10, 11);
      ((colorStops[1] as Map<Object, Object?>)['rgb'] as List<Object?>)[0] =
          255;
      (colorStops[1] as Map<Object, Object?>)[2] = 'two';
      colorStops.add(1.0);

      expect(preset.view.pan.x, 1);
      expect(preset.view.pan.y, 2);
      expect(preset.view.rotation.x, 3);
      expect(preset.view.rotation.y, 4);
      expect(preset.view.rotation.z, 5);
      expect(preset.params, {
        'colorStops': [
          0.0,
          {
            '1': 'one',
            'rgb': [32, 64, 128],
          },
        ],
      });
      expect(
        () => (preset.params['colorStops'] as List<Object?>).add(1.0),
        throwsUnsupportedError,
      );
      expect(
        () => ((preset.params['colorStops'] as List<Object?>)[1]
            as Map<String, Object?>)['rgb'] = <Object?>[],
        throwsUnsupportedError,
      );
    });

    test('listToPrefs/listFromPrefs round-trip and handle empty payload', () {
      expect(FractalPreset.listFromPrefs(null), isEmpty);
      expect(FractalPreset.listFromPrefs(''), isEmpty);

      final presets = [
        FractalPreset(
          id: 'a',
          moduleId: 'mandelbrot',
          name: 'A',
          params: const {'iterations': 120},
          view: FractalViewState.initial(),
          createdAt: DateTime(2026, 1, 1),
        ),
        FractalPreset(
          id: 'b',
          moduleId: 'mandelbrot',
          name: 'B',
          params: const {'iterations': 200},
          view: FractalViewState.initial(),
          createdAt: DateTime(2026, 1, 2),
        ),
      ];

      final payload = FractalPreset.listToPrefs(presets);
      final decoded = FractalPreset.listFromPrefs(payload);

      expect(decoded.map((p) => p.id).toList(), ['a', 'b']);
      expect(decoded[1].params['iterations'], 200);
    });
  });
}
