import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/common_params.dart';
import 'package:vector_math/vector_math_64.dart';

FractalParameter mandelbulbColorScheme({Object defaultValue = 0}) =>
    FractalParameter(
      id: 'colorScheme',
      label: (l10n) => l10n.paramColorScheme,
      type: FractalParamType.enumeration,
      min: 0,
      max: 4,
      step: 1,
      defaultValue: defaultValue,
      options: [
        ...CommonFractalParams.colorScheme4().options,
        FractalParamOption(value: 4, label: (l10n) => l10n.colorSculptural),
      ],
    );

FractalViewState mandelbulbSculpturalView() => FractalViewState(
      pan: Vector2.zero(),
      zoom: 1.72,
      rotation: Vector3(0.3, -0.4, 0.0),
    );
