import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

enum _System {
  vicsek('vicsek_3d', 'vicsekDistance'),
  jerusalem('jerusalem_cube_3d', 'jerusalemDistance'),
  octahedron('sierpinski_octahedron_3d', 'octahedronFractalDistance'),
  cantor('cantor_dust_3d', 'cantorDustDistance');

  const _System(this.id, this.distanceFunction);

  final String id;
  final String distanceFunction;
}

void main() {
  final registry = ModuleRegistry();
  for (final system in _System.values) {
    final module = registry.byId(system.id);
    final preset = module.defaultPreset;
    final maxima = {
      for (final parameter in module.parameters) parameter.id: parameter.max,
    };
    for (final (name, params, isDefault) in [
      ('Default', preset.params, true),
      ('Slider maxima', maxima, false),
    ]) {
      test('${system.id} / $name candidate budget', () {
        final spec =
            _MarchSpec(File(module.shaderAsset).readAsStringSync(), system);
        final kernel = _Kernel(spec, params);
        final camera = _Camera(preset.view, spec);
        const size = 64;
        final costs = <int>[];
        var hits = 0;
        for (var y = 0; y < size; y++) {
          for (var x = 0; x < size; x++) {
            final ray = camera.ray(
              (x + 0.5) * 2 / size - 1,
              (y + 0.5) * 2 / size - 1,
            );
            final (cost, hitStep) = kernel.march(camera, ray);
            costs.add(cost);
            if (hitStep >= 0) hits++;
            if (isDefault) {
              final (_, originalHitStep) =
                  kernel.march(camera, ray, bounded: false);
              // -1 is a miss. Comparing steps also locks the hit flag.
              expect(hitStep, originalHitStep, reason: 'pixel ($x, $y)');
            }
          }
        }
        costs.sort();
        final mean = costs.reduce((a, b) => a + b) / costs.length;
        final p99 = costs[(0.99 * costs.length).ceil() - 1];
        final report = '${system.id} / $name candidates/px: '
            'mean=${mean.toStringAsFixed(1)}, p99=$p99, max=${costs.last}, '
            'hits=$hits';
        // ignore: avoid_print
        print(report);
        expect(costs.last, lessThanOrEqualTo(spec.budget + kernel.normalCost),
            reason: report);
        if (isDefault) {
          expect(kernel.steps * kernel.candidatesPerSample,
              lessThanOrEqualTo(spec.budget),
              reason: 'Do not cap default steps');
          expect(hits, greaterThan(size), reason: report);
        }
      });
    }
  }
}

// Source-driven limits for a CPU port, not a GLSL interpreter.
class _MarchSpec {
  _MarchSpec(String shader, this.system) {
    final source = _capture(
        shader,
        'float ${system.distanceFunction}'
        r'\(vec3 point, int depth\) \{([\s\S]*?)\n\}')[1]!;
    double number(String pattern) =>
        double.parse(_capture(shader, pattern)[1]!);
    double local(String name) =>
        double.parse(_capture(source, 'const float $name = ([0-9.]+);')[1]!);
    final childCounts = RegExp(r'child < (\d+)')
        .allMatches(source)
        .map((match) => int.parse(match[1]!))
        .toList();
    depthLimit = int.parse(_capture(source, r'iteration < (\d+)')[1]!);
    iterations = _limits(shader, 'uIterations');
    steps = _limits(shader, 'uSteps');
    stepLimit = int.parse(_capture(shader, r'stepIndex < (\d+)')[1]!);
    zoomFloor = number(r'hitThreshold = [0-9.]+ / max\(uZoom, ([0-9.]+)\)');
    cameraDistance = number(r'vec3\(0.0, 0.0, ([0-9.]+) / max\(uZoom');
    focalLength =
        number(r'direction = normalize\(rotation \* vec3\(uv, -([0-9.]+)\)');
    threshold = number(r'hitThreshold = ([0-9.]+) / max\(uZoom');
    stepScale = number(r'travelled \+= max\(distanceValue \* ([0-9.]+),');
    stepFloor = number(r'hitThreshold \* ([0-9.]+)\);');
    bailoutFloor = number(r'max\(uBailout, ([0-9.]+)\)');
    normalSamples =
        RegExp(r'sceneDistance\(point \+ e\.').allMatches(shader).length;
    expect(normalSamples, 4);
    octahedronSlope = number(r'point\.z\) - 1\.0\) \* ([0-9.]+);');
    budget = int.parse(_capture(shader, r'const int BUDGET = (\d+);')[1]!);
    expect(budget, lessThanOrEqualTo(13200));
    final padding =
        _capture(shader, r'extent = ([0-9.]+) \+ ([0-9.]+) \* hitThreshold;');
    baseExtent = double.parse(padding[1]!);
    marginScale = double.parse(padding[2]!);
    expect(baseExtent, greaterThanOrEqualTo(1.0));
    expect(marginScale, greaterThan(1 / octahedronSlope));

    // Guard the shader control flow that the port depends on, as in #124.
    final count = childCounts.join(' + ');
    expect(
        shader,
        contains(switch (system) {
          _System.vicsek => 'int children = $count;',
          _System.jerusalem ||
          _System.cantor =>
            'if (fractalType == ${system.index}) {\n'
                '        if (depth > $depthLimit) depth = $depthLimit;\n'
                '        children = $count;',
          _System.octahedron => 'if (fractalType == ${system.index}) {\n'
              '        children = $count;',
        }));
    for (final line in [
      'int maxSteps = int(clamp(uSteps, ${steps.$1}, ${steps.$2}));',
      'int budgetSteps = BUDGET / (depth * children);',
      'if (budgetSteps < maxSteps) maxSteps = budgetSteps;',
      'if (!rayIntersectsBounds(origin, direction, extent, maxDistance)) maxSteps = 0;',
      'float nearT = 0.0;',
      'float farT = maxDistance;',
      'if (abs(o) > extent) return false;',
      'nearT = max(nearT, min(a, b));',
      'farT = min(farT, max(a, b));',
      'if (nearT > farT) return false;',
      'float travelled = 0.0;',
      'if (stepIndex >= maxSteps) break;',
      'hitPoint = origin + direction * travelled;',
      'float distanceValue = sceneDistance(hitPoint, fractalType, depth);',
      'if (distanceValue < hitThreshold)',
      'if (travelled > maxDistance) break;',
      'if (hitStep < 0.0)',
      'surfaceNormal(hitPoint, fractalType, depth);',
    ]) {
      expect(shader.contains(line), isTrue,
          reason: 'CPU replica requires $line');
    }
    // One definition, one march call, four normal calls.
    expect('sceneDistance('.allMatches(shader), hasLength(6));

    children = switch (system) {
      _System.vicsek => [
          (Vector3.zero(), local('childScale')),
          ..._axialChildren(childCounts.single - 1, local('childScale'),
              local('childOffset')),
        ],
      _System.jerusalem => [
          ..._corners(
              childCounts[0], local('cornerScale'), local('cornerOffset')),
          ..._edges(childCounts[1], local('edgeScale'), local('edgeOffset')),
        ],
      _System.octahedron => _axialChildren(
              childCounts.single, local('childScale'), local('childOffset'))
          .toList(),
      _System.cantor => _corners(
          childCounts.single, local('cantorScale'), local('cantorOffset')),
    };
  }

  final _System system;
  late final int budget, depthLimit, stepLimit, normalSamples;
  late final (double, double) iterations, steps;
  late final double zoomFloor,
      cameraDistance,
      focalLength,
      threshold,
      stepScale,
      stepFloor,
      bailoutFloor,
      octahedronSlope,
      baseExtent,
      marginScale;
  late final List<(Vector3, double)> children;
}

RegExpMatch _capture(String source, String pattern) {
  final match = RegExp(pattern).firstMatch(source);
  expect(match, isNotNull, reason: 'CPU replica requires $pattern');
  return match!;
}

(double, double) _limits(String source, String uniform) {
  final match = _capture(source, 'clamp\\($uniform, ([0-9.]+), ([0-9.]+)\\)');
  return (double.parse(match[1]!), double.parse(match[2]!));
}

double _sign(int bit) => bit == 0 ? -1.0 : 1.0;

Iterable<(Vector3, double)> _axialChildren(
    int count, double scale, double offset) sync* {
  for (var i = 0; i < count; i++) {
    final center = Vector3.zero()..[i ~/ 2] = _sign(i % 2) * offset;
    yield (center, scale);
  }
}

List<(Vector3, double)> _corners(int count, double scale, double offset) => [
      for (var i = 0; i < count; i++)
        (
          Vector3(_sign(i % 2), _sign(i ~/ 2 % 2), _sign(i ~/ 4)) * offset,
          scale
        ),
    ];

Iterable<(Vector3, double)> _edges(
    int count, double scale, double offset) sync* {
  for (var i = 0; i < count; i++) {
    final axis = i ~/ 4;
    final first = _sign(i % 2) * offset;
    final second = _sign(i ~/ 2 % 2) * offset;
    yield (
      switch (axis) {
        0 => Vector3(0, first, second),
        1 => Vector3(first, 0, second),
        _ => Vector3(first, second, 0),
      },
      scale
    );
  }
}

class _Camera {
  _Camera(FractalViewState view, this.spec) {
    final a = view.rotation;
    final cx = math.cos(a.x), sx = math.sin(a.x);
    final cy = math.cos(a.y), sy = math.sin(a.y);
    final cz = math.cos(a.z), sz = math.sin(a.z);
    rotation = Matrix3(
      cy * cz,
      sx * sy * cz - cx * sz,
      cx * sy * cz + sx * sz,
      cy * sz,
      sx * sy * sz + cx * cz,
      cx * sy * sz - sx * cz,
      -sy,
      sx * cy,
      cx * cy,
    );
    final zoom = math.max(view.zoom, spec.zoomFloor);
    origin = Vector3(view.pan.x, view.pan.y, 0) +
        rotation.transform(Vector3(0, 0, spec.cameraDistance / zoom));
    hitThreshold = spec.threshold / zoom;
  }

  final _MarchSpec spec;
  late final Matrix3 rotation;
  late final Vector3 origin;
  late final double hitThreshold;

  Vector3 ray(double x, double y) =>
      rotation.transform(Vector3(x, y, -spec.focalLength)).normalized();
}

class _Kernel {
  _Kernel(this.spec, Map<String, Object> params) {
    int param(String key, (double, double) range) =>
        (params[key]! as num).clamp(range.$1, range.$2).toInt();
    depth = math.min(param('iterations', spec.iterations), spec.depthLimit);
    steps = math.min(param('steps', spec.steps), spec.stepLimit);
    bailout =
        math.max((params['bailout']! as num).toDouble(), spec.bailoutFloor);
  }

  final _MarchSpec spec;
  late final int depth, steps;
  late final double bailout;
  int get candidatesPerSample => depth * spec.children.length;
  int get normalCost => spec.normalSamples * candidatesPerSample;

  (int, int) march(_Camera camera, Vector3 ray, {bool bounded = true}) {
    final threshold = camera.hitThreshold;
    var maxSteps = steps;
    if (bounded) {
      final extent = spec.baseExtent + spec.marginScale * threshold;
      if (!_intersects(camera.origin, ray, extent)) return (0, -1);
      maxSteps = math.min(steps, spec.budget ~/ candidatesPerSample);
    }
    var travelled = 0.0;
    var cost = 0;
    for (var step = 0; step < maxSteps; step++) {
      final (distance, candidates) = _distance(camera.origin + ray * travelled);
      cost += candidates;
      if (distance < threshold) return (cost + normalCost, step);
      travelled +=
          math.max(distance * spec.stepScale, threshold * spec.stepFloor);
      if (travelled > bailout) break;
    }
    return (cost, -1);
  }

  bool _intersects(Vector3 origin, Vector3 direction, double extent) {
    var near = 0.0;
    var far = bailout;
    for (var axis = 0; axis < 3; axis++) {
      final o = origin[axis];
      final d = direction[axis];
      if (d == 0) {
        if (o.abs() > extent) return false;
      } else {
        final a = (-extent - o) / d;
        final b = (extent - o) / d;
        near = math.max(near, math.min(a, b));
        far = math.min(far, math.max(a, b));
        if (near > far) return false;
      }
    }
    return true;
  }

  (double, int) _distance(Vector3 point) {
    final octahedron = spec.system == _System.octahedron;
    var x = point.x, y = point.y, z = point.z;
    var worldScale = 1.0;
    var candidates = 0;
    for (var i = 0; i < depth; i++) {
      var best = 1.0e9;
      var bestScale = spec.children.first.$2;
      final fallbackScale = spec.system == _System.vicsek ? bestScale : 1.0;
      var bestX = x / fallbackScale,
          bestY = y / fallbackScale,
          bestZ = z / fallbackScale;
      for (final (center, scale) in spec.children) {
        final cx = (x - center.x) / scale;
        final cy = (y - center.y) / scale;
        final cz = (z - center.z) / scale;
        final distance = _primitive(cx, cy, cz, octahedron) * scale;
        candidates++;
        if (distance < best) {
          best = distance;
          bestScale = scale;
          (bestX, bestY, bestZ) = (cx, cy, cz);
        }
      }
      (x, y, z) = (bestX, bestY, bestZ);
      worldScale *= bestScale;
    }
    return (_primitive(x, y, z, octahedron).abs() * worldScale, candidates);
  }

  double _primitive(double x, double y, double z, bool octahedron) {
    if (octahedron) {
      return ((x.abs() + y.abs() + z.abs() - 1) * spec.octahedronSlope).abs();
    }
    final qx = x.abs() - 1, qy = y.abs() - 1, qz = z.abs() - 1;
    final ox = math.max(qx, 0.0),
        oy = math.max(qy, 0.0),
        oz = math.max(qz, 0.0);
    return math.sqrt(ox * ox + oy * oy + oz * oz) +
        math.min(math.max(qx, math.max(qy, qz)), 0.0);
  }
}
