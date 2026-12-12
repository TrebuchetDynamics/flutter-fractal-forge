import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_fractals/core/modules/escape_time_perturb_module.dart';
import 'package:flutter_fractals/core/services/rendering/perturb_orbit_texture.dart';
import 'package:flutter_test/flutter_test.dart';

/// The pre-existing per-pixel drawRect rasterization, kept here as the
/// behavioral reference the batched implementation must match byte-for-byte.
ui.Image legacyDrawRectRasterize(Uint8List bytes, int totalPx) {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(
    recorder,
    ui.Rect.fromLTWH(0, 0, totalPx.toDouble(), 1),
  );
  final paint = ui.Paint();
  for (int x = 0; x < totalPx; x++) {
    final i = x * 4;
    paint.color = ui.Color.fromARGB(
      bytes[i + 3],
      bytes[i + 0],
      bytes[i + 1],
      bytes[i + 2],
    );
    canvas.drawRect(ui.Rect.fromLTWH(x.toDouble(), 0, 1, 1), paint);
  }
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(totalPx, 1);
  } finally {
    picture.dispose();
  }
}

Future<Uint8List> readback(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return data!.buffer.asUint8List();
}

/// Adversarial pattern exercising every byte value in every channel
/// (alpha fixed at 255, matching the orbit encoding contract).
Uint8List adversarialBytes(int totalPx) {
  final bytes = Uint8List(totalPx * 4);
  for (int x = 0; x < totalPx; x++) {
    final i = x * 4;
    bytes[i] = x % 256;
    bytes[i + 1] = (x * 7 + 3) % 256;
    bytes[i + 2] = (x * 13 + 11) % 256;
    bytes[i + 3] = 255;
  }
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'float32 RGB payload uses arithmetic decode and survives readback',
    () async {
      const length = 343;
      // Vary the mantissa bytes and cross the 341st-value row boundary
      // with asymmetric real and imaginary values.
      final zs = Float32List(length * 2);
      final words = Uint32List.sublistView(zs);
      for (var i = 0; i < words.length; i++) {
        words[i] =
            (i.isOdd ? 0xbf000000 : 0x3f000000) |
            ((i * 23 & 0xff) << 16) |
            ((i * 11 & 0xff) << 8) |
            (i & 0xff);
      }
      zs.setRange(0, 6, [0, -1.23456e-32, 3.9999998, -3.9999998, -0.5, 1e-36]);
      final bytes = encodeOrbitFloat32(zs);
      expect(kDeepOrbitTextureWidth, 1023);
      expect(bytes.length, 1023 * 2 * 4);
      for (var i = 0; i < length; i++) {
        final pixel = (i ~/ 341) * 1023 + (i % 341) * 3;
        final rgb = [
          for (var p = pixel; p < pixel + 3; p++)
            for (var channel = 0; channel < 3; channel++)
              // Convert a normalized texture sample back to a byte.
              (Float32List.fromList([bytes[p * 4 + channel] / 255]).single *
                      255)
                  .round(),
        ];
        final decoded = Float32List.fromList([
          _decodeBinary32(rgb, 0),
          _decodeBinary32(rgb, 4),
        ]);
        expect(
          Uint32List.sublistView(decoded),
          words.sublist(i * 2, i * 2 + 2),
          reason: 'Complex value $i',
        );
        expect(rgb[8], 0);
      }
      for (var i = 0; i < bytes.length; i += 4) {
        expect(bytes[i + 3], 255);
        if (i >= length * 3 * 4) expect(bytes.sublist(i, i + 3), [0, 0, 0]);
      }

      final image = rasterizeDeepOrbitBytes(bytes, length);
      addTearDown(image.dispose);
      expect((image.width, image.height), (1023, 2));
      expect(await readback(image), bytes);
    },
  );

  test(
    'float32 encoder preserves raw exponent-zero and special bit patterns',
    () {
      final words = Uint32List.fromList([
        0x80000000,
        0x00000001,
        0x7fc12345,
        0xff800000,
      ]);
      final bytes = encodeOrbitFloat32(Float32List.sublistView(words));
      expect(bytes.sublist(0, 24), [
        0,
        0,
        0,
        255,
        128,
        1,
        0,
        255,
        0,
        0,
        0,
        255,
        0x45,
        0x23,
        0xc1,
        255,
        0x7f,
        0,
        0,
        255,
        0x80,
        0xff,
        0,
        255,
      ]);
    },
  );

  test('odd component counts report how to repair the input', () {
    expect(
      () => encodeOrbitFloat32(Float32List(1)),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          'Expected real/imaginary pairs',
        ),
      ),
    );
  });

  group('perturb orbit texture rasterization (data-exactness contract)', () {
    test(
      'batched output returns input bytes exactly (adversarial pattern)',
      () async {
        const totalPx = 4000; // 2000 iterations — the module clamp maximum.
        final bytes = adversarialBytes(totalPx);
        final image = rasterizePerturbOrbitBytes(bytes, totalPx);
        expect(image.width, totalPx);
        expect(image.height, 1);
        final out = await readback(image);
        expect(out, bytes, reason: 'rasterization must not alter orbit data');
        image.dispose();
      },
    );

    test('batched output matches legacy drawRect path exactly', () async {
      const totalPx = 1000;
      final bytes = adversarialBytes(totalPx);
      final batched = rasterizePerturbOrbitBytes(bytes, totalPx);
      final legacy = legacyDrawRectRasterize(bytes, totalPx);
      expect(await readback(batched), await readback(legacy));
      batched.dispose();
      legacy.dispose();
    });

    test('real orbit bytes survive rasterization exactly', () async {
      const iterations = 500;
      final orbit = computeEscapeTimePerturbOrbitBytes(
        moduleId: 'mandelbrot',
        centerX: -1.9,
        centerY: 0.0,
        iterations: iterations,
      );
      final image = rasterizePerturbOrbitBytes(orbit.bytes, iterations * 2);
      expect(await readback(image), orbit.bytes);
      image.dispose();
    });

    test('consecutive different sizes do not corrupt buffer reuse', () async {
      for (final totalPx in [320, 4000, 320]) {
        final bytes = adversarialBytes(totalPx);
        final image = rasterizePerturbOrbitBytes(bytes, totalPx);
        expect(await readback(image), bytes, reason: 'size $totalPx');
        image.dispose();
      }
    });
  });
}

// Arithmetic equivalent of the shader decode, on the finite normal range.
double _decodeBinary32(List<int> bytes, int start) {
  final b2 = bytes[start + 2], b3 = bytes[start + 3];
  final e = (b3 % 128) * 2 + b2 ~/ 128;
  if (e == 0) return 0;
  final m = (b2 % 128) * 65536 + bytes[start + 1] * 256 + bytes[start];
  return (b3 >= 128 ? -1 : 1) * (1 + m / 8388608) * math.pow(2, e - 127);
}
