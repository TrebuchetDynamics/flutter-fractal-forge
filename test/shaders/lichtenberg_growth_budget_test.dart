import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final module = ModuleRegistry().byId('lichtenberg_growth');
  final defaults = module.defaultPreset.params;
  final maxima = {for (final p in module.parameters) p.id: p.max};
  final cases = {
    'Default': defaults,
    for (final preset in module.builtInPresets)
      preset.name: {...defaults, ...preset.params},
    'Slider maxima': {...defaults, ...maxima},
    'Flat-color slider maxima': {...defaults, ...maxima, 'colorScheme': 0},
  };
  late _Walk walk;
  setUpAll(() => walk = _Walk(File(module.shaderAsset).readAsStringSync()));
  for (final entry in cases.entries) {
    test('${entry.key}: at most 300 noise samples per pixel', () {
      // Cost doesn't depend on pixel position: only distance selection uses p.
      // Check the first frame and a fully grown, animated frame.
      final first = walk.samples(entry.value, time: 0);
      final grown = walk.samples(entry.value, time: 300);
      final upperBound = walk.samples(entry.value, time: 300, worstCase: true);
      final report = '${entry.key} value-noise samples/px: '
          'first=$first, grown=$grown, upper bound=$upperBound';
      // ignore: avoid_print
      print(report);
      expect([first, grown, upperBound], everyElement(lessThanOrEqualTo(300)),
          reason: report);
    });
  }
}

// CPU replica of the branch decisions and noise call counts, not of the
// distances or colors. Read the static loop bounds from GLSL so the same
// counter can measure both the original and the optimized walk.
class _Walk {
  _Walk(this.shader) {
    final budget =
        RegExp(r'const int NOISE_BUDGET = (\d+);').firstMatch(shader);
    fragmentBudget = budget == null ? null : int.parse(budget[1]!);
    final field =
        shader.split('vec3 lichtenbergField(')[1].split('void main')[0];
    // One direct noise sample on each depth, plus one primary fBm. Each fBm
    // octave in turn makes one noise call. Fail if the cost model drifts.
    expect('vnoise('.allMatches(field), hasLength(3));
    expect('fbm('.allMatches(field), hasLength(1));
    expect(shader.split('float fbm(')[1].split('float warpedFbm(')[0],
        contains('val += amp * vnoise(p * freq);'));
    if (fragmentBudget != null) {
      expect(
          field,
          contains(
              'int branchBudget = NOISE_BUDGET / numArms - ${_loopLimit('seg')} * (complexity + 1);'));
      expect(field, contains('int remaining = branchBudget;'));
      for (final radial in ['subRadial', 'tRadial']) {
        expect(
            field,
            matches(RegExp(
                'if \\($radial > growthRadius \\|\\| remaining <= 0\\) break;\\s*remaining--;\\s*float \\w+ = \\(vnoise')));
      }
    }
  }

  final String shader;
  late final int? fragmentBudget;

  double _literal(String pattern) =>
      double.parse(RegExp(pattern).firstMatch(shader)![1]!);

  int _loopLimit(String index) => int.parse(RegExp(
        'for \\(int $index = 0; $index < (\\d+); $index\\+\\+\\)',
      ).firstMatch(shader)![1]!);

  int samples(Map<String, Object> params,
      {required double time, bool worstCase = false}) {
    final iters = (params['iterations']! as num).clamp(1, 50).toInt();
    final complexity = (params['complexity']! as num).clamp(3, 8).toInt();
    final speed = (params['growthSpeed']! as num).clamp(0.1, 1.0);
    final staticRadius = 0.22 + (1.05 - 0.22) * iters / 50;
    final radius = math.min(
        1.25, staticRadius * (0.65 + 0.35 * speed) + time * speed * 0.04);
    final arms = math.min(_loopLimit('arm'), 5 + complexity ~/ 2);
    final primaries = math.min(_loopLimit('seg'), iters);
    final secondaries = _loopLimit('ss');
    final tertiaries = _loopLimit('ts');
    final primaryNoise = 1 + math.min(complexity, _loopLimit('i')).toInt();
    final initialLength = fragmentBudget == null
        ? _literal(r'float segLen = ([\d.]+);')
        : radius * _literal(r'float segLen = growthRadius \* ([\d.]+);');
    final lengthFactor = _literal(r'segLen \*= ([\d.]+);');

    var noise = 0;
    for (var arm = 0; arm < arms; arm++) {
      var remaining = fragmentBudget == null
          ? null
          : fragmentBudget! ~/ arms - _loopLimit('seg') * primaryNoise;
      var length = initialLength;
      var radial = 0.0;
      for (var seg = 0; seg < primaries; seg++) {
        radial += length;
        if (!worstCase && radial > radius) break;
        noise += primaryNoise;
        final branchProbability = 0.4 * (1 - radial / radius);
        if (worstCase || _hash21(arm * 7.3, seg * 3.1) < branchProbability) {
          var subLength = length * 0.7;
          var subRadial = radial;
          for (var ss = 0; ss < secondaries; ss++) {
            subRadial += subLength;
            if ((!worstCase && subRadial > radius) ||
                (remaining != null && remaining <= 0)) break;
            if (remaining != null) remaining--;
            noise++;
            if (worstCase ||
                _hash21(arm * 13.0 + ss * 5.7, seg * 7.0) <
                    branchProbability * 0.3) {
              var tipLength = subLength * 0.55;
              var tipRadial = subRadial;
              for (var ts = 0; ts < tertiaries; ts++) {
                tipRadial += tipLength;
                if ((!worstCase && tipRadial > radius) ||
                    (remaining != null && remaining <= 0)) break;
                if (remaining != null) remaining--;
                noise++;
                tipLength *= 0.88;
              }
            }
            subLength *= 0.9;
          }
        }
        length *= lengthFactor;
      }
    }
    final fieldCalls = 'lichtenbergField('.allMatches(shader).length - 1;
    return noise * ((params['colorScheme']! as num) >= 50 ? fieldCalls : 1);
  }
}

double _fract(double x) => x - x.floorToDouble();

double _hash21(double x, double y) {
  final a = _fract(x * 0.1031);
  final b = _fract(y * 0.1031);
  final d = a * (b + 33.33) + b * (a + 33.33) + a * (a + 33.33);
  return _fract((a + b + 2 * d) * (a + d));
}
