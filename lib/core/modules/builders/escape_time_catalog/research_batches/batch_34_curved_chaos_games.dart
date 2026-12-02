part of '../../escape_time_catalog.dart';

/// Curved Chaos Games: the chaos game (jump a fraction of the way toward a
/// random polygon vertex) played along geodesics of a surface of constant
/// curvature, drawn by one shared shader, `curved_chaos_game_gpu.frag`.
///
/// Slots after the transparency flag: 10 vertices, 11 jump, 12 curvature,
/// 13 spread, 14 globe view. The hyperbolic and spherical entries pin the
/// curvature; the curvature entry exposes it as a slider.
final List<EscapeTimeConfig> _batch34CurvedChaosGamesCatalog = [
  _curvedChaosEntry(
    id: 'curved_chaos_game_hyperbolic',
    name: 'Hyperbolic Chaos Game',
    curvature: -1,
    vertices: 5,
    jump: 0.44,
    spread: 2.4,
    zoom: 1.25,
  ),
  _curvedChaosEntry(
    id: 'curved_chaos_game_spherical',
    name: 'Spherical Chaos Game',
    curvature: 1,
    vertices: 4,
    jump: 0.6,
    spread: 1.3,
    zoom: 0.85,
    globe: true,
  ),
  _curvedChaosEntry(
    id: 'curved_chaos_game_curvature',
    name: 'Curvature Chaos Game',
    vertices: 6,
    jump: 0.6,
    spread: 1.4,
    zoom: 1.6,
  ),
];

/// [curvature] null exposes curvature as a slider from -1 (hyperbolic)
/// through 0 (flat) to +1 (spherical).
EscapeTimeConfig _curvedChaosEntry({
  required String id,
  required String name,
  required double vertices,
  required double jump,
  required double spread,
  required double zoom,
  double? curvature,
  bool globe = false,
}) =>
    EscapeTimeConfig(
      id: id,
      name: name,
      shaderAsset: 'shaders/ifs_and_geometric/curved_chaos_game_gpu.frag',
      defaultIterations: 40,
      defaultBailout: 4,
      defaultColorScheme: 0,
      defaultCenterX: 0,
      defaultCenterY: 0,
      defaultZoom: zoom,
      maxIterations: 96,
      category: 'IFS / Geometric Fractals',
      extraParams: [
        _floatParam(
          id: 'chaosVertices',
          label: 'Vertices',
          min: 3,
          max: 8,
          step: 1,
          defaultValue: vertices,
        ),
        _floatParam(
          id: 'chaosJump',
          label: 'Jump Ratio',
          min: 0.2,
          max: 0.8,
          step: 0.01,
          defaultValue: jump,
        ),
        _floatParam(
          id: 'chaosSpread',
          label: 'Polygon Spread',
          min: 0.2,
          max: 3.5,
          step: 0.01,
          defaultValue: spread,
        ),
        if (curvature == null)
          _floatParam(
            id: 'chaosCurvature',
            label: 'Curvature',
            min: -1,
            max: 1,
            step: 0.01,
            defaultValue: -0.6,
          ),
      ],
      setCustomTail: (shader, extra, transparency) {
        double at(int i, double fallback) =>
            i < extra.length ? extra[i] : fallback;
        shader.setFloat(
            EscapeTimeUniformSlots.transparentBackground, transparency);
        const start = EscapeTimeUniformSlots.extraStart;
        shader.setFloat(start, at(0, vertices));
        shader.setFloat(start + 1, at(1, jump));
        shader.setFloat(start + 2, curvature ?? at(3, -0.6));
        shader.setFloat(start + 3, at(2, spread));
        shader.setFloat(start + 4, globe ? 1 : 0);
      },
    );
