import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';

/// The transient path created with the viewer's Draw tool.
const epicyclesCustomPath = 4;

/// A shader-free Canvas module with the standard viewer parameter controls.
FractalModule buildEpicyclesModule() {
  final parameters = [
    FractalParameter(
      id: 'path',
      label: (l10n) => l10n.epicyclesPath,
      type: FractalParamType.enumeration,
      min: 0,
      max: epicyclesCustomPath.toDouble(),
      step: 1,
      defaultValue: 0,
      preserveOnRandomize: true,
      // Built-in indices match the fractal-bridge path choices.
      options: [
        FractalParamOption(value: 0, label: (l10n) => l10n.epicyclesStar),
        FractalParamOption(value: 1, label: (l10n) => l10n.epicyclesSquare),
        FractalParamOption(value: 2, label: (l10n) => l10n.epicyclesKoch),
        FractalParamOption(value: 3, label: (l10n) => l10n.epicyclesHilbert),
        FractalParamOption(
          value: epicyclesCustomPath,
          label: (l10n) => l10n.epicyclesCustom,
        ),
      ],
    ),
    FractalParameter(
      id: 'terms',
      label: (l10n) => l10n.epicyclesTerms,
      type: FractalParamType.integer,
      min: 1,
      max: 256, // fractal_core::epicycles::SAMPLE_COUNT
      step: 1,
      defaultValue: 32,
    ),
    FractalParameter(
      id: 'speed',
      label: (l10n) => l10n.epicyclesSpeed,
      type: FractalParamType.float,
      min: 0.25,
      max: 2,
      step: 0.05,
      defaultValue: 1.0,
    ),
    FractalParameter(
      id: 'showCircles',
      label: (l10n) => l10n.epicyclesShowCircles,
      type: FractalParamType.boolean,
      min: 0,
      max: 1,
      step: 1,
      defaultValue: true,
    ),
    FractalParameter(
      id: 'showTrace',
      label: (l10n) => l10n.epicyclesShowTrace,
      type: FractalParamType.boolean,
      min: 0,
      max: 1,
      step: 1,
      defaultValue: true,
    ),
  ];
  final preset = FractalPreset(
    id: 'epicycles-default',
    moduleId: 'epicycles',
    name: 'Epicycles',
    params: {for (final param in parameters) param.id: param.defaultValue},
    view: FractalViewState.initial(),
    createdAt: DateTime.utc(2026),
    isBuiltIn: true,
  );
  return FractalModule(
    id: 'epicycles',
    displayName: (l10n) => l10n.moduleEpicycles,
    dimension: FractalDimension.twoD,
    animationCapability: FractalAnimationCapability.timeDriven,
    hidesEffectControls: true,
    shaderAsset: '',
    parameters: parameters,
    defaultPreset: preset,
    builtInPresets: [preset],
    setUniforms: (_, _, _, _) {},
  );
}
