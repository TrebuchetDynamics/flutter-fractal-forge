part of '../../escape_time_catalog.dart';

final List<EscapeTimeConfig> _kaleidoscopesCatalog = [
// ── XVI. Kaleidoscopes ────────────────────────────────
  EscapeTimeConfig(
    id: 'kaleidoscope_basic',
    name: 'Kaleidoscope Basic',
    displayName: (l10n) => 'Kaleidoscope Basic',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/classic_symmetry/kaleidoscope_basic_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_rays',
    name: 'Kaleidoscope Rays',
    displayName: (l10n) => 'Kaleidoscope Rays',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/radial_ornaments/kaleidoscope_rays_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_mandala',
    name: 'Kaleidoscope Mandala',
    displayName: (l10n) => 'Kaleidoscope Mandala',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/classic_symmetry/kaleidoscope_mandala_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 2,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_star',
    name: 'Kaleidoscope Star',
    displayName: (l10n) => 'Kaleidoscope Star',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/radial_ornaments/kaleidoscope_star_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_snowflake',
    name: 'Kaleidoscope Snowflake',
    displayName: (l10n) => 'Kaleidoscope Snowflake',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/classic_symmetry/kaleidoscope_snowflake_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 3,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_flower',
    name: 'Kaleidoscope Flower',
    displayName: (l10n) => 'Kaleidoscope Flower',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/radial_ornaments/kaleidoscope_flower_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_jewel',
    name: 'Kaleidoscope Jewel',
    displayName: (l10n) => 'Kaleidoscope Jewel',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/textured_light/kaleidoscope_jewel_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 2,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_spiral',
    name: 'Kaleidoscope Spiral',
    displayName: (l10n) => 'Kaleidoscope Spiral',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/radial_ornaments/kaleidoscope_spiral_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_geometric',
    name: 'Kaleidoscope Geometric',
    displayName: (l10n) => 'Kaleidoscope Geometric',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/classic_symmetry/kaleidoscope_geometric_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_crystal',
    name: 'Kaleidoscope Crystal',
    displayName: (l10n) => 'Kaleidoscope Crystal',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/classic_symmetry/kaleidoscope_crystal_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 2,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_wave',
    name: 'Kaleidoscope Wave',
    displayName: (l10n) => 'Kaleidoscope Wave',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/radial_ornaments/kaleidoscope_wave_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_fractal',
    name: 'Kaleidoscope Fractal',
    displayName: (l10n) => 'Kaleidoscope Fractal',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/textured_light/kaleidoscope_fractal_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_rosette',
    name: 'Kaleidoscope Rosette',
    displayName: (l10n) => 'Kaleidoscope Rosette',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/classic_symmetry/kaleidoscope_rosette_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 2,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_ring',
    name: 'Kaleidoscope Ring',
    displayName: (l10n) => 'Kaleidoscope Ring',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/radial_ornaments/kaleidoscope_ring_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),
  EscapeTimeConfig(
    id: 'kaleidoscope_nebula',
    name: 'Kaleidoscope Nebula',
    displayName: (l10n) => 'Kaleidoscope Nebula',
    category: 'Kaleidoscopes',
    shaderAsset:
        'shaders/kaleidoscopes/textured_light/kaleidoscope_nebula_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    defaultIterations: 1,
    defaultColorScheme: 3,
    defaultCenterX: 0.0,
    defaultCenterY: 0.0,
  ),

// === Merged from pre-force-update local catalog ===
  EscapeTimeConfig(
    id: 'alternated_iteration',
    name: 'Alternated Iteration',
    shaderAsset:
        'shaders/escape_time_family/experimental_named/coupled_orbits/alternated_iteration_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'c2Real',
        label: 'C2 real',
        min: -2.0,
        max: 2.0,
        step: 0.01,
        defaultValue: -0.4,
      ),
      _floatParam(
        id: 'c2Imag',
        label: 'C2 imag',
        min: -2.0,
        max: 2.0,
        step: 0.01,
        defaultValue: 0.6,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'bedhead',
    name: 'Bedhead',
    shaderAsset:
        'shaders/escape_time_family/experimental_named/discrete_attractors/bedhead_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'paramA',
        label: 'A',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: -0.81,
      ),
      _floatParam(
        id: 'paramB',
        label: 'B',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: -0.92,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'bogdanov_map',
    name: 'Bogdanov Map',
    shaderAsset: 'shaders/strange_attractors/bogdanov_map_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'eps',
        label: 'Epsilon',
        min: -2.0,
        max: 2.0,
        step: 0.01,
        defaultValue: 0.1,
      ),
      _floatParam(
        id: 'k',
        label: 'K',
        min: -4.0,
        max: 4.0,
        step: 0.01,
        defaultValue: 1.2,
      ),
      _floatParam(
        id: 'mu',
        label: 'Mu',
        min: -4.0,
        max: 4.0,
        step: 0.01,
        defaultValue: 0.5,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'buddhabrot_full',
    name: 'Buddhabrot Full',
    shaderAsset:
        'shaders/escape_time_family/families/buddhabrot/buddhabrot_full_gpu.frag',
    defaultIterations: 160,
    extraParams: [
      _floatParam(
        id: 'samples',
        label: 'Samples',
        min: 4.0,
        max: 32.0,
        step: 1.0,
        defaultValue: 18.0,
      ),
      _floatParam(
        id: 'minIter',
        label: 'Min escape iterations',
        min: 1.0,
        max: 80.0,
        step: 1.0,
        defaultValue: 10.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'buffalo2',
    name: 'Buffalo2',
    shaderAsset:
        'shaders/escape_time_family/families/buffalo/buffalo2_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'buffalo_power7',
    name: 'Buffalo Power7',
    shaderAsset:
        'shaders/escape_time_family/families/buffalo/power_plane/buffalo_power_gpu.frag',
    extraParams: [_powerParam(7.0)],
  ),
  EscapeTimeConfig(
    id: 'burning_ship_power7',
    name: 'Burning Ship Power7',
    shaderAsset:
        'shaders/escape_time_family/families/burning_ship/parameter_plane/burning_ship_power7_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'burning_ship_power7_julia',
    name: 'Burning Ship Power7 Julia',
    shaderAsset:
        'shaders/escape_time_family/families/burning_ship/julia_sets/burning_ship_power7_julia_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'celtic2',
    name: 'Celtic2',
    shaderAsset: 'shaders/escape_time_family/families/celtic/celtic2_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'celtic_power7',
    name: 'Celtic Power7',
    shaderAsset:
        'shaders/escape_time_family/families/celtic/power_plane/celtic_power_gpu.frag',
    extraParams: [_powerParam(7.0)],
  ),
  EscapeTimeConfig(
    id: 'chebyshev_fractal',
    name: 'Chebyshev Fractal',
    shaderAsset:
        'shaders/escape_time_family/newton_and_orthogonal/high_order_root_methods/chebyshev_fractal_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'chebyshev_halley_param',
    name: 'Chebyshev Halley Param',
    shaderAsset: 'shaders/root_finding/chebyshev_halley_param_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'lambda',
        label: 'Lambda',
        min: 0,
        max: 1,
        step: 0.01,
        defaultValue: 0.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'cosecant_julia',
    name: 'Cosecant Julia',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/elementary_trig/cosecant_julia_gpu.frag',
    extraParams: _complexConstantParams(-0.4, 0.6),
  ),
  EscapeTimeConfig(
    id: 'cosecant_mandelbrot',
    name: 'Cosecant Mandelbrot',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/elementary_trig/cosecant_mandelbrot_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'cotangent_julia',
    name: 'Cotangent Julia',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/elementary_trig/cotangent_julia_gpu.frag',
    extraParams: _complexConstantParams(-0.4, 0.6),
  ),
  EscapeTimeConfig(
    id: 'cotangent_mandelbrot',
    name: 'Cotangent Mandelbrot',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/elementary_trig/cotangent_mandelbrot_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'dirichlet_eta',
    name: 'Dirichlet Eta',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/special_functions/dirichlet_eta_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'domain_coloring',
    name: 'Domain Coloring',
    shaderAsset:
        'shaders/escape_time_family/orbit_and_domain/domain_coloring_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
  ),
  EscapeTimeConfig(
    id: 'exp_additive_mandelbrot',
    name: 'Exp Additive Mandelbrot',
    shaderAsset:
        'shaders/escape_time_family/mandelbrot_variants/iterative_maps/exp_additive_mandelbrot_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'fractal_dream',
    name: 'Fractal Dream',
    shaderAsset:
        'shaders/escape_time_family/experimental_named/discrete_attractors/fractal_dream_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'paramA',
        label: 'A',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: 1.468,
      ),
      _floatParam(
        id: 'paramB',
        label: 'B',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: 2.407,
      ),
      _floatParam(
        id: 'paramC',
        label: 'C',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: 0.194,
      ),
      _floatParam(
        id: 'paramD',
        label: 'D',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: 1.438,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'gray_scott_rd',
    name: 'Gray Scott Rd',
    shaderAsset: 'shaders/cellular_and_stochastic/gray_scott_rd_gpu.frag',
    animationCapability: FractalAnimationCapability.timeDriven,
    extraParams: [
      _floatParam(
        id: 'feedRate',
        label: 'Feed Rate',
        min: 0.01,
        max: 0.08,
        step: 0.001,
        defaultValue: 0.04,
      ),
      _floatParam(
        id: 'killRate',
        label: 'Kill Rate',
        min: 0.04,
        max: 0.08,
        step: 0.001,
        defaultValue: 0.06,
      ),
      _floatParam(
        id: 'scale',
        label: 'Pattern Scale',
        min: 1,
        max: 20,
        step: 0.1,
        defaultValue: 5.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'hofstadter_butterfly',
    name: 'Hofstadter Butterfly',
    shaderAsset:
        'shaders/escape_time_family/geometry_and_ifs/hofstadter_butterfly_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'inverse_quadratic',
    name: 'Inverse Quadratic',
    shaderAsset:
        'shaders/escape_time_family/polynomial_maps/inverse_quadratic_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'jacobi_sn',
    name: 'Jacobi Sn',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/special_functions/jacobi_sn_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'k',
        label: 'Modulus k',
        min: 0.0,
        max: 1.0,
        step: 0.01,
        defaultValue: 0.5,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'jarratt',
    name: 'Jarratt',
    shaderAsset: 'shaders/root_finding/jarratt_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'jason_rampe_1',
    name: 'Jason Rampe 1',
    shaderAsset:
        'shaders/escape_time_family/experimental_named/discrete_attractors/jason_rampe_1_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'paramA',
        label: 'A',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: 1.7,
      ),
      _floatParam(
        id: 'paramB',
        label: 'B',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: 1.7,
      ),
      _floatParam(
        id: 'paramC',
        label: 'C',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: 0.6,
      ),
      _floatParam(
        id: 'paramD',
        label: 'D',
        min: -3,
        max: 3,
        step: 0.001,
        defaultValue: 1.2,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'jason_rampe_2',
    name: 'Jason Rampe 2',
    shaderAsset:
        'shaders/escape_time_family/experimental_named/discrete_attractors/jason_rampe_2_gpu.frag',
    extraParams: [
      FractalParameter(
        id: 'paramA',
        label: (_) => 'A',
        type: FractalParamType.float,
        min: -4.0,
        max: 4.0,
        step: 0.01,
        defaultValue: 2.1,
      ),
      FractalParameter(
        id: 'paramB',
        label: (_) => 'B',
        type: FractalParamType.float,
        min: -4.0,
        max: 4.0,
        step: 0.01,
        defaultValue: -2.3,
      ),
      FractalParameter(
        id: 'paramC',
        label: (_) => 'C',
        type: FractalParamType.float,
        min: -4.0,
        max: 4.0,
        step: 0.01,
        defaultValue: 0.8,
      ),
      FractalParameter(
        id: 'paramD',
        label: (_) => 'D',
        type: FractalParamType.float,
        min: -4.0,
        max: 4.0,
        step: 0.01,
        defaultValue: -0.7,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'king',
    name: 'King',
    shaderAsset:
        'shaders/escape_time_family/experimental_named/discrete_attractors/king_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'beta',
        label: 'Beta',
        min: 0,
        max: 2,
        step: 0.01,
        defaultValue: 0.5,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'kleinian_limit_set',
    name: 'Kleinian Limit Set',
    shaderAsset: 'shaders/ifs_and_geometric/kleinian_limit_set_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'traceReal',
        label: 'Trace real',
        min: -4.0,
        max: 4.0,
        step: 0.01,
        defaultValue: 1.9,
      ),
      _floatParam(
        id: 'traceImag',
        label: 'Trace imag',
        min: -4.0,
        max: 4.0,
        step: 0.01,
        defaultValue: 0.2,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'laguerre_fractal',
    name: 'Laguerre Fractal',
    shaderAsset:
        'shaders/escape_time_family/newton_and_orthogonal/high_order_root_methods/laguerre_fractal_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'magnetic_pendulum',
    name: 'Magnetic Pendulum',
    shaderAsset:
        'shaders/escape_time_family/experimental_named/physical_simulation/magnetic_pendulum_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'friction',
        label: 'Friction',
        min: 0.01,
        max: 1,
        step: 0.01,
        defaultValue: 0.01,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'mandelbrot_et',
    name: 'Mandelbrot Et',
    shaderAsset: 'shaders/legacy/escape_time/mandelbrot_et.frag',
  ),
  EscapeTimeConfig(
    id: 'mandelbrot_hardgrad',
    name: 'Mandelbrot Hardgrad',
    shaderAsset: 'shaders/legacy/diagnostics/mandelbrot_hardgrad.frag',
    setCustomTail: (shader, _, transparency) {
      shader.setFloat(9, transparency);
      // The diagnostic gradient sums the stop slots, even with no stops.
      // Keep the original zero-stop gradient without exposing palette knobs.
      for (var slot = 10; slot <= 42; slot++) {
        shader.setFloat(slot, 0);
      }
    },
  ),
  EscapeTimeConfig(
    id: 'mandelbrot_simple',
    name: 'Mandelbrot Simple',
    shaderAsset: 'shaders/legacy/diagnostics/mandelbrot_simple.frag',
  ),
  EscapeTimeConfig(
    id: 'mandelbrot_tex',
    name: 'Mandelbrot Tex',
    shaderAsset: 'shaders/legacy/escape_time/mandelbrot_tex.frag',
    usesPaletteSampler: true,
  ),
  EscapeTimeConfig(
    id: 'mandel_julia_dual',
    name: 'Mandel Julia Dual',
    shaderAsset: 'shaders/escape_time_family/core/mandel_julia_dual_gpu.frag',
    extraParams: [
      FractalParameter(
        id: 'juliaCReal',
        label: (l10n) => l10n.paramJuliaCReal,
        type: FractalParamType.float,
        min: -2.0,
        max: 2.0,
        step: 0.001,
        defaultValue: -0.7269,
      ),
      FractalParameter(
        id: 'juliaCImag',
        label: (l10n) => l10n.paramJuliaCImag,
        type: FractalParamType.float,
        min: -2.0,
        max: 2.0,
        step: 0.001,
        defaultValue: 0.1889,
      ),
    ],
    setCustomTail: (shader, extra, transparency) {
      shader.setFloat(9, extra[0]); // uJuliaReal
      shader.setFloat(10, extra[1]); // uJuliaImag
      shader.setFloat(11, transparency); // uTransparentBg
    },
  ),
  EscapeTimeConfig(
    id: 'mandel_step_escape',
    name: 'Mandel Step Escape',
    shaderAsset: 'shaders/legacy/escape_time/mandel_step_escape.frag',
  ),
  EscapeTimeConfig(
    id: 'mittag_leffler',
    name: 'Mittag Leffler',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/special_functions/mittag_leffler_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'alpha',
        label: 'Alpha',
        min: 0.1,
        max: 4.0,
        step: 0.01,
        defaultValue: 1.5,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'muller',
    name: 'Muller',
    shaderAsset: 'shaders/root_finding/muller_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'ostrowski_squared_16',
    name: 'Ostrowski Squared (Order 16)',
    shaderAsset: 'shaders/root_finding/neta_order16_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'noor_newton',
    name: 'Noor Newton',
    shaderAsset: 'shaders/root_finding/noor_newton_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'a',
        label: 'A',
        min: 0.0,
        max: 1.0,
        step: 0.01,
        defaultValue: 0.5,
      ),
      _floatParam(
        id: 'b',
        label: 'B',
        min: 0.0,
        max: 1.0,
        step: 0.01,
        defaultValue: 0.5,
      ),
      _floatParam(
        id: 'c',
        label: 'C',
        min: 0.0,
        max: 1.0,
        step: 0.01,
        defaultValue: 0.5,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'nova_degree5',
    name: 'Nova Degree5',
    shaderAsset:
        'shaders/escape_time_family/families/nova/parameter_plane/nova_degree5_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'nova_degree5_julia',
    name: 'Nova Degree5 Julia',
    shaderAsset:
        'shaders/escape_time_family/families/nova/julia_sets/nova_degree5_julia_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'nova_mandelbrot',
    name: 'Nova Mandelbrot',
    shaderAsset:
        'shaders/escape_time_family/families/nova/parameter_plane/nova_mandelbrot_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'orbit_trap_cross',
    name: 'Orbit Trap Cross',
    shaderAsset:
        'shaders/escape_time_family/orbit_and_domain/orbit_trap_cross_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'orbit_trap_point',
    name: 'Orbit Trap Point',
    shaderAsset:
        'shaders/escape_time_family/orbit_and_domain/orbit_trap_point_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'trapReal',
        label: 'Trap (Real)',
        min: -2,
        max: 2,
        step: 0.01,
        defaultValue: 0.0,
      ),
      _floatParam(
        id: 'trapImag',
        label: 'Trap (Imag)',
        min: -2,
        max: 2,
        step: 0.01,
        defaultValue: 0.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'orbit_trap_ring',
    name: 'Orbit Trap Ring',
    shaderAsset:
        'shaders/escape_time_family/orbit_and_domain/orbit_trap_ring_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'ringRadius',
        label: 'Ring Radius',
        min: 0.01,
        max: 5,
        step: 0.01,
        defaultValue: 0.01,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'ostrowski',
    name: 'Ostrowski',
    shaderAsset: 'shaders/root_finding/ostrowski_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'phase_portrait',
    name: 'Phase Portrait',
    shaderAsset:
        'shaders/escape_time_family/orbit_and_domain/phase_portrait_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'picard_mann_newton',
    name: 'Picard Mann Newton',
    shaderAsset: 'shaders/root_finding/picard_mann_newton_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'alpha',
        label: 'Alpha',
        min: 0,
        max: 1,
        step: 0.01,
        defaultValue: 0.5,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'schroeder_z5',
    name: 'Schroeder Z5',
    shaderAsset: 'shaders/root_finding/schroeder_z5_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'schroeder_z6',
    name: 'Schroeder Z6',
    shaderAsset: 'shaders/root_finding/schroeder_z6_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'secant_julia',
    name: 'Secant Julia',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/elementary_trig/secant_julia_gpu.frag',
    extraParams: _complexConstantParams(-0.4, 0.6),
  ),
  EscapeTimeConfig(
    id: 'secant_mandelbrot',
    name: 'Secant Mandelbrot',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/elementary_trig/secant_mandelbrot_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'shape_modulus_julia',
    name: 'Shape Modulus Julia',
    shaderAsset:
        'shaders/escape_time_family/julia_variants/shape_modulus_julia_gpu.frag',
    defaultZoom: 0.4,
    extraParams: [
      _floatParam(
          id: 'shapeType',
          label: 'Shape',
          min: 0,
          max: 3,
          step: 1,
          defaultValue: 0),
      _floatParam(
          id: 'shapeScale',
          label: 'Shape Scale',
          min: 0,
          max: 2,
          step: 0.01,
          defaultValue: 0.5),
      _floatParam(
          id: 'seedReal',
          label: 'Seed Real',
          min: -2,
          max: 2,
          step: 0.01,
          defaultValue: -0.7),
      _floatParam(
          id: 'seedImag',
          label: 'Seed Imaginary',
          min: -2,
          max: 2,
          step: 0.01,
          defaultValue: 0.27),
    ],
  ),
  EscapeTimeConfig(
    id: 'sierpinski_julia_rational',
    name: 'Sierpinski Julia Rational',
    shaderAsset: 'shaders/ifs_and_geometric/sierpinski_julia_rational_gpu.frag',
    extraParams: _complexConstantParams(-0.1, 0.0),
  ),
  EscapeTimeConfig(
    id: 'sprott_g',
    name: 'Sprott G',
    shaderAsset: 'shaders/strange_attractors/sprott_g_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'sprott_h',
    name: 'Sprott H',
    shaderAsset: 'shaders/strange_attractors/sprott_h_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'sprott_i',
    name: 'Sprott I',
    shaderAsset: 'shaders/strange_attractors/sprott_i_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'sprott_k',
    name: 'Sprott K',
    shaderAsset: 'shaders/strange_attractors/sprott_k_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'sprott_l',
    name: 'Sprott L',
    shaderAsset: 'shaders/strange_attractors/sprott_l_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'sprott_m',
    name: 'Sprott M',
    shaderAsset: 'shaders/strange_attractors/sprott_m_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'sprott_n',
    name: 'Sprott N',
    shaderAsset: 'shaders/strange_attractors/sprott_n_gpu.frag',
    defaultIterations: 133,
    defaultBailout: 4.9,
    defaultCenterX: -0.11033250391483307,
    defaultCenterY: -1.1267447471618652,
    defaultZoom: 0.2,
  ),
  EscapeTimeConfig(
    id: 'sprott_o',
    name: 'Sprott O',
    shaderAsset: 'shaders/strange_attractors/sprott_o_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'sprott_s',
    name: 'Sprott S',
    shaderAsset: 'shaders/strange_attractors/sprott_s_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'steffensen',
    name: 'Steffensen',
    shaderAsset: 'shaders/root_finding/steffensen_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'steffensen_order8',
    name: 'Steffensen Order8',
    shaderAsset: 'shaders/root_finding/steffensen_order8_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'higher_order_root_basin_family',
    name: 'Higher-Order Root Basin Family',
    shaderAsset: 'shaders/root_finding/higher_order_root_basin_family_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 64.0,
    category: 'Root-Finding',
    extraParams: [
      _floatParam(
        id: 'alpha',
        label: 'Alpha',
        min: 0,
        max: 2,
        step: 0.05,
        defaultValue: 0.5,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'superexponential',
    name: 'Superexponential',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/exponential_iteration/superexponential_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'super_halley',
    name: 'Super Halley',
    shaderAsset: 'shaders/root_finding/super_halley_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'symmetric_icon',
    name: 'Symmetric Icon',
    shaderAsset:
        'shaders/escape_time_family/geometry_and_ifs/symmetric_icon_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'lambda',
        label: 'Lambda',
        min: -4,
        max: 4,
        step: 0.001,
        defaultValue: 2.409,
      ),
      _floatParam(
        id: 'alpha',
        label: 'Alpha',
        min: -4,
        max: 4,
        step: 0.01,
        defaultValue: -2.5,
      ),
      _floatParam(
        id: 'symmetryOrder',
        label: 'Symmetry Order',
        min: 2,
        max: 8,
        step: 1,
        defaultValue: 5.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'transcendental_sin',
    name: 'Transcendental Sin',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/elementary_trig/transcendental_sin_gpu.frag',
  ),
  EscapeTimeConfig(
    id: 'traub_ostrowski',
    name: 'Traub Ostrowski',
    shaderAsset: 'shaders/root_finding/traub_ostrowski_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'alpha',
        label: 'Alpha',
        min: 0,
        max: 2,
        step: 0.01,
        defaultValue: 1.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'weierstrass_elliptic',
    name: 'Weierstrass Elliptic',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/special_functions/weierstrass_elliptic_gpu.frag',
    defaultCenterX: -0.311764705882353,
    defaultCenterY: 0.0039215686274509665,
    defaultZoom: 1.0876470588235294,
    extraParams: [
      _floatParam(
        id: 'g2',
        label: 'g₂',
        min: -8,
        max: 8,
        step: 0.1,
        defaultValue: 4.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'weierstrass_function',
    name: 'Weierstrass Function',
    shaderAsset:
        'shaders/trigonometric_and_transcendental/special_functions/weierstrass_function_gpu.frag',
    extraParams: [
      _floatParam(
        id: 'a',
        label: 'a',
        min: 0.01,
        max: 0.99,
        step: 0.01,
        defaultValue: 0.5,
      ),
      _floatParam(
        id: 'b',
        label: 'b',
        min: 2,
        max: 15,
        step: 1,
        defaultValue: 7.0,
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'newton_z3_nova',
    name: 'Newton z³ Nova',
    shaderAsset: 'shaders/root_finding/newton_z3_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 8.0,
    defaultZoom: 0.7,
    category: 'Convergent & Root-Finding',
    extraParams: [
      FractalParameter(
        id: 'relaxation',
        label: (l10n) => 'Relaxation',
        type: FractalParamType.float,
        min: 0.1,
        max: 2.0,
        step: 0.05,
        defaultValue: 1.0,
      ),
    ],
    extraPresets: [
      catalogPreset(
        id: 'newton-z3-nova-classic',
        moduleId: 'newton_z3_nova',
        name: 'Classic',
        params: {
          'iterations': 80,
          'bailout': 8.0,
          'colorScheme': 0,
          'relaxation': 1.0
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 0.7, rotation: Vector3.zero()),
      ),
      catalogPreset(
        id: 'newton-z3-nova-relaxed',
        moduleId: 'newton_z3_nova',
        name: 'Relaxed',
        params: {
          'iterations': 100,
          'bailout': 8.0,
          'colorScheme': 1,
          'relaxation': 1.5
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 0.8, rotation: Vector3.zero()),
      ),
    ],
  ),

  EscapeTimeConfig(
    id: 'newton_z4_nova',
    name: 'Newton z⁴ Nova',
    shaderAsset: 'shaders/root_finding/newton_z4_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 8.0,
    defaultZoom: 0.7,
    category: 'Convergent & Root-Finding',
    extraParams: [
      FractalParameter(
        id: 'relaxation',
        label: (l10n) => 'Relaxation',
        type: FractalParamType.float,
        min: 0.1,
        max: 2.0,
        step: 0.05,
        defaultValue: 1.0,
      ),
    ],
    extraPresets: [
      catalogPreset(
        id: 'newton-z4-nova-classic',
        moduleId: 'newton_z4_nova',
        name: 'Classic',
        params: {
          'iterations': 80,
          'bailout': 8.0,
          'colorScheme': 0,
          'relaxation': 1.0
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 0.7, rotation: Vector3.zero()),
      ),
    ],
  ),

  EscapeTimeConfig(
    id: 'newton_z5_nova',
    name: 'Newton z⁵ Nova',
    shaderAsset: 'shaders/root_finding/newton_z5_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 8.0,
    defaultZoom: 0.7,
    category: 'Convergent & Root-Finding',
    extraParams: [
      FractalParameter(
        id: 'relaxation',
        label: (l10n) => 'Relaxation',
        type: FractalParamType.float,
        min: 0.1,
        max: 2.0,
        step: 0.05,
        defaultValue: 1.0,
      ),
    ],
    extraPresets: [
      catalogPreset(
        id: 'newton-z5-nova-classic',
        moduleId: 'newton_z5_nova',
        name: 'Classic',
        params: {
          'iterations': 80,
          'bailout': 8.0,
          'colorScheme': 0,
          'relaxation': 1.0
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 0.7, rotation: Vector3.zero()),
      ),
    ],
  ),

  EscapeTimeConfig(
    id: 'newton_z6_nova',
    name: 'Newton z⁶ Nova',
    shaderAsset: 'shaders/root_finding/newton_z6_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 8.0,
    defaultZoom: 0.7,
    category: 'Convergent & Root-Finding',
    extraParams: [
      FractalParameter(
        id: 'relaxation',
        label: (l10n) => 'Relaxation',
        type: FractalParamType.float,
        min: 0.1,
        max: 2.0,
        step: 0.05,
        defaultValue: 1.0,
      ),
    ],
    extraPresets: [
      catalogPreset(
        id: 'newton-z6-nova-classic',
        moduleId: 'newton_z6_nova',
        name: 'Classic',
        params: {
          'iterations': 80,
          'bailout': 8.0,
          'colorScheme': 0,
          'relaxation': 1.0
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 0.7, rotation: Vector3.zero()),
      ),
    ],
  ),

  EscapeTimeConfig(
    id: 'halley_nova',
    name: 'Halley Nova',
    shaderAsset: 'shaders/root_finding/halley_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 8.0,
    defaultZoom: 0.7,
    category: 'Convergent & Root-Finding',
    extraParams: [
      FractalParameter(
        id: 'relaxation',
        label: (l10n) => 'Relaxation',
        type: FractalParamType.float,
        min: 0.1,
        max: 2.0,
        step: 0.05,
        defaultValue: 1.0,
      ),
    ],
    extraPresets: [
      catalogPreset(
        id: 'halley-nova-classic',
        moduleId: 'halley_nova',
        name: 'Classic',
        params: {
          'iterations': 80,
          'bailout': 8.0,
          'colorScheme': 0,
          'relaxation': 1.0
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 0.7, rotation: Vector3.zero()),
      ),
    ],
  ),

  EscapeTimeConfig(
    id: 'schroeder_nova',
    name: 'Schröder Nova',
    shaderAsset: 'shaders/root_finding/schroeder_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 8.0,
    defaultZoom: 0.7,
    category: 'Convergent & Root-Finding',
    extraParams: [
      FractalParameter(
        id: 'relaxation',
        label: (l10n) => 'Relaxation',
        type: FractalParamType.float,
        min: 0.1,
        max: 2.0,
        step: 0.05,
        defaultValue: 1.0,
      ),
    ],
    extraPresets: [
      catalogPreset(
        id: 'schroeder-nova-classic',
        moduleId: 'schroeder_nova',
        name: 'Classic',
        params: {
          'iterations': 80,
          'bailout': 8.0,
          'colorScheme': 0,
          'relaxation': 1.0
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 0.7, rotation: Vector3.zero()),
      ),
    ],
  ),

  EscapeTimeConfig(
    id: 'householder_nova',
    name: 'Householder Nova',
    shaderAsset: 'shaders/root_finding/householder_gpu.frag',
    defaultIterations: 80,
    defaultBailout: 8.0,
    defaultZoom: 0.7,
    category: 'Convergent & Root-Finding',
    extraParams: [
      FractalParameter(
        id: 'relaxation',
        label: (l10n) => 'Relaxation',
        type: FractalParamType.float,
        min: 0.1,
        max: 2.0,
        step: 0.05,
        defaultValue: 1.0,
      ),
    ],
    extraPresets: [
      catalogPreset(
        id: 'householder-nova-classic',
        moduleId: 'householder_nova',
        name: 'Classic',
        params: {
          'iterations': 80,
          'bailout': 8.0,
          'colorScheme': 0,
          'relaxation': 1.0
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 0.7, rotation: Vector3.zero()),
      ),
    ],
  ),
  EscapeTimeConfig(
    id: 'phoenix_julia',
    name: 'Phoenix Julia',
    shaderAsset: 'shaders/escape_time_family/core/phoenix_gpu.frag',
    defaultIterations: 180,
    extraParams: [
      FractalParameter(
        id: 'juliaCReal',
        label: (l10n) => l10n.paramJuliaCReal,
        type: FractalParamType.float,
        min: -1.5,
        max: 1.5,
        step: 0.01,
        defaultValue: -0.8,
      ),
      FractalParameter(
        id: 'juliaCImag',
        label: (l10n) => l10n.paramJuliaCImag,
        type: FractalParamType.float,
        min: -1.5,
        max: 1.5,
        step: 0.01,
        defaultValue: 0.156,
      ),
    ],
    setCustomTail: (shader, extra, transparency) {
      shader.setFloat(9, extra[0]); // uPhoenixCReal
      shader.setFloat(10, extra[1]); // uPhoenixCImag
      shader.setFloat(11, -0.5); // uPhoenixP (same as Phoenix's default)
      shader.setFloat(12, 2.0); // uPhoenixPower
      shader.setFloat(13, transparency); // uTransparentBg
    },
    extraPresets: [
      catalogPreset(
        id: 'phoenix-julia-classic',
        moduleId: 'phoenix_julia',
        name: 'Classic',
        params: {
          'iterations': 180,
          'bailout': 4.0,
          'colorScheme': 0,
          'juliaCReal': -0.8,
          'juliaCImag': 0.156
        },
        view: FractalViewState(
            pan: Vector2(0, 0), zoom: 1.0, rotation: Vector3.zero()),
      ),
    ],
  ),
];
