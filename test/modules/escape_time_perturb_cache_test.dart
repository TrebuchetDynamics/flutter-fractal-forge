import 'dart:ui' as ui;

import 'package:flutter_fractals/core/models/deep_point.dart';
import 'package:flutter_fractals/core/modules/escape_time_perturb_module.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/rendering/persistent_render_target_backend.dart';
import 'package:flutter_fractals/features/renderer/widgets/canvas/fractal_canvas.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' show Vector2;

final _julia = ModuleRegistry().byId('julia');
const _size = ui.Size.square(64);

FractalRenderState _state({
  double dx = 0,
  double zoom = 1e11,
  double c = 1,
  double bailout = 4,
  int iterations = 500,
}) => FractalRenderState(
  view: _julia.defaultPreset.view.copyWith(
    pan: Vector2(dx, 0),
    zoom: zoom,
    deepAnchor: DeepPoint.parse('0', '1', bits: 100),
  ),
  params: {
    'iterations': iterations,
    'juliaCReal': 0.0,
    'juliaCImag': c,
    'bailout': bailout,
  },
  transparentBackground: false,
);

Future<List<int>> _pixels(ui.FragmentShader shader) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(
    recorder,
  ).drawRect(ui.Offset.zero & _size, ui.Paint()..shader = shader);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(64, 64);
  try {
    return (await image.toByteData())!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

class _CountingCanvas extends FractalCanvas {
  _CountingCanvas({
    required super.module,
    required super.state,
    required super.shader,
  }) : super(time: 0);

  int paints = 0;

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    paints++;
    super.paint(canvas, size);
  }
}

void main() {
  test('Mandelbrot perturbation retains its parameter definitions', () {
    final standard = ModuleRegistry().byId('mandelbrot');
    expect(
      buildEscapeTimePerturbModule(standard).parameters,
      orderedEquals(standard.parameters),
    );
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'small pans bind uRefDelta without replacing the exact reference',
    () async {
      final module = buildEscapeTimePerturbModule(_julia);
      final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
      final shader = program.fragmentShader();
      addTearDown(shader.dispose);
      var updates = 0;
      module.orbitUpdates.addListener(() => updates++);

      final initial = _state();
      module.setUniforms(shader, initial, _size, 0);
      expect(module.hasExactOrbit(initial), isFalse);
      await module.exactOrbitReady(initial);
      expect(updates, 1);

      final shift = _state(dx: 1e-14);
      expect(module.hasExactOrbit(shift), isTrue);
      module.setUniforms(shader, shift, _size, 0);
      expect(shader.getUniformFloat('uOrbitLength').shaderIndex, 13);
      expect(shader.getUniformFloat('uCritOffset').shaderIndex, 14);
      final refDelta = shader.getUniformFloat('uRefDelta', 0);
      expect(refDelta.shaderIndex, 15);
      expect(shader.getUniformFloat('uRefDelta', 1).shaderIndex, 16);
      final shiftedPixels = await _pixels(shader);
      refDelta.set(0);
      expect(
        shiftedPixels,
        isNot(orderedEquals(await _pixels(shader))),
        reason: 'a 1e-14 pan must change shader output through uRefDelta',
      );
      await module.exactOrbitReady(shift);
      expect(updates, 1);

      for (final changed in [
        _state(dx: 3e-11), // > two screen widths
        _state(dx: 3e-11, zoom: 1e20), // more fractional bits
        _state(dx: 3e-11, zoom: 1e20, c: 1.00000000000001),
        _state(dx: 3e-11, zoom: 1e20, c: 1.00000000000001, iterations: 16),
      ]) {
        expect(module.hasExactOrbit(changed), isFalse);
        await module.exactOrbitReady(changed);
        expect(module.hasExactOrbit(changed), isTrue);
      }
      expect(updates, 5);
    },
  );

  test(
    'a temporary parameter change does not discard the exact reference',
    () async {
      final module = buildEscapeTimePerturbModule(_julia);
      final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
      final shader = program.fragmentShader();
      addTearDown(shader.dispose);
      final initial = _state();
      await module.exactOrbitReady(initial);

      final changed = _state(iterations: 400);
      module.setUniforms(shader, changed, _size, 0);
      expect(module.hasExactOrbit(changed), isFalse);
      module.setUniforms(shader, initial, _size, 0);
      expect(module.hasExactOrbit(initial), isTrue);
      await module.exactOrbitReady(changed);
    },
  );

  testWidgets('an exact orbit update repaints the same canvas delegate', (
    tester,
  ) async {
    final module = buildEscapeTimePerturbModule(_julia);
    final shader = (await tester.runAsync(
      () async => (await ui.FragmentProgram.fromAsset(
        module.shaderAsset,
      )).fragmentShader(),
    ))!;
    addTearDown(shader.dispose);
    final state = _state(zoom: 1e20);
    final painter = _CountingCanvas(
      module: module,
      state: state,
      shader: shader,
    );
    await tester.pumpWidget(
      Center(
        child: CustomPaint(painter: painter, size: _size),
      ),
    );
    expect(painter.paints, 1);
    expect(module.hasExactOrbit(state), isFalse);
    for (var i = 0; i < 100 && !module.hasExactOrbit(state); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(module.hasExactOrbit(state), isTrue);
    await tester.pump();
    expect(painter.paints, greaterThan(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
    'offscreen capture only binds exact orbits and rejects invalid inputs',
    () async {
      final module = buildEscapeTimePerturbModule(_julia);
      final backend = PersistentRenderTargetBackend();
      addTearDown(backend.dispose);
      final valid = _state(zoom: 1e20);
      final invalid = _state(zoom: 1e20, bailout: -4);
      var bindings = 0;
      Future<ui.Image> capture(FractalRenderState state) => backend.renderPass(
        targetName: 'export',
        width: 64,
        height: 64,
        shaderAsset: module.shaderAsset,
        perturbation: (module: module, state: state),
        setUniforms: (shader, frame) {
          bindings++;
          expect(module.hasExactOrbit(state), isTrue);
          module.setUniforms(shader, state, _size, 0);
        },
      );

      final program = await ui.FragmentProgram.fromAsset(module.shaderAsset);
      final shader = program.fragmentShader();
      addTearDown(shader.dispose);
      module.setUniforms(shader, valid, _size, 0);
      expect(module.hasExactOrbit(valid), isFalse);
      await capture(valid);
      expect(bindings, 1);
      await expectLater(
        capture(invalid),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'diagnostic',
            'Expected a finite positive radius',
          ),
        ),
      );
      expect(
        bindings,
        1,
        reason: 'a failed exact orbit must not bind a preview',
      );
      await capture(valid);
      expect(bindings, 2);
    },
  );
}
