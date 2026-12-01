part of '../../escape_time_catalog.dart';

final _unitRelaxation = _floatParam(
  id: 'relaxation',
  label: 'Relaxation',
  min: 0.1,
  max: 2.0,
  step: 0.01,
  defaultValue: 1.0,
);

final List<EscapeTimeConfig> _convergentRootFindingCatalog = [
// ── II. Convergent/Root-Finding (escape-time variant) ───
  EscapeTimeConfig(
    id: 'newton_z3',
    name: 'Newton Fractal (z³ - 1)',
    shaderAsset: 'shaders/root_finding/newton_z3_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 4.0,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
    defaultZoom: 0.45,
    defaultColorScheme: 2,
    // Preserve the original resolved Classic independently of the new default.
    classicPreset: catalogPreset(
      id: 'newton_z3-classic',
      moduleId: 'newton_z3',
      name: 'Classic',
      params: {
        'iterations': 80.0,
        'bailout': 4.0,
        'colorScheme': 0,
        'relaxation': 1.0
      },
      view: FractalViewState(
        pan: Vector2(-0.41568627450980394, -0.05411764705882354),
        zoom: 1.4688235294117646,
        rotation: Vector3.zero(),
      ),
    ),
    extraParams: [_unitRelaxation],
  ),
  EscapeTimeConfig(
    id: 'halley',
    name: "Halley's Fractal",
    shaderAsset: 'shaders/root_finding/halley_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 4.0,
    extraParams: [_unitRelaxation],
  ),
  EscapeTimeConfig(
    id: 'householder',
    name: 'Householder Fractal',
    shaderAsset: 'shaders/root_finding/householder_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 4.0,
    extraParams: [
      FractalParameter(
        id: 'relaxation',
        label: (_) => 'Relaxation',
        type: FractalParamType.float,
        min: 0.1,
        max: 2.0,
        step: 0.01,
        defaultValue: 1.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'zeta_newton',
    name: 'Riemann Zeta Newton Basins',
    shaderAsset: 'shaders/root_finding/zeta_newton_gpu.frag',
    defaultIterations: 60,
    defaultBailout: 4.0,
    // The shader places the local Y origin at Im(s) = 16. Frame the
    // critical line Re(s) = 1/2 and its first zeros (~14.13, 21.02, 25.01).
    defaultCenterX: 0.5,
    defaultCenterY: 0.0,
    defaultZoom: 0.05,
    extraParams: [
      FractalParameter(
        id: 'terms',
        label: (_) => 'Series Terms',
        type: FractalParamType.float,
        min: 8,
        max: 48,
        step: 1,
        defaultValue: 28,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'magnet_newton',
    name: 'Magnet Newton',
    shaderAsset: 'shaders/root_finding/magnet_newton_gpu.frag',
    defaultIterations: 90,
    defaultBailout: 6.0,
  ),
  EscapeTimeConfig(
    id: 'hypercomplex_newton',
    name: 'Hypercomplex Newton (Quaternion z³ - 1)',
    shaderAsset:
        'shaders/3d_and_hypercomplex/hypercomplex_escape_time/hypercomplex_newton_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 100,
    defaultBailout: 8.0,
  ),
];
