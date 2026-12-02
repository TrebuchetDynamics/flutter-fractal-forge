// ignore_for_file: avoid_print
library;

import 'dart:typed_data';

// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

import 'package:flutter_fractals/features/renderer/cpu/cpu_fractal_renderer.dart';

/// Golden test for palette-independent iteration buffers.
///
/// We assert on SHA256 of the raw Uint16 buffer bytes. This is stable across
/// platforms as long as the iteration logic is deterministic.
void main() {
  test('CPU iteration buffer goldens (sha256)', () async {
    const w = 128;
    const h = 128;
    const iterations = 200;
    const bailout = 4.0;

    final cases =
        <String, ({Vector2 pan, double zoom, Vector2 juliaC, String sha256})>{
      'mandelbrot': (
        pan: Vector2(-0.5, 0.0),
        zoom: 1.0,
        juliaC: Vector2(-0.8, 0.156),
        sha256:
            'fbecffbecfe66004c784ade58a3d1260c732f1487c69ba46abf1efcfb5296bf3',
      ),
      'burning_ship': (
        pan: Vector2(-1.75, -0.03),
        zoom: 1.4,
        juliaC: Vector2(-0.8, 0.156),
        sha256:
            '219784200d3918535477695bfdc42db184f0304b1bb4435c7a7ba1d57f67ee9b',
      ),
      'tricorn': (
        pan: Vector2(-0.5, 0.0),
        zoom: 1.0,
        juliaC: Vector2(-0.8, 0.156),
        sha256:
            '1cf786e8748ba0ff08bac62fd01536ac181e622496fd0e50c9d293b02293312b',
      ),
      'julia': (
        pan: Vector2(0.0, 0.0),
        zoom: 1.2,
        juliaC: Vector2(-0.8, 0.156),
        sha256:
            'c128e6df06b63679cf590cd174980c7b9b96ae8ffed05a9f575cad6082615919',
      ),
    };

    for (final e in cases.entries) {
      final buf = await renderCpuIterationBuffer(
        moduleId: e.key,
        viewPan: e.value.pan,
        viewZoom: e.value.zoom,
        iterations: iterations,
        bailout: bailout,
        juliaC: e.value.juliaC,
        width: w,
        height: h,
      );
      expect(buf, isNotNull,
          reason: 'Iteration buffer must be supported for ${e.key}');
      final bytes = Uint8List.view(buf!.buffer);
      final digest = sha256.convert(bytes).toString();
      print('${e.key} sha256=$digest');

      // First run will print digests; then replace TBD.
      expect(digest, e.value.sha256);
    }
  });
}
