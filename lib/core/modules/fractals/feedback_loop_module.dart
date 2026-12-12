import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';

/// Stable catalog and preset identity for the Feedback Loop surface.
const feedbackLoopId = 'feedback_loop';

final _parameters = [
  FractalParameter(
    id: 'rotation',
    label: (l) => l.feedbackRotation,
    type: FractalParamType.float,
    min: -8,
    max: 8,
    step: .5,
    defaultValue: 3.0,
  ),
  FractalParameter(
    id: 'scale',
    label: (l) => l.feedbackScale,
    type: FractalParamType.float,
    min: .93,
    max: 1.06,
    step: .01,
    defaultValue: .97,
  ),
  FractalParameter(
    id: 'offsetX',
    label: (l) => l.feedbackOffsetX,
    type: FractalParamType.float,
    min: -.02,
    max: .02,
    step: .002,
    defaultValue: .0,
  ),
  FractalParameter(
    id: 'offsetY',
    label: (l) => l.feedbackOffsetY,
    type: FractalParamType.float,
    min: -.02,
    max: .02,
    step: .002,
    defaultValue: .0,
  ),
  FractalParameter(
    id: 'hueShift',
    label: (l) => l.feedbackHue,
    type: FractalParamType.integer,
    min: -8,
    max: 8,
    step: 1,
    defaultValue: 4,
  ),
  FractalParameter(
    id: 'decay',
    label: (l) => l.feedbackDecay,
    type: FractalParamType.float,
    min: .01,
    max: .08,
    step: .01,
    defaultValue: .02,
  ),
  FractalParameter(
    id: 'seedShape',
    label: (l) => l.feedbackSeed,
    type: FractalParamType.enumeration,
    min: 0,
    max: 2,
    step: 1,
    defaultValue: 0,
    options: [
      FractalParamOption(value: 0, label: (l) => l.feedbackDot),
      FractalParamOption(value: 1, label: (l) => l.feedbackRing),
      FractalParamOption(value: 2, label: (l) => l.feedbackLine),
    ],
  ),
];
final _byId = {for (final p in _parameters) p.id: p};

/// The bounded transform and seed controls for one iteration.
typedef FeedbackLoopSettings = ({
  double rotation,
  double scale,
  double offsetX,
  double offsetY,
  int hueShift,
  double decay,
  int seedShape,
});

/// Validates values at the render boundary as well as in the UI. Old or
/// imported presets with missing/non-finite values use the declared defaults.
FeedbackLoopSettings feedbackLoopSettings(Map<String, Object> params) {
  double read(String id) {
    final p = _byId[id]!;
    final raw = params[id];
    final value = raw is num && raw.isFinite ? raw : p.defaultValue as num;
    return value.clamp(p.min, p.max).toDouble();
  }

  return (
    rotation: read('rotation'),
    scale: read('scale'),
    offsetX: read('offsetX'),
    offsetY: read('offsetY'),
    hueShift: read('hueShift').round(),
    decay: read('decay'),
    seedShape: read('seedShape').round(),
  );
}

/// Registers the presets and declarative controls; the surface owns its history.
FractalModule buildFeedbackLoopModule() {
  FractalPreset preset(
    String id,
    String name, [
    Map<String, Object> edits = const {},
  ]) => FractalPreset(
    id: '$feedbackLoopId-$id',
    moduleId: feedbackLoopId,
    name: name,
    params: {for (final p in _parameters) p.id: p.defaultValue, ...edits},
    view: FractalViewState.initial(),
    createdAt: DateTime.utc(2026),
    isBuiltIn: true,
  );
  final defaults = preset('default', 'Default');
  return FractalModule(
    id: feedbackLoopId,
    displayName: (l) => l.moduleFeedbackLoop,
    dimension: FractalDimension.twoD,
    animationCapability: FractalAnimationCapability.stepDriven,
    hidesEffectControls: true,
    shaderAsset: '',
    parameters: List.unmodifiable(_parameters),
    defaultPreset: defaults,
    builtInPresets: [
      defaults,
      preset('tunnel', 'Tunnel', {
        'rotation': 0.0,
        'scale': .93,
        'hueShift': -7,
        'seedShape': 1,
      }),
      preset('bloom', 'Bloom', {
        'rotation': -7.0,
        'scale': 1.04,
        'offsetY': .004,
        'hueShift': 7,
        'decay': .03,
        'seedShape': 2,
      }),
    ],
    setUniforms: (_, _, _, _) {},
  );
}
