/// Cosine palette indices that passed both calmness checks in #577.
/// Schemes 18 and 32 passed the opening-frame check but had too many hue bins.
const calmQuickPaletteIndices = <int>[3, 5, 7, 19, 31, 33, 34, 41];

/// Core Mandelbrot, Julia and Phoenix family assets verified to use the same
/// cosine palette. A 64-option parameter alone does not identify that formula.
const calmQuickPaletteShaderAssets = <String>{
  'shaders/legacy/escape_time/mandel_step_smooth.frag',
  'shaders/legacy/escape_time/mandel_step_escape.frag',
  'shaders/legacy/escape_time/mandelbrot_et.frag',
  'shaders/escape_time_family/core/julia_gpu.frag',
  'shaders/escape_time_family/core/mandel_julia_dual_gpu.frag',
  'shaders/escape_time_family/core/phoenix_gpu.frag',
};
