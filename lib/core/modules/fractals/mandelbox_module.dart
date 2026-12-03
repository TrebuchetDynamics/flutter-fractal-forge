import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/modules/builders/built_in_preset_contract.dart';
import 'package:flutter_fractals/core/modules/builders/uniform_layout.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/common_params.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/core/modules/param_reader.dart';
import 'package:vector_math/vector_math_64.dart';

FractalModule buildMandelboxModule() {
  final parameters = [
    CommonFractalParams.iterations(defaultValue: 15, min: 5, max: 30),
    FractalParameter(
      id: 'colorScheme',
      label: (l10n) => l10n.paramColorScheme,
      type: FractalParamType.integer,
      min: 0,
      max: 8,
      step: 1,
      defaultValue: 2,
      options: [
        FractalParamOption(value: 8, label: (l10n) => l10n.colorSculptural),
      ],
    ),
    FractalParameter(
      id: 'foldLimit',
      label: (_) => 'Fold Limit',
      type: FractalParamType.float,
      min: 0.5,
      max: 1.5,
      step: 0.01,
      defaultValue: 1.0,
    ),
    FractalParameter(
      id: 'scale',
      label: (_) => 'Scale',
      type: FractalParamType.float,
      min: 1.5,
      max: 4.0,
      step: 0.05,
      defaultValue: 2.0,
    ),
    FractalParameter(
      id: 'maxSteps',
      label: (_) => 'Ray Steps',
      type: FractalParamType.integer,
      min: 40,
      max: 150,
      step: 10,
      defaultValue: 80,
    ),
  ];

  final defaultPreset = catalogPreset(
    id: 'mandelbox-default',
    moduleId: 'mandelbox',
    name: 'Default',
    params: const {
      'iterations': 15,
      'colorScheme': 8,
      'foldLimit': 1.0,
      'scale': 2.0,
      'maxSteps': 80,
    },
    view: FractalViewState(
      pan: Vector2.zero(),
      zoom: 0.155,
      rotation: Vector3(0.25, -1.0, 0.0),
    ),
  );

  return FractalModule(
    id: 'mandelbox',
    displayName: (_) => 'Mandelbox',
    dimension: FractalDimension.threeD,
    shaderAsset:
        'shaders/3d_and_hypercomplex/raymarched_volumes/mandelbox_3d_gpu.frag',
    parameters: parameters,
    defaultPreset: defaultPreset,
    builtInPresets: [
      // Folded Space — original material and framing
      defaultPreset.copyWith(
        id: 'mandelbox-folded-space',
        name: 'Folded Space',
        params: const {
          'iterations': 15,
          'colorScheme': 2,
          'foldLimit': 1.0,
          'scale': 2.0,
          'maxSteps': 80,
        },
        view: FractalViewState(
          pan: Vector2.zero(),
          zoom: 0.55,
          rotation: Vector3(0.3, -0.4, 0.0),
        ),
      ),
      // Crystal Cathedral — high iterations, low scale
      defaultPreset.copyWith(
        id: 'mandelbox-cathedral',
        name: 'Crystal Cathedral',
        params: {
          'iterations': 20,
          'colorScheme': 4,
          'foldLimit': 1.0,
          'scale': 1.8,
          'maxSteps': 100,
        },
        view: FractalViewState(
          pan: Vector2.zero(),
          zoom: 0.25,
          rotation: Vector3(0.5, 0.2, 0.0),
        ),
      ),
      // Inferno Box — fire palette, high scale
      defaultPreset.copyWith(
        id: 'mandelbox-inferno',
        name: 'Inferno Box',
        params: {
          'iterations': 18,
          'colorScheme': 0,
          'foldLimit': 1.0,
          'scale': 2.5,
          'maxSteps': 90,
        },
        view: FractalViewState(
          pan: Vector2.zero(),
          zoom: 1.2,
          rotation: Vector3(0.6, -0.3, 0.1),
        ),
      ),
      // Deep Ocean — ocean palette, folded geometry
      defaultPreset.copyWith(
        id: 'mandelbox-ocean',
        name: 'Deep Ocean',
        params: {
          'iterations': 15,
          'colorScheme': 1,
          'foldLimit': 0.9,
          'scale': 2.0,
          'maxSteps': 80,
        },
        view: FractalViewState(
          pan: Vector2.zero(),
          zoom: 1.8,
          rotation: Vector3(0.2, 0.8, 0.0),
        ),
      ),
    ],
    setUniforms: (shader, state, size, time) {
      final iterations = readDouble(state.params, 'iterations', 15);
      final colorScheme = readDouble(state.params, 'colorScheme', 2);
      final foldLimit = readDouble(state.params, 'foldLimit', 1.0);
      final scale = readDouble(state.params, 'scale', 2.0);
      final maxSteps = readDouble(state.params, 'maxSteps', 80);
      final foldValue = foldLimit * 2.0; // always 2 * foldLimit
      const mR2 = 0.25; // fixed inner sphere radius²
      const fR2 = 1.0; // fixed outer sphere radius²

      // Uniform layout must match mandelbox_3d_gpu.frag exactly.
      setRaymarched3DFrameUniforms(
        setFloat: shader.setFloat,
        time: time,
        width: size.width,
        height: size.height,
        view: state.view,
      );
      shader.setFloat(9, iterations);
      shader.setFloat(10, colorScheme);
      shader.setFloat(11, foldLimit);
      shader.setFloat(12, foldValue);
      shader.setFloat(13, mR2);
      shader.setFloat(14, fR2);
      shader.setFloat(15, scale);
      shader.setFloat(16, maxSteps);
      shader.setFloat(17, state.transparentBackground ? 1.0 : 0.0);
    },
  );
}
