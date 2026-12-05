part of '../../escape_time_catalog.dart';

/// Fractal Art Gallery: self-similar and number-theoretic art motifs drawn by
/// one shared shader, `fractal_art_gallery_gpu.frag`.
///
/// Each entry pins a motif through the hidden variant slot (10) and exposes up
/// to three named shape controls in slots 11-13. Motif mathematics is
/// documented at the top of the shader; the definitions are standard
/// (Kali's abs-inversion map, Vogel's phyllotaxis model, Gielis'
/// superformula, Prouhet's digit-sum sequence, Hadamard's lacunary series).
final List<EscapeTimeConfig> _batch33FractalArtGalleryCatalog = [
  _artEntry(
    id: 'art_xor_munching_squares',
    name: 'XOR Munching Squares',
    variant: 0,
    iterations: 1,
    zoom: 0.5,
    controls: const [('artModulus', 'Modulus', 2, 64, 1, 7)],
  ),
  _artEntry(
    id: 'art_kaliset',
    name: 'Kaliset',
    variant: 1,
    iterations: 24,
    zoom: 0.55,
    controls: const [
      ('artKaliRe', 'Constant Real', 0.05, 1.5, 0.005, 0.55),
      ('artKaliIm', 'Constant Imag', 0.05, 1.5, 0.005, 0.45),
      ('artMirrors', 'Mirror Folds', 0, 16, 1, 0),
    ],
  ),
  _artEntry(
    id: 'art_kali_mandala',
    name: 'Kali Mandala',
    variant: 1,
    iterations: 28,
    zoom: 0.5,
    controls: const [
      ('artKaliRe', 'Constant Real', 0.05, 1.5, 0.005, 0.78),
      ('artKaliIm', 'Constant Imag', 0.05, 1.5, 0.005, 0.62),
      ('artMirrors', 'Mirror Folds', 0, 16, 1, 8),
    ],
  ),
  _artEntry(
    id: 'art_vogel_phyllotaxis',
    name: 'Vogel Phyllotaxis',
    variant: 2,
    iterations: 1,
    zoom: 1.0,
    controls: const [
      ('artDivergence', 'Divergence Angle', 120, 160, 0.001, 137.508),
      ('artSeeds', 'Seeds', 50, 3000, 1, 1200),
      ('artSeedSize', 'Seed Size', 0.1, 1, 0.01, 0.95),
    ],
  ),
  _artEntry(
    id: 'art_phyllotaxis_spokes',
    name: 'Rational Phyllotaxis Spokes',
    variant: 2,
    iterations: 1,
    zoom: 1.0,
    controls: const [
      // 360 * 8 / 21 degrees: a rational turn collapses the spiral into 21 rays.
      ('artDivergence', 'Divergence Angle', 120, 160, 0.001, 137.143),
      ('artSeeds', 'Seeds', 50, 3000, 1, 1500),
      ('artSeedSize', 'Seed Size', 0.1, 1, 0.01, 0.8),
    ],
  ),
  _artEntry(
    id: 'art_superformula_bloom',
    name: 'Superformula Bloom',
    variant: 3,
    iterations: 12,
    zoom: 1.0,
    controls: const [
      ('artSymmetry', 'Symmetry m', 1, 24, 1, 7),
      ('artN1', 'Exponent n1', 0.1, 20, 0.05, 0.9),
      ('artN2', 'Exponent n2', 0.1, 20, 0.05, 1.6),
    ],
  ),
  _artEntry(
    id: 'art_doyle_spiral_packing',
    name: 'Doyle Spiral Packing',
    variant: 4,
    iterations: 1,
    zoom: 0.7,
    controls: const [
      ('artArmsA', 'Spiral Arms A', 1, 30, 1, 8),
      ('artArmsB', 'Spiral Arms B', 0, 30, 1, 5),
      ('artDiscSize', 'Disc Size', 0.2, 1, 0.01, 0.97),
    ],
  ),
  _artEntry(
    id: 'art_recursive_star_rosette',
    name: 'Recursive Star Rosette',
    variant: 5,
    iterations: 6,
    zoom: 0.4,
    controls: const [
      ('artStarPoints', 'Star Points', 5, 16, 1, 8),
      ('artInnerScale', 'Inner Scale', 0.2, 0.6, 0.01, 0.42),
      ('artTipScale', 'Tip Scale', 0.1, 0.5, 0.01, 0.3),
    ],
  ),
  _artEntry(
    id: 'art_thue_morse_quilt',
    name: 'Thue-Morse Quilt',
    variant: 6,
    iterations: 1,
    zoom: 0.12,
    controls: const [
      ('artModulus', 'Modulus', 2, 9, 1, 2),
      ('artBase', 'Digit Base', 2, 7, 1, 2),
    ],
  ),
  _artEntry(
    id: 'art_prouhet_ternary_quilt',
    name: 'Prouhet Ternary Quilt',
    variant: 6,
    iterations: 1,
    zoom: 0.12,
    controls: const [
      ('artModulus', 'Modulus', 2, 9, 1, 3),
      ('artBase', 'Digit Base', 2, 7, 1, 3),
    ],
  ),
  _artEntry(
    id: 'art_t_square',
    name: 'T-Square Fractal',
    variant: 7,
    iterations: 9,
    zoom: 0.38,
    controls: const [('artRatio', 'Child Ratio', 0.3, 0.6, 0.01, 0.5)],
  ),
  _artEntry(
    id: 'art_lacunary_boundary',
    name: 'Lacunary Natural Boundary',
    variant: 8,
    iterations: 18,
    zoom: 0.42,
    controls: const [
      ('artDecay', 'Coefficient Decay', 0.2, 1, 0.01, 0.9),
      ('artGap', 'Exponent Base', 2, 4, 1, 2),
    ],
  ),
  _artEntry(
    id: 'art_recursive_ring_circles',
    name: 'Recursive Ring Circles',
    variant: 9,
    iterations: 7,
    zoom: 0.47,
    controls: const [
      ('artRingCount', 'Ring Count', 3, 12, 1, 6),
      ('artTwist', 'Twist', -1, 1, 0.01, 0),
    ],
  ),
  _artEntry(
    id: 'art_twisted_ring_circles',
    name: 'Twisted Ring Circles',
    variant: 9,
    iterations: 8,
    zoom: 0.47,
    controls: const [
      ('artRingCount', 'Ring Count', 3, 12, 1, 7),
      ('artTwist', 'Twist', -1, 1, 0.01, 0.5),
    ],
  ),
  _artEntry(
    id: 'art_droste_spiral',
    name: 'Droste Spiral',
    variant: 10,
    iterations: 1,
    zoom: 0.35,
    controls: const [('artDrosteScale', 'Droste Scale', 1.5, 16, 0.05, 4)],
  ),
  _artEntry(
    id: 'art_polygon_whirl_square',
    name: 'Polygon Whirl (Square)',
    variant: 11,
    iterations: 60,
    zoom: 0.45,
    controls: const [
      ('artSides', 'Sides', 3, 12, 1, 4),
      ('artStep', 'Edge Fraction', 0.01, 0.5, 0.005, 0.08),
    ],
  ),
  _artEntry(
    id: 'art_polygon_whirl_pentagon',
    name: 'Polygon Whirl (Pentagon)',
    variant: 11,
    iterations: 60,
    zoom: 0.45,
    controls: const [
      ('artSides', 'Sides', 3, 12, 1, 5),
      ('artStep', 'Edge Fraction', 0.01, 0.5, 0.005, 0.12),
    ],
  ),
  _artEntry(
    id: 'art_pappus_chain',
    name: 'Pappus Chain',
    variant: 12,
    iterations: 60,
    zoom: 0.85,
    controls: const [('artArbelosRatio', 'AC / AB', 0.1, 0.9, 0.01, 0.62)],
  ),
  _artEntry(
    id: 'art_mondrian_subdivision',
    name: 'Mondrian Subdivision',
    variant: 13,
    iterations: 9,
    zoom: 0.9,
    controls: const [
      ('artStopChance', 'Stop Chance', 0, 0.6, 0.01, 0.3),
      ('artSeed', 'Seed', 0, 99, 1, 7),
    ],
  ),
  _artEntry(
    id: 'art_zone_plate_moire',
    name: 'Zone Plate Moire',
    variant: 14,
    iterations: 1,
    zoom: 0.5,
    controls: const [
      ('artLattice', 'Lattice Density', 50, 1200, 1, 400),
      ('artChirp', 'Chirp Period', 8, 2000, 1, 160),
    ],
  ),
  // Batch 5: stitching, number theory, recursion and hyperbolic geometry.
  _artEntry(
    id: 'art_hitomezashi_stitching',
    name: 'Hitomezashi Stitching',
    variant: 15,
    iterations: 1,
    zoom: 0.5,
    controls: const [
      ('artThueMorse', 'Thue-Morse Rows', 0, 1, 1, 0),
      // 1 / phi^2: the Sturmian word of this slope is the Fibonacci word.
      ('artSlope', 'Sturmian Slope', 0.05, 0.95, 0.001, 0.382),
      ('artCells', 'Cells per Unit', 8, 400, 1, 24),
    ],
  ),
  _artEntry(
    id: 'art_ford_circles',
    name: 'Ford Circles',
    variant: 16,
    iterations: 40,
    zoom: 1.4,
    controls: const [
      ('artCayleyDisc', 'Disc View', 0, 1, 1, 0),
      ('artColourCycle', 'Colour Cycle', 2, 64, 1, 12),
    ],
  ),
  _artEntry(
    id: 'art_ford_circles_disc',
    name: 'Ford Circles (Cayley Disc)',
    variant: 16,
    iterations: 48,
    zoom: 0.48,
    controls: const [
      ('artCayleyDisc', 'Disc View', 0, 1, 1, 1),
      ('artColourCycle', 'Colour Cycle', 2, 64, 1, 9),
    ],
  ),
  _artEntry(
    id: 'art_h_tree',
    name: 'H-Tree',
    variant: 17,
    iterations: 12,
    zoom: 0.5,
    controls: const [
      ('artRatio', 'Branch Ratio', 0.5, 0.8, 0.001, 0.7071),
      ('artThickness', 'Bar Thickness', 0.01, 0.3, 0.005, 0.06),
    ],
  ),
  _artEntry(
    id: 'art_fractal_spirograph',
    name: 'Fractal Spirograph',
    variant: 18,
    iterations: 1,
    zoom: 0.5,
    controls: const [
      ('artSpeed', 'Speed Factor', -8, 8, 1, -3),
      ('artRadiusRatio', 'Radius Ratio', 0.2, 0.75, 0.01, 0.5),
      ('artCircles', 'Circles', 2, 6, 1, 4),
    ],
  ),
  _artEntry(
    id: 'art_hyperbolic_tiling',
    name: 'Hyperbolic Tiling',
    variant: 19,
    iterations: 40,
    zoom: 0.5,
    controls: const [
      ('artPolygonSides', 'Polygon Sides p', 3, 12, 1, 7),
      ('artVertexDegree', 'Polygons per Vertex q', 3, 12, 1, 3),
    ],
  ),
  _artEntry(
    id: 'art_modular_times_table',
    name: 'Modular Times Table',
    variant: 20,
    iterations: 1,
    zoom: 0.5,
    controls: const [
      ('artMultiplier', 'Multiplier', 2, 100, 0.01, 2),
      ('artPoints', 'Points', 10, 480, 1, 200),
    ],
  ),
];

EscapeTimeConfig _artEntry({
  required String id,
  required String name,
  required int variant,
  required double iterations,
  required double zoom,
  required List<(String, String, double, double, double, double)> controls,
}) {
  assert(controls.length <= 3, 'The gallery shader has three control slots.');
  return EscapeTimeConfig(
    id: id,
    name: name,
    shaderAsset:
        'shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag',
    defaultIterations: iterations,
    defaultColorScheme: 1,
    defaultCenterX: 0,
    defaultCenterY: 0,
    defaultZoom: zoom,
    maxIterations: 64,
    category: 'Fractal Art',
    extraParams: [
      for (final (paramId, label, min, max, step, value) in controls)
        _floatParam(
          id: paramId,
          label: label,
          min: min,
          max: max,
          step: step,
          defaultValue: value,
        ),
    ],
    setCustomTail: (shader, extra, transparency) {
      shader.setFloat(
          EscapeTimeUniformSlots.transparentBackground, transparency);
      shader.setFloat(EscapeTimeUniformSlots.extraStart, variant.toDouble());
      for (var i = 0; i < 3; i++) {
        shader.setFloat(
          EscapeTimeUniformSlots.extraStart + 1 + i,
          i < extra.length ? extra[i] : 0,
        );
      }
    },
  );
}
