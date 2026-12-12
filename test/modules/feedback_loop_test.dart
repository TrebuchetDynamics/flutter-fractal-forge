import 'dart:math' as math;

import 'package:flutter_fractals/core/modules/fractals/feedback_loop_frame.dart';
import 'package:flutter_fractals/core/modules/fractals/feedback_loop_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final module = ModuleRegistry().byId(feedbackLoopId);

  test('a lone seed pixel decays in linear light as (1 - d)^n', () {
    final frame = FeedbackLoopFrame(side: 1);
    final settings = feedbackLoopSettings({
      'rotation': 0,
      'scale': 1,
      'offsetX': 0,
      'offsetY': 0,
      'hueShift': 0,
      'decay': 0.04,
    });
    frame.prepareNext(settings);
    frame.commitNext();
    final initial = frame.intensityAt(0, 0);
    expect(initial, greaterThan(0));
    for (var n = 1; n <= 30; n++) {
      frame.prepareNext(settings, injectSeed: false);
      frame.commitNext();
      final target = initial * math.pow(0.96, n);
      expect(frame.intensityAt(0, 0), closeTo(target, target * 0.01));
    }
  });

  test('reset clears a populated raster to opaque black', () {
    final frame = FeedbackLoopFrame(side: 16);
    frame.prepareNext(feedbackLoopSettings(module.defaultPreset.params));
    frame.commitNext();
    expect(frame.rgba().where((byte) => byte != 0 && byte != 255), isNotEmpty);
    frame.prepareNext(feedbackLoopSettings(module.defaultPreset.params));
    frame.reset();
    for (final pending in [false, true]) {
      final cleared = frame.rgba(pending: pending);
      for (var i = 0; i < cleared.length; i += 4) {
        expect(cleared.sublist(i, i + 4), [0, 0, 0, 255]);
      }
    }
  });

  final linear = List.generate(256, (byte) {
    final channel = byte / 255;
    return channel <= 0.04045
        ? channel / 12.92
        : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  });
  for (final entry in {
    'defaults': module.defaultPreset.params,
    for (final preset in module.builtInPresets) preset.id: preset.params,
    'extreme edits': {
      'rotation': -200,
      'scale': 10,
      'offsetX': -1,
      'offsetY': 1,
      'hueShift': 400,
      'decay': -1,
      'seedShape': 2,
    },
  }.entries) {
    test(
      '${entry.key}: WCAG flash bounds over 120 rendered frames at 60 fps',
      () {
        final settings = feedbackLoopSettings(entry.value);
        final frame = FeedbackLoopFrame();
        var maxLuminance = 0.0;
        var maxRedFraction = 0.0;
        // Black is also present (reset), so max L is an upper bound on the
        // change at any pixel between ANY pair of frames in BOTH directions.
        // No >= .10 transition implies zero general flash pairs in every
        // 60-frame window, even counting tiny islands rather than using an area
        // exemption. Excluding every saturated-red state likewise proves zero
        // red flash pairs without needing chromaticity distances.
        for (var n = 0; n < 120; n++) {
          frame.prepareNext(settings);
          frame.commitNext();
          final pixels = frame.rgba();
          for (var i = 0; i < pixels.length; i += 4) {
            final r = linear[pixels[i]], g = linear[pixels[i + 1]];
            final b = linear[pixels[i + 2]];
            if (pixels[i + 3] != 255) fail('Non-opaque pixel at frame $n');
            maxLuminance = math.max(
              maxLuminance,
              .2126 * r + .7152 * g + .0722 * b,
            );
            if (r + g + b > 0) {
              maxRedFraction = math.max(maxRedFraction, r / (r + g + b));
            }
          }
        }
        expect(maxLuminance, greaterThan(0.03), reason: 'not a blank raster');
        expect(maxLuminance, lessThan(0.10));
        expect(maxRedFraction, lessThan(0.80));
        print(
          '${entry.key}: max ΔL ≤ ${maxLuminance.toStringAsFixed(5)}, '
          'max red fraction ${maxRedFraction.toStringAsFixed(5)}, '
          '0 general and 0 red flashes in every one-second window',
        );
      },
    );
  }
}
