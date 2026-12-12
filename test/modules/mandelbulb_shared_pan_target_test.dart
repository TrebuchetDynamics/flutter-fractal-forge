import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';

void main() {
  const shaderAsset =
      'shaders/3d_and_hypercomplex/raymarched_volumes/mandelbulb_time_modulated_gpu.frag';
  const activeMandelbulbShader = 'shaders/legacy/raymarched_3d/mandelbulb.frag';

  test('time-modulated Mandelbulb passes pan into the shader target', () {
    final builder = File(
      'lib/core/modules/builders/raymarched_3d/builder.dart',
    ).readAsStringSync();
    final uniformLayout = File(
      'lib/core/modules/builders/uniform_layout.dart',
    ).readAsStringSync();
    final shader = File(shaderAsset).readAsStringSync();

    expect(builder, contains('setRaymarched3DFrameUniforms('));
    expect(builder, contains('view: state.view,'));
    expect(uniformLayout,
        contains('setFloat(Raymarched3DUniformSlots.panX, pan.x)'));
    expect(uniformLayout,
        contains('setFloat(Raymarched3DUniformSlots.panY, pan.y)'));
    expect(shader, contains('vec3 target = vec3(uMousePos, 0.0);'));
    expect(shader, contains('vec3 camPos = target + rot * vec3'));
  });

  test('time-modulated Mandelbulb shader compiles', () async {
    expect(await ui.FragmentProgram.fromAsset(shaderAsset), isNotNull);
  });

  test(
      'registered Mandelbulb shader uses its pan target and full camera rotation',
      () {
    final module = ModuleRegistry().byId('mandelbulb');
    expect(module.shaderAsset, activeMandelbulbShader);

    final shader = File(activeMandelbulbShader).readAsStringSync();
    expect(shader, contains('vec3 target = vec3(uMousePos, 0.0);'));
    expect(shader, contains('vec3 cameraPos = target + gRotation * vec3'));
    expect(
      shader,
      contains(
        'vec3 direction = normalize(gRotation * vec3(uv.x, uv.y, -1.0));',
      ),
    );
    expect(shader, contains('vec3 calculateLighting('));
    expect(
      shader,
      contains('vec3 position, vec3 normal, vec3 color, vec3 cameraPosition)'),
    );
    expect(shader, contains('normalize(cameraPosition - position)'));
    expect(
      shader,
      contains('calculateLighting(hit.xyz, normal, color, cameraPos);'),
    );
  });

  group('registered Mandelbulb default framing', () {
    final view = ModuleRegistry().byId('mandelbulb').defaultPreset.view;

    // Approximate the playtest silhouette as a sphere; this is not a pixel
    // measurement. The shader uses a height-scaled projection and a camera at
    // distance 3.0 / zoom.
    double projectedHeightFraction(double zoom) {
      const radius = 1.08;
      final distance = 3.0 / zoom;
      return radius / math.sqrt(distance * distance - radius * radius);
    }

    test('fills 70–80% of a square frame', () {
      expect(projectedHeightFraction(view.zoom), inInclusiveRange(0.70, 0.80));
    });

    test('fills 60–80% of the width after portrait fitting', () {
      const viewport = ui.Size(1080, 2400);
      final fitted = view.fitRayMarchedPortrait(viewport);
      final widthFraction = projectedHeightFraction(fitted.zoom) *
          viewport.height /
          viewport.width;
      expect(widthFraction, inInclusiveRange(0.60, 0.80));
    });

    test('keeps the sculptural rotation and centered pan', () {
      final rotation = view.rotation;
      final pan = view.pan;
      expect((rotation.x, rotation.y, rotation.z), (0.3, -0.4, 0.0));
      expect((pan.x, pan.y), (0.0, 0.0));
    });
  });

  test('custom 3D modules use the shared camera uniform layout', () {
    const moduleSources = {
      // The shipped Mandelbulb comes from the raymarched 3D catalog builder.
      'mandelbulb': 'lib/core/modules/builders/raymarched_3d/builder.dart',
      'mandelbox': 'lib/core/modules/fractals/mandelbox_module.dart',
      'hydrogen_orbital':
          'lib/core/modules/fractals/hydrogen_orbital_module.dart',
      'quaternion_julia_3d':
          'lib/core/modules/fractals/quaternion_julia_3d_module.dart',
      'juliabulb_3d': 'lib/core/modules/fractals/juliabulb_3d_module.dart',
    };
    final registry = ModuleRegistry();
    final uniformPatterns = [
      RegExp(r'uniform\s+float\s+uTime\s*;'),
      RegExp(r'uniform\s+vec2\s+uResolution\s*;'),
      RegExp(r'uniform\s+vec2\s+uMousePos\s*;'),
      RegExp(r'uniform\s+float\s+uZoom\s*;'),
      RegExp(r'uniform\s+vec3\s+uRotation\s*;'),
    ];

    for (final entry in moduleSources.entries) {
      final module = registry.byId(entry.key);
      final shader = File(module.shaderAsset).readAsStringSync();
      final source = File(entry.value).readAsStringSync();
      final positions = uniformPatterns
          .map((pattern) => pattern.firstMatch(shader)?.start ?? -1)
          .toList();

      expect(source, contains('setRaymarched3DFrameUniforms('),
          reason: entry.key);
      expect(source, contains('view: state.view,'), reason: entry.key);
      expect(positions.every((position) => position >= 0), isTrue,
          reason: '${entry.key} must declare every shared camera uniform');
      expect(positions, orderedEquals([...positions]..sort()),
          reason: '${entry.key} shader uniform order must match shared slots');
    }
  });

  test('custom 3D shader assets compile with the shared layout', () async {
    const moduleIds = {
      'mandelbulb',
      'mandelbox',
      'hydrogen_orbital',
      'quaternion_julia_3d',
      'juliabulb_3d',
    };
    final modules = ModuleRegistry()
        .modules
        .where((module) => moduleIds.contains(module.id));

    expect(modules, hasLength(moduleIds.length));
    for (final module in modules) {
      expect(
        await ui.FragmentProgram.fromAsset(module.shaderAsset),
        isNotNull,
        reason: module.id,
      );
    }
  });

  test('all registered 3D shaders apply the shared pan target', () {
    final modules = ModuleRegistry().modules.where((module) =>
        module.dimension == FractalDimension.threeD &&
        module.shaderAsset.isNotEmpty);

    expect(modules, isNotEmpty);
    final ignoredModules = <String>[];
    for (final module in modules) {
      final shader = File(module.shaderAsset).readAsStringSync();
      final hasPanUsage = shader.split('\n').any((line) {
        final code = line.trimLeft();
        return !code.startsWith('//') &&
            !code.startsWith('uniform ') &&
            code.contains('uMousePos');
      });
      if (!hasPanUsage) {
        ignoredModules.add('${module.id} (${module.shaderAsset})');
      }
    }
    expect(
      ignoredModules,
      isEmpty,
      reason:
          '3D shaders ignoring the shared pan target: ${ignoredModules.join(', ')}',
    );
  });
}
