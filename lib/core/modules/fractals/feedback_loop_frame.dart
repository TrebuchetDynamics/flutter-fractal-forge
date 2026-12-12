// Third-party inspiration: feedback-strange-loop, feedback-narrated-script;
// flash threshold reference: feedback-wcag-flashes. See THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;
import 'dart:typed_data';

import 'feedback_loop_module.dart';

/// Two square rasters for one Feedback Loop surface. The retained intensity
/// stays in linear light so decay is not rounded at every iteration.
class FeedbackLoopFrame {
  /// Fixed raster side; the viewport only determines display magnification.
  static const rasterSide = 224;

  /// Number of iterations in the opening still.
  static const initialSteps = 48;

  /// Raster side in pixels.
  final int side;
  late var _current = _buffer(side);
  late var _next = _buffer(side);

  /// Starts with a cleared, opaque black frame.
  FeedbackLoopFrame({this.side = rasterSide})
    : assert(side > 0 && side <= rasterSide);

  static (Float32List, Uint16List) _buffer(int side) =>
      (Float32List(side * side), Uint16List(side * side));

  /// Clears the previous and scratch frames, without injecting a seed.
  void reset() {
    for (final (light, hue) in [_current, _next]) {
      light.fillRange(0, light.length, 0);
      hue.fillRange(0, hue.length, 0);
    }
  }

  /// Reads an unquantized intensity sample from the committed frame.
  double intensityAt(int x, int y) => _current.$1[y * side + x];

  /// Writes a complete candidate frame without advancing the displayed history.
  void prepareNext(FeedbackLoopSettings settings, {bool injectSeed = true}) {
    final (oldLight, oldHue) = _current;
    final (light, hue) = _next;
    final radians = settings.rotation * math.pi / 180;
    final c = math.cos(radians) / settings.scale;
    final s = math.sin(radians) / settings.scale;
    final center = (side - 1) / 2;
    final tx = center + settings.offsetX * side;
    final ty = center + settings.offsetY * side;
    final retain = 1 - settings.decay;
    for (var y = 0, i = 0; y < side; y++) {
      final sx = center + s * (y - ty) - c * tx;
      final sy = center + c * (y - ty) + s * tx;
      for (var x = 0; x < side; x++, i++) {
        final u = (sx + c * x).round();
        final v = (sy - s * x).round();
        if (u < 0 || v < 0 || u >= side || v >= side) {
          light[i] = 0;
          hue[i] = 0;
        } else {
          final source = v * side + u;
          light[i] = oldLight[source] * retain;
          hue[i] = (oldHue[source] + settings.hueShift) % 360;
        }
      }
    }
    if (!injectSeed) return;
    // A centred ring makes a tunnel. An off-centre dot/line leaves a trail.
    final seedX = (side * (settings.seedShape == 1 ? .5 : .74)).floor();
    final seedY = (side * .5).floor();
    final radius = (side * (settings.seedShape == 0 ? .025 : .23)).ceil();
    final thickness = math.max(1.0, side * .006);
    for (
      var y = math.max(0, seedY - radius);
      y <= math.min(side - 1, seedY + radius);
      y++
    ) {
      final dy = y - seedY;
      for (
        var x = math.max(0, seedX - radius);
        x <= math.min(side - 1, seedX + radius);
        x++
      ) {
        final dx = x - seedX;
        final covered = switch (settings.seedShape) {
          1 =>
            (math.sqrt(dx * dx + dy * dy) - (radius - thickness)).abs() <=
                thickness,
          2 => dy.abs() <= thickness && dx.abs() <= radius ~/ 2,
          _ => dx * dx + dy * dy <= radius * radius,
        };
        if (!covered) continue;
        final i = y * side + x;
        light[i] = 1;
        hue[i] = 195;
      }
    }
  }

  /// Swaps the prepared and retained buffers once the new frame is ready.
  void commitNext() {
    final old = _current;
    _current = _next;
    _next = old;
  }

  // Smooth, original colour wheel. Hue changes the relative linear channels,
  // not the maximum possible brightness; no colour can leave this envelope.
  static final _wheel = List.generate(360, (hue) {
    double channel(int phase) =>
        .64 + .36 * math.cos((hue - phase) * math.pi / 180);
    return (channel(0), channel(120), channel(240));
  });
  static final _srgb = Uint8List.fromList(
    List.generate(4097, (i) {
      final linear = .09 * i / 4096;
      final encoded = linear <= .0031308
          ? 12.92 * linear
          : 1.055 * math.pow(linear, 1 / 2.4) - .055;
      return (255 * encoded).floor();
    }),
  );

  /// Encodes the displayed raster (or the pending candidate) as opaque sRGB.
  Uint8List rgba({bool pending = false}) {
    final (light, hue) = pending ? _next : _current;
    final pixels = Uint8List(light.length * 4);
    for (var i = 0, j = 0; i < light.length; i++, j += 4) {
      final energy = light[i] * 4096;
      if (energy > 0) {
        final (r, g, b) = _wheel[hue[i]];
        final green = _srgb[(g * energy).floor()];
        final blue = _srgb[(b * energy).floor()];
        // Enforce the red bound after quantization, including near black.
        pixels[j] = math.min(
          _srgb[(r * energy).floor()],
          3 * math.max(green, blue) ~/ 2,
        );
        pixels[j + 1] = green;
        pixels[j + 2] = blue;
      }
      pixels[j + 3] = 255;
    }
    return pixels;
  }
}
