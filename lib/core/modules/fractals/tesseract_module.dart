// Third-party: flatland-slicing, tesseract-narration, see THIRD_PARTY_NOTICES.md.
import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/builders/built_in_preset_contract.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';

/// Rotation parameter keys, in the Rust projection's application order.
const tesseractPlanes = ['XY', 'XZ', 'YZ', 'XW', 'YW', 'ZW'];

/// Declares the manual projection and slice controls for the Canvas module.
FractalModule buildTesseractModule() {
  const initialAngles = [0.0, -24.0, 20.0, 0.0, 0.0, 0.0];
  final parameters = [
    FractalParameter(
      id: 'viewMode',
      label: (l10n) => l10n.tesseractView,
      type: FractalParamType.enumeration,
      min: 0,
      max: 1,
      step: 1,
      defaultValue: 0,
      options: [
        FractalParamOption(value: 0, label: (l10n) => l10n.tesseractWireframe),
        FractalParamOption(
          value: 1,
          label: (l10n) => l10n.tesseractHypersphere,
        ),
      ],
    ),
    FractalParameter(
      id: 'sliceW',
      label: (l10n) => l10n.tesseractSlicePosition,
      type: FractalParamType.float,
      min: -1.25,
      max: 1.25,
      step: 0.01,
      defaultValue: 0.0,
    ),
    for (final (index, plane) in tesseractPlanes.indexed)
      FractalParameter(
        id: plane.toLowerCase(),
        label: (l10n) => l10n.tesseractAngle(plane),
        type: FractalParamType.float,
        min: -180,
        max: 180,
        step: 1,
        defaultValue: initialAngles[index],
      ),
    FractalParameter(
      id: 'projectionDistance',
      label: (l10n) => l10n.tesseractProjectionDistance,
      type: FractalParamType.float,
      min: 3,
      max: 8,
      step: 0.1,
      defaultValue: 4.0,
    ),
  ];
  final preset = catalogPreset(
    id: 'tesseract-default',
    moduleId: 'tesseract',
    name: 'Tesseract',
    params: {for (final param in parameters) param.id: param.defaultValue},
    view: FractalViewState.initial(),
  );
  return FractalModule(
    id: 'tesseract',
    displayName: (l10n) => l10n.moduleTesseract,
    dimension: FractalDimension.threeD,
    hidesEffectControls: true,
    shaderAsset: '',
    parameters: parameters,
    defaultPreset: preset,
    builtInPresets: [preset],
    setUniforms: (_, _, _, _) {},
  );
}
