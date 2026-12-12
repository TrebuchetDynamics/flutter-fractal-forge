// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get moduleMilnorBrieskorn => 'Milnor — Brieskorn Orbit (Inspired)';

  @override
  String get milnorGpuOnly =>
      'This inspired orbit requires the shader renderer. CPU viewing is not supported; no substitute image is shown.';

  @override
  String get appTitle => 'Fractal Forge';

  @override
  String get tabExplore => 'Explore';

  @override
  String get gaussianWalk => 'Walk';

  @override
  String get gaussianZoomIn => 'Zoom in';

  @override
  String get gaussianZoomOut => 'Zoom out';

  @override
  String get gaussianMapOnly =>
      'Exact bounded map — walking and component search are not available yet.';

  @override
  String gaussianDomain(int bound) {
    return 'Computed domain B=$bound: −B ≤ a,b ≤ B; outside is uncomputed';
  }

  @override
  String get gaussianComputing => 'Computing exact primes…';

  @override
  String gaussianReady(int count) {
    return 'Ready: $count exact primes';
  }

  @override
  String get gaussianError => 'Computation failed. Retry or reduce the domain.';

  @override
  String get gaussianBound => 'Domain half-width B (1–128)';

  @override
  String get gaussianInvalidBound => 'Enter an integer from 1 to 128.';

  @override
  String get gaussianCoordinates => 'Enter integer coordinates a and b.';

  @override
  String get gaussianSelect => 'Select candidate';

  @override
  String get gaussianSetStart => 'Set start';

  @override
  String get gaussianStepLimit => 'Maximum squared step';

  @override
  String get gaussianPlay => 'Play radius growth';

  @override
  String get gaussianPause => 'Pause radius growth';

  @override
  String get gaussianStep => 'Step to candidate';

  @override
  String get gaussianUndo => 'Undo step';

  @override
  String get gaussianResetPath => 'Reset path';

  @override
  String get gaussianBoundaryUnknown => ' · boundary may continue';

  @override
  String get gaussianBoundaryContained => ' · no boundary contact found';

  @override
  String gaussianPathState(int steps, int size, String truncated) {
    return 'Path: $steps steps · component: $size primes$truncated';
  }

  @override
  String gaussianRoot(int a, int b, int steps) {
    return 'Start: ($a, $b) · $steps steps';
  }

  @override
  String gaussianCandidate(int a, int b, int norm, String state) {
    return 'Candidate: ($a, $b) · norm $norm · $state';
  }

  @override
  String get gaussianPrime => 'Gaussian prime';

  @override
  String get gaussianComposite => 'not a Gaussian prime';

  @override
  String get gaussianUncomputed => 'uncomputed — outside domain';

  @override
  String get gaussianUnavailable =>
      'Effects, compare and Fourier are available only in Explore mode.';

  @override
  String get gaussianAbout => 'About the math';

  @override
  String get gaussianMath =>
      'Off-axis a+bi is prime when a²+b² is an ordinary prime. On an axis, the absolute coordinate must be prime and 3 modulo 4. Origin and units are excluded. This finite map cannot certify an infinite moat theorem.';

  @override
  String get quaternionBack => 'Back to Gaussian map';

  @override
  String get quaternionTitle => 'Prime-norm quaternion slice';

  @override
  String quaternionDisclosure(int slice) {
    return 'Integer points (a,b,c,d), −6 ≤ a,b,c ≤ 6 · d = $slice · N(q)=a²+b²+c²+d² is ordinary prime; fixed-d slice only.';
  }

  @override
  String quaternionSelected(int a, int b, int c, int d, int norm) {
    return 'Selected ($a, $b, $c, $d) · norm $norm';
  }

  @override
  String quaternionWalkState(int steps, int size, int slice, String boundary) {
    return 'Walk: $steps steps · component $size · fixed d=$slice only · $boundary';
  }

  @override
  String get quaternionBoundaryMayContinue => 'boundary may continue';

  @override
  String get quaternionBoundaryContained => 'boundary contained';

  @override
  String quaternionStepLimit(int limit) {
    return 'Squared step limit: $limit';
  }

  @override
  String get quaternionStep => 'Step';

  @override
  String get quaternionUndo => 'Undo step';

  @override
  String get quaternionResetPath => 'Reset path';

  @override
  String get quaternionCapture => 'Capture PNG';

  @override
  String get quaternionCaptureRequires3d =>
      'Switch to 3D view to capture a plot PNG.';

  @override
  String get quaternionCaptured => 'Captured fixed-d view as PNG';

  @override
  String get quaternionDecreaseSlice => 'Decrease fixed d';

  @override
  String get quaternionIncreaseSlice => 'Increase fixed d';

  @override
  String get quaternionCoordinateList => 'Coordinate list';

  @override
  String get quaternionView3d => '3D view';

  @override
  String get quaternionResetView => 'Reset view';

  @override
  String get quaternionNormLegend =>
      'Norm legend: ordinary prime norms are shown · camera rotation changes projection, not membership';

  @override
  String get quaternionPointsSemantic =>
      'Prime-norm quaternion points; use arrow keys to rotate and Coordinate list to select overlapping points';

  @override
  String get quaternionListSemantic =>
      'Prime-norm quaternion coordinates; activate a row to preview a point';

  @override
  String get tabFavorites => 'Favorites';

  @override
  String get tabSettings => 'Settings';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get catalogTitle => 'Fractal Catalog';

  @override
  String get semanticExploreCatalog => 'Explore catalog';

  @override
  String get viewerBackToCatalog => 'Back to catalog';

  @override
  String get viewerAddToFavorites => 'Add to favorites';

  @override
  String get viewerRemoveFromFavorites => 'Remove from favorites';

  @override
  String get autoExploreSaveView => 'Save this view';

  @override
  String get viewerAddedToFavorites => 'Added to favorites';

  @override
  String get viewerRemovedFromFavorites => 'Removed from favorites';

  @override
  String get catalogFavoriteSaveFailed =>
      'Couldn’t save the favorite change. Try again.';

  @override
  String get catalogStartHere => 'Start here';

  @override
  String get catalogRecent => 'Recent';

  @override
  String get catalogAllDimensions => 'All dimensions';

  @override
  String catalogDimensionFilterLabel(String value) {
    return 'Dimension filter: $value';
  }

  @override
  String get catalogDimensionFilterHint => 'Opens a menu';

  @override
  String get catalogSearchByNameFormulaOrFamily =>
      'Search by name, formula or family';

  @override
  String get catalogNameFormulaOrFamily => 'Name, formula or family';

  @override
  String get catalogSearchHint => 'Search fractals';

  @override
  String get catalogFavoritesEmpty =>
      'No favorites yet. Tap the star on a fractal to keep it here.';

  @override
  String get catalogRecentEmpty =>
      'Nothing opened yet. Fractals you open appear here.';

  @override
  String get catalogGoToExplore => 'Go to Explore';

  @override
  String get catalogSearchEmpty => 'No fractals match your search.';

  @override
  String get catalogSearchSuggestion =>
      'Try a family name such as Julia or Lyapunov.';

  @override
  String get catalogApproximatePreview =>
      'Approximate preview; reduced quality';

  @override
  String get catalogApproximatePreviewShort => 'Approximate preview';

  @override
  String get catalogMathDetails => 'Formula and limits';

  @override
  String get actionClearSearch => 'Clear search';

  @override
  String get catalogClearFilters => 'Clear all';

  @override
  String catalogResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get viewerTitle => 'Fractal Viewer';

  @override
  String get semanticFractalCanvas => 'Interactive fractal canvas';

  @override
  String get controlsTitle => 'Controls';

  @override
  String get presetsTitle => 'Presets';

  @override
  String get batchExportTitle => 'Batch Export';

  @override
  String get batchExportAllPresets => 'Export all presets';

  @override
  String get batchExportPreparing => 'Preparing…';

  @override
  String get batchExportCancelling => 'Cancelling…';

  @override
  String get batchExportCancelled => 'Cancelled';

  @override
  String get batchExportDone => 'Done';

  @override
  String batchExportPartial(int exported, int total) {
    return '$exported of $total exported';
  }

  @override
  String batchExportGalleryCopyFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count images not copied to the gallery (saved in the app folder only).',
      one:
          '$count image not copied to the gallery (saved in the app folder only).',
    );
    return '$_temp0';
  }

  @override
  String get batchExportNoPresets => 'No presets to export.';

  @override
  String get batchExportSavedTo => 'Saved to:';

  @override
  String get batchExportContactSheet => 'Contact sheet';

  @override
  String get batchExportCancel => 'Cancel';

  @override
  String get actionClose => 'Close';

  @override
  String get actionDismiss => 'Dismiss';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionApply => 'Apply';

  @override
  String get builtInPresets => 'Built-in';

  @override
  String get userPresets => 'Your Presets';

  @override
  String get loadingPresets => 'Loading presets…';

  @override
  String get noUserPresets => 'No saved presets yet.';

  @override
  String get presetsLoadFailed => 'Couldn’t load presets.';

  @override
  String get savePreset => 'Save Preset';

  @override
  String get presetNameHint => 'Preset name';

  @override
  String get presetSaved => 'Preset saved';

  @override
  String get presetNameRequired => 'Enter a preset name.';

  @override
  String presetSaveFailed(Object error) {
    return 'Couldn’t save preset: $error';
  }

  @override
  String get sectionActions => 'Actions';

  @override
  String get sectionParameters => 'Parameters';

  @override
  String get sectionGlow => 'Glow';

  @override
  String get glowEnable => 'Enable';

  @override
  String get glowStrength => 'Strength';

  @override
  String get glowSoftness => 'Softness';

  @override
  String get resetView => 'Reset View';

  @override
  String get resetParams => 'Reset Params';

  @override
  String get randomize => 'Randomize';

  @override
  String get kaleidoscopeEnable => 'Enable';

  @override
  String get kaleidoscopeSectors => 'Sectors';

  @override
  String get kaleidoscopeRotation => 'Rotate';

  @override
  String get kaleidoscopeMirror => 'Mirror';

  @override
  String get kaleidoscopeMirrorAlternate => 'Alternate';

  @override
  String get kaleidoscopeMirrorDouble => 'Double';

  @override
  String get kaleidoscopeMirrorTriple => 'Triple';

  @override
  String get kaleidoscopeMirrorNone => 'None';

  @override
  String get exportTitle => 'Export';

  @override
  String get exportQuickPresets => 'Quick Presets';

  @override
  String get exportPresetSocial => 'Social';

  @override
  String get exportPresetHighQuality => 'High Quality';

  @override
  String get exportPresetWeb => 'Web';

  @override
  String get exportPresetTransparent => 'Transparent';

  @override
  String get exportFormat => 'Format';

  @override
  String get exportFormatHintPng =>
      'Lossless quality, supports transparency. Best for editing.';

  @override
  String get exportFormatHintJpg =>
      'Smaller file size, great for sharing. No transparency.';

  @override
  String get exportFormatHintWebp =>
      'WebP is not encoded yet; exports use PNG fallback.';

  @override
  String get exportResolution => 'Resolution';

  @override
  String get exportWidth => 'Width';

  @override
  String get exportHeight => 'Height';

  @override
  String get exportQuality => 'Quality';

  @override
  String get exportAdvancedOptions => 'Advanced Options';

  @override
  String get exportTransparentBg => 'Transparent Background';

  @override
  String get exportTransparentBgHint => 'Remove the background for overlay use';

  @override
  String get exportEmbedMetadata => 'Embed Metadata';

  @override
  String get exportEmbedMetadataHint =>
      'Include fractal parameters in the image file';

  @override
  String get exportWatermark => 'Watermark';

  @override
  String get exportWatermarkHint =>
      'Add a small @FractalForge tag in the corner';

  @override
  String get exportQuoteOverlay => 'Quote overlay';

  @override
  String get exportQuoteOverlayHint =>
      'Text exports with each glyph pixel inverted against the fractal.';

  @override
  String get exportQuoteOverlayPlaceholder =>
      'Type a quote to place in the center';

  @override
  String get textOverlayTitle => 'Text overlay';

  @override
  String get textOverlaySubtitle =>
      'Add a short caption over the rendered image.';

  @override
  String get tooltipTextOverlayOn => 'Text overlay on. Long press to edit.';

  @override
  String get tooltipTextOverlayOff => 'Text overlay off. Tap to add text.';

  @override
  String get exportScreenResolution => 'Screen size';

  @override
  String get exportSummary => 'Export Summary';

  @override
  String get exportNow => 'Export Now';

  @override
  String get exportPng => 'PNG';

  @override
  String get exportTransparentPng => 'Transparent PNG';

  @override
  String exportFailed(Object error) {
    return 'Export failed: $error';
  }

  @override
  String get exportSaved => 'Export saved';

  @override
  String get exportSavedAppFolderOnly => 'Saved in the app folder only.';

  @override
  String get exportSavedAppFolderOnlyShareFailed =>
      'Saved in the app folder only. Sharing did not open.';

  @override
  String get exporting => 'Exporting...';

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionOpenSettings => 'Open settings';

  @override
  String get share => 'Share';

  @override
  String get loadingShaders => 'Loading shaders...';

  @override
  String get moduleMandelbrot => 'Mandelbrot';

  @override
  String get moduleJulia => 'Julia';

  @override
  String get moduleFibonacciComplexJulia => 'Fibonacci prime-degree Julia';

  @override
  String get fibonacciComplexLegend =>
      'H_c(z,w) = (zw+c,z), fixed c; initial (z,w) = (p,p). C² has four real coordinates; this 2D initial slice is not invariant. After k updates the first coordinate has degree F(k+2). Gold: escape at a prime degree (k=1: 2; k=2: 3; k=3: 5; k=5: 13). Blue: other escape steps. Dark: not escaped within N, not proven bounded. Magenta: numerically unresolved, always opaque. Both moduli must exceed R=max(2+|c|, bailout); floating comparisons are not proofs. Prime index is insufficient: F19 = 4181 = 37 × 113. Prime accents are always on; these fixed discrete bands do not use quadratic smoothing.';

  @override
  String get fibonacciComplexCpuTransparencyUnavailable =>
      'Transparent Fibonacci PNG requires a working GPU renderer. CPU output is RGB only. Choose an opaque export or switch to GPU.';

  @override
  String get moduleBurningShip => 'Burning Ship';

  @override
  String get modulePhoenix => 'Phoenix';

  @override
  String get moduleMandelbulb => 'Mandelbulb';

  @override
  String get numberWalls => 'Number Walls';

  @override
  String get numberWallSource => 'Sequence';

  @override
  String get numberWallPrime => 'Prime modulus';

  @override
  String get numberWallColumns => 'Columns';

  @override
  String get numberWallRows => 'Rows';

  @override
  String get numberWallOrigin => 'Column origin';

  @override
  String get numberWallColorMode => 'Cell coloring';

  @override
  String get numberWallWindows => 'Binary windows';

  @override
  String get numberWallPrimeHint =>
      'Enter decimal digits, then apply to verify primality.';

  @override
  String get numberWallApplyPrime => 'Apply verified prime';

  @override
  String get numberWallCheckingPrime => 'Checking exact primality…';

  @override
  String get numberWallPrimeApplied => 'Verified prime applied.';

  @override
  String get numberWallPrimeUnverified =>
      'Not verified; previous value retained.';

  @override
  String get numberWallPrimeInvalid =>
      'Invalid prime; previous value retained.';

  @override
  String get numberWallVerifying => 'Verifying modulus…';

  @override
  String get numberWallComputing => 'Computing exact finite-field wall…';

  @override
  String get numberWallVerificationFailed =>
      'Number Wall settings could not be verified.';

  @override
  String get numberWallRetainedUnverified =>
      'Modulus unverified; previous exact wall retained.';

  @override
  String get numberWallRetainedInvalid =>
      'Invalid prime modulus; previous exact wall retained.';

  @override
  String get numberWallRetainedOrigin =>
      'Column origin is too small; previous wall retained.';

  @override
  String get numberWallCancelled => 'Check cancelled; previous wall retained.';

  @override
  String get numberWallContinue => 'Continue checking';

  @override
  String get numberWallExactCanvas => 'Exact integer field · Canvas display';

  @override
  String get numberWallExactSampler => 'Exact integer field · GPU display';

  @override
  String get numberWallGpuUnavailable =>
      'GPU display unavailable; choose Auto or CPU.';

  @override
  String numberWallCell(
    Object row,
    Object column,
    Object prime,
    Object residue,
    Object divisibility,
  ) {
    return 'Cell m=$row, n=$column, p=$prime, residue=$residue. $divisibility';
  }

  @override
  String get numberWallDivisible => 'Divisible by p';

  @override
  String get numberWallNonzero => 'Not divisible by p';

  @override
  String get numberWallForeground => 'Nonzero colour';

  @override
  String get numberWallZero => 'Zero colour';

  @override
  String get numberWallBackground => 'Background colour';

  @override
  String get numberWallGrid => 'Grid lines';

  @override
  String get numberWallRandomizeModulus =>
      'Randomize modulus (verified quick picks only)';

  @override
  String get numberWallSeed => 'Random seed';

  @override
  String get numberWallUndo => 'Undo randomization';

  @override
  String get numberWallReplay => 'Replay seed';

  @override
  String get numberWallColorHex => 'RGB hex (RRGGBB)';

  @override
  String get numberWallUnsupportedTools =>
      'Exact static wall: animation, looper and visual effects are unavailable.';

  @override
  String get numberWallResidues => 'Residues';

  @override
  String get numberWallSignedPagoda => 'Signed Pagoda';

  @override
  String get numberWallRook => 'Rook';

  @override
  String get numberWallThueMorse => 'Thue–Morse';

  @override
  String get numberWallRudinShapiro => 'Rudin–Shapiro';

  @override
  String get numberWallFibonacci => 'Fibonacci';

  @override
  String get numberWallSquares => 'Squares';

  @override
  String get dimension2d => '2D';

  @override
  String get dimension3d => '3D';

  @override
  String get dimensionKaleidoscope => 'Kaleidoscope';

  @override
  String get paramIterations => 'Iterations';

  @override
  String get moduleFeedbackLoop => 'Feedback Loop';

  @override
  String get feedbackRotation => 'Rotation per frame (°)';

  @override
  String get feedbackScale => 'Scale per frame';

  @override
  String get feedbackOffsetX => 'Horizontal offset (fraction of width)';

  @override
  String get feedbackOffsetY => 'Vertical offset (fraction of height)';

  @override
  String get feedbackHue => 'Hue shift per frame (°)';

  @override
  String get feedbackDecay => 'Decay per frame';

  @override
  String get feedbackSeed => 'Seed shape';

  @override
  String get feedbackDot => 'Dot';

  @override
  String get feedbackRing => 'Ring';

  @override
  String get feedbackLine => 'Line';

  @override
  String get feedbackTunnel => 'Tunnel';

  @override
  String get feedbackBloom => 'Bloom';

  @override
  String get feedbackStep => 'Step';

  @override
  String get feedbackReset => 'Reset feedback';

  @override
  String feedbackFrame(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Frame $countString';
  }

  @override
  String feedbackSettings(
    double rotation,
    double scale,
    double decay,
    double offsetX,
    double offsetY,
    int hue,
    String seed,
  ) {
    final intl.NumberFormat rotationNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String rotationString = rotationNumberFormat.format(rotation);
    final intl.NumberFormat scaleNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scaleString = scaleNumberFormat.format(scale);
    final intl.NumberFormat decayNumberFormat =
        intl.NumberFormat.percentPattern(localeName);
    final String decayString = decayNumberFormat.format(decay);
    final intl.NumberFormat offsetXNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String offsetXString = offsetXNumberFormat.format(offsetX);
    final intl.NumberFormat offsetYNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String offsetYString = offsetYNumberFormat.format(offsetY);
    final intl.NumberFormat hueNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String hueString = hueNumberFormat.format(hue);

    return 'Rotate $rotationString°, scale $scaleString, decay $decayString, offset $offsetXString horizontal and $offsetYString vertical, hue shift $hueString°, seed $seed';
  }

  @override
  String get feedbackReducedMotion =>
      'Reduced motion is on. Use Step to advance one frame.';

  @override
  String get feedbackRenderFailed =>
      'Could not draw the feedback frame. Reset feedback and try Step.';

  @override
  String get langtonAntRule => 'Turn rule (L/R)';

  @override
  String get langtonAntInvalidRule => 'Enter 2–20 letters, using only L or R.';

  @override
  String get langtonAntComputing => 'Computing ant grid…';

  @override
  String langtonAntBoundary(int steps) {
    return 'Stopped at step $steps: grid boundary reached.';
  }

  @override
  String langtonAntCurrentStep(int steps) {
    return 'Current step: $steps';
  }

  @override
  String get paramSteps => 'Steps';

  @override
  String get paramBailout => 'Bailout';

  @override
  String get paramPower => 'Power';

  @override
  String get paramColorScheme => 'Color Scheme';

  @override
  String get paramFractalType => 'Fractal Type';

  @override
  String get paramJuliaCReal => 'Julia C (Real)';

  @override
  String get paramJuliaCImag => 'Julia C (Imag)';

  @override
  String get paramPhoenixCReal => 'Phoenix C (Real)';

  @override
  String get paramPhoenixCImag => 'Phoenix C (Imag)';

  @override
  String get paramPhoenixP => 'Phoenix P (Memory)';

  @override
  String get paramOpacity => 'Opacity';

  @override
  String get paramLockOverlay => 'Lock Overlay';

  @override
  String get paramTransparentBg => 'Transparent Background';

  @override
  String get fractalSection2d => '2D';

  @override
  String get fractalSection3d => '3D';

  @override
  String get colorSculptural => 'Sculptural';

  @override
  String get colorFire => 'Fire';

  @override
  String get colorOcean => 'Ocean';

  @override
  String get colorPsychedelic => 'Psychedelic';

  @override
  String get colorGrayscale => 'Grayscale';

  @override
  String get colorPhoenix => 'Phoenix';

  @override
  String get fractalTypeMandelbulb => 'Mandelbulb';

  @override
  String get fractalTypeMandelbox => 'Mandelbox';

  @override
  String get fractalTypeJulia => 'Julia';

  @override
  String get fractalTypeSierpinski => 'Sierpinski';

  @override
  String get tooltipOpenControls => 'Controls';

  @override
  String get tooltipOpenPresets => 'Presets';

  @override
  String get tooltipExport => 'Export';

  @override
  String get viewerActionsMenu => 'Viewer actions';

  @override
  String get tooltipWallpaper => 'Set as Wallpaper';

  @override
  String get tooltipResetViewWithParams =>
      'Reset View. Long press for Reset Params';

  @override
  String get tooltipIncreaseIterationsWithDecrease =>
      'Iterations +. Long press for −';

  @override
  String get tooltipColorSchemeWithPalette =>
      'Color Scheme. Long press for palette';

  @override
  String get tooltipRandomizePaletteWithSettings =>
      'Randomize palette. Long press for palette settings';

  @override
  String get tooltipQuickSaveWithOptions =>
      'Save image. Long press for save and share options';

  @override
  String get tooltipKaleidoscopeOn => 'Kaleidoscope on';

  @override
  String get tooltipKaleidoscopeOff => 'Kaleidoscope off';

  @override
  String get tooltipCameraLooper => 'Camera looper';

  @override
  String get tooltipPlayLooper => 'Play camera loop';

  @override
  String get tooltipPauseLooper => 'Pause camera loop';

  @override
  String get tooltipFourierOn => 'Fourier view on';

  @override
  String get tooltipFourierOff => 'Fourier view off';

  @override
  String get fourierOptionsDescription =>
      'View the current fractal in spatial and frequency domains.';

  @override
  String get fourierSettingsTitle => 'Fourier view';

  @override
  String get fourierDisplay => 'Display';

  @override
  String get fourierSplit => 'Split';

  @override
  String get fourierSpectrum => 'Spectrum';

  @override
  String get fourierResolution => 'Resolution';

  @override
  String get fourierResolutionAuto => 'Auto';

  @override
  String get fourierWindowHann => 'Window rendered image (Hann)';

  @override
  String get fourierRemoveDc => 'Remove average level (DC)';

  @override
  String get fourierOpenLab => 'Open Fractal Uncertainty Lab';

  @override
  String get fourierSpatialUnitsNote =>
      'Spatial frequencies are cycles per viewport, not Hertz.';

  @override
  String get fourierFiniteDisclaimer =>
      'Finite numerical experiment—not a mathematical proof.';

  @override
  String get fourierUnavailable => 'Fourier analysis unavailable';

  @override
  String get fourierUpdatingSpectrum => 'Updating spectrum…';

  @override
  String get fourierFrameUnavailable => 'Spectrum unavailable for this frame';

  @override
  String get fourierFrameUnavailableRetained =>
      'Spectrum unavailable for the current frame. Showing the last available result.';

  @override
  String get fourierSpectrumSemantic => 'Fourier spectrum';

  @override
  String get fourierLowPower => 'low-frequency power';

  @override
  String get fourierMidPower => 'mid-frequency power';

  @override
  String get fourierHighPower => 'high-frequency power';

  @override
  String get fourierDominantVariation => 'Dominant Fourier-energy axis';

  @override
  String get fourierNoStrongDirectionalAxis =>
      'No strong directional axis detected';

  @override
  String get fourierOrientationHorizontal => 'horizontal';

  @override
  String get fourierOrientationVertical => 'vertical';

  @override
  String get fourierOrientationDiagonal => 'diagonal';

  @override
  String get fourierDegrees => 'degrees';

  @override
  String get fourierAt => 'at';

  @override
  String get fourierPercent => 'percent';

  @override
  String get fourierEntropy => 'spectral entropy';

  @override
  String get fourierFlatness => 'spectral flatness';

  @override
  String get fourierAnisotropy => 'anisotropy';

  @override
  String get fourierFlux => 'spectral flux';

  @override
  String get fourierViewportAnalysis =>
      'Finite numerical base-field analysis of the current viewport.';

  @override
  String get fourierBaseFieldNote =>
      'Analysis replays the visible renderer\'s effective base field. Fluid, morph, celebration, and interface overlays are excluded.';

  @override
  String get compareDivider => 'Comparison divider';

  @override
  String get fourierSpatialPane => 'Rendered spatial base field';

  @override
  String get fourierSpectrumPane => 'Sampled Fourier magnitude';

  @override
  String get uncertaintyLabTitle => 'Fractal Uncertainty Lab';

  @override
  String get uncertaintyLabIntro =>
      'Estimate how strongly a finite signal can remain concentrated in both selected spatial and Fourier masks. Spectrum coordinates are finite grid frequencies, not audible Hertz.';

  @override
  String get uncertaintyExperiment => 'Experiment';

  @override
  String get uncertaintyProductDust => 'Middle-thirds product dust';

  @override
  String get uncertaintySierpinski => 'Sierpiński carpet';

  @override
  String get uncertaintyOrthogonalLines => 'Orthogonal line pair';

  @override
  String get uncertaintyLineObstruction => 'Known orthogonal-line obstruction';

  @override
  String get uncertaintyLineObstructionExplanation =>
      'Ball porosity alone does not exclude straight frequency highways. Cohen’s higher-dimensional theorem assumes physical-space ball porosity and frequency-space line porosity across the relevant scales.';

  @override
  String get uncertaintyRecursionDepth => 'Recursion depth';

  @override
  String get uncertaintyBaseGrid => 'Base 3 grid';

  @override
  String get uncertaintySpatialMask => 'Spatial mask X';

  @override
  String get uncertaintyFourierMask => 'Fourier mask Y';

  @override
  String get uncertaintyOccupiedCells => 'occupied cells';

  @override
  String get uncertaintyTotalCells => 'total cells';

  @override
  String get uncertaintyEstimating => 'Estimating…';

  @override
  String get uncertaintyRun => 'Run finite experiment';

  @override
  String get uncertaintyUnavailable => 'Experiment unavailable';

  @override
  String get uncertaintyEstimatedNorm => 'Estimated restricted Fourier norm';

  @override
  String get uncertaintyRetainedEnergy => 'Estimated maximum retained energy';

  @override
  String get uncertaintyWorstLeakage => 'Estimated minimum leakage';

  @override
  String get uncertaintyHilbertSchmidt => 'Hilbert–Schmidt bound';

  @override
  String get uncertaintyConvergenceResidual => 'Convergence residual';

  @override
  String get uncertaintyAfterIterations => 'after iterations';

  @override
  String get uncertaintyConverged => 'converged';

  @override
  String get uncertaintyNotConverged => 'not converged';

  @override
  String get uncertaintyFiniteEstimate => 'Finite empirical estimate.';

  @override
  String get shareToSocialTargets => 'Share to X / Reddit';

  @override
  String get tooltipShareImage => 'Share image';

  @override
  String get wallpaperTitle => 'Wallpaper';

  @override
  String get wallpaperAndroidNote =>
      'Exports at your device’s native resolution and sets it as wallpaper.';

  @override
  String get wallpaperIosNote =>
      'iOS doesn’t allow apps to set wallpapers directly. We’ll save the image to Photos so you can set it from there.';

  @override
  String get wallpaperTarget => 'Target';

  @override
  String get wallpaperTargetHome => 'Home';

  @override
  String get wallpaperTargetLock => 'Lock';

  @override
  String get wallpaperTargetBoth => 'Both';

  @override
  String get wallpaperPresets => 'Presets';

  @override
  String get wallpaperPresetPlain => 'Plain';

  @override
  String get wallpaperPresetHome => 'Home optimized';

  @override
  String get wallpaperPresetLock => 'Lock optimized';

  @override
  String get wallpaperSaveCopy => 'Save a copy';

  @override
  String get wallpaperSaveCopySubtitle => 'Also saves a copy to your gallery.';

  @override
  String get wallpaperApply => 'Apply';

  @override
  String get wallpaperApplied => 'Wallpaper ready';

  @override
  String get wallpaperSavedToPhotos => 'Saved to Photos';

  @override
  String get wallpaperFailed => 'Couldn’t apply wallpaper';

  @override
  String get wallpaperAppliedCopyFailed =>
      'Wallpaper ready, but the copy couldn’t be saved';

  @override
  String get wallpaperCopySavedAppFolderOnly =>
      'The copy was saved in the app folder only.';

  @override
  String wallpaperFailedWithError(Object error) {
    return 'Couldn’t apply wallpaper: $error';
  }

  @override
  String get presetDefault => 'Default';

  @override
  String get presetClassic => 'Classic';

  @override
  String get presetSoftGlow => 'Soft Glow';

  @override
  String get presetPsychedelic => 'Psychedelic';

  @override
  String get presetDeepBloom => 'Deep Bloom';

  @override
  String get tooltipExpand => 'Expand';

  @override
  String get tooltipCollapse => 'Collapse';

  @override
  String get tooltipPreviousParameter => 'Previous parameter';

  @override
  String get tooltipNextParameter => 'Next parameter';

  @override
  String get errorOverlayNotReady => 'Overlay not ready';

  @override
  String get errorCameraNotReady => 'Camera not ready';

  @override
  String get shaderLoadFailed => 'Failed to load shader';

  @override
  String get contextMenuResetView => 'Reset View';

  @override
  String get contextMenuOpenControls => 'Open Controls';

  @override
  String get contextMenuOpenPresets => 'Open Presets';

  @override
  String get contextMenuRandomize => 'Randomize';

  @override
  String get contextMenuExport => 'Export';

  @override
  String get gestureDoubleTapReset => 'View reset';

  @override
  String get exportActionSaveImage => 'Save image';

  @override
  String get exportActionSaveAndShare => 'Save & share';

  @override
  String get exportSaveLocationHint =>
      'Saves to Pictures/FractalForge. No storage permission prompt.';

  @override
  String get exportFormatFallbackPng => 'PNG fallback';

  @override
  String get exportSavedShareFailed =>
      'Export saved. Sharing did not open; try sharing the saved image from Photos.';

  @override
  String get accessibilityTitle => 'Accessibility';

  @override
  String get accessibilityHighContrast => 'High Contrast';

  @override
  String get accessibilityHighContrastHint =>
      'Use bright colors with maximum contrast';

  @override
  String get accessibilityReducedMotion => 'Reduced Motion';

  @override
  String get accessibilityReducedMotionHint =>
      'Minimize animations and transitions';

  @override
  String get accessibilityLargeTargets => 'Large Touch Targets';

  @override
  String get accessibilityLargeTargetsHint =>
      'Increase size of interactive elements';

  @override
  String get accessibilityZoomButtons => 'Zoom Buttons';

  @override
  String get accessibilityZoomButtonsHint =>
      'Show zoom in and zoom out buttons in the fractal viewer';

  @override
  String get accessibilityZoomSizeComparison => 'Zoom Size Comparison';

  @override
  String get accessibilityZoomSizeComparisonHint =>
      'Compare the 2D view with familiar sizes, assuming the starting view is one metre wide.';

  @override
  String viewerZoomPower(String exponent) {
    return '10$exponent×';
  }

  @override
  String viewerZoomPowerSpoken(int exponent) {
    return 'Zoom about 10 to the power of $exponent.';
  }

  @override
  String viewerZoomSizeComparison(String size) {
    String _temp0 = intl.Intl.selectLogic(size, {
      'metre': 'one metre wide',
      'tenCentimetres': 'as wide as ten centimetres on a ruler',
      'centimetre': 'as wide as one centimetre on a ruler',
      'millimetre': 'as wide as the gap between millimetre marks on a ruler',
      'hair': 'the width of a human hair',
      'redBloodCell': 'the width of a red blood cell',
      'bacterium': 'the width of a bacterium',
      'influenzaVirus': 'the width of a flu virus',
      'antibody': 'the width of an antibody',
      'glucoseMolecule': 'the width of a glucose molecule',
      'hydrogenAtom': 'the width of a hydrogen atom',
      'tenthOfAtom': 'a tenth of the width of a hydrogen atom',
      'other': 'a hundredth of the width of a hydrogen atom',
    });
    return 'If the starting view were 1 metre wide, this view would be about $_temp0.';
  }

  @override
  String get accessibilityScreenReaderActive => 'Screen reader is active';

  @override
  String get accessibilitySystemReducedMotion =>
      'Reduced motion is enabled at system level';

  @override
  String get accessibilitySystemHighContrast =>
      'High contrast is enabled at system level';

  @override
  String get soundEffectsTitle => 'Sound Effects';

  @override
  String get soundEffectsEnabled => 'UI Sounds';

  @override
  String get soundEffectsEnabledHint =>
      'Play subtle sounds for button taps and transitions';

  @override
  String get soundEffectsVolume => 'Volume';

  @override
  String get semanticFractalViewer =>
      'Interactive fractal viewer. Pinch to zoom, drag to pan.';

  @override
  String semanticFractalCard(Object name, Object dimension) {
    return '$name fractal, $dimension';
  }

  @override
  String semanticFractalCardStartHere(String name, String dimension) {
    return '$name fractal, $dimension, in Start here';
  }

  @override
  String semanticSlider(Object label, Object value, Object min, Object max) {
    return '$label slider. Current value: $value. Minimum: $min, Maximum: $max';
  }

  @override
  String get semanticNavExplore => 'Explore tab. Browse fractal catalog.';

  @override
  String get semanticBackButton => 'Go back to previous screen';

  @override
  String get semanticCloseButton => 'Close this dialog';

  @override
  String get semanticSearchField => 'Search fractals by name';

  @override
  String get semanticExportButton => 'Export current fractal as image';

  @override
  String get semanticControlsButton => 'Open fractal parameter controls';

  @override
  String get semanticPresetsButton => 'Open saved presets';

  @override
  String get semanticRandomizeButton => 'Randomize all fractal parameters';

  @override
  String get semanticResetViewButton => 'Reset view to default position';

  @override
  String get semanticResetParamsButton => 'Reset all parameters to defaults';

  @override
  String semanticZoomLevel(Object percent) {
    return 'Zoom level: $percent percent';
  }

  @override
  String get semanticLoadingShaders => 'Loading fractal shaders, please wait';

  @override
  String semanticExportProgress(Object percent) {
    return 'Exporting image, $percent percent complete';
  }

  @override
  String announceFractalLoaded(Object name) {
    return '$name fractal loaded';
  }

  @override
  String announcePresetApplied(Object name) {
    return 'Preset $name applied';
  }

  @override
  String get announceExportComplete => 'Export complete';

  @override
  String get announceViewReset => 'View reset to default';

  @override
  String get announceParamsRandomized => 'Parameters randomized';

  @override
  String get semanticSplashScreen => 'Fractal Forge splash screen';

  @override
  String get splashTagline => 'Explore infinite mathematical patterns';

  @override
  String semanticOnboardingProgress(Object step, Object total) {
    return 'Onboarding progress, step $step of $total';
  }

  @override
  String get tooltipExitFullscreen => 'Exit fullscreen view';

  @override
  String get announceEnteredFullscreen => 'Entered fullscreen view';

  @override
  String get announceExitedFullscreen => 'Exited fullscreen view';

  @override
  String get shareViewLinkTitle => 'Share view link';

  @override
  String get shareViewLinkDescription =>
      'Send an interactive view that others can open and explore. To share an image, use Export image.';

  @override
  String get shareViewLinkCopy => 'Copy link';

  @override
  String get shareViewLinkShare => 'Share link';

  @override
  String shareViewLinkFailed(String action, String error) {
    return '$action failed: $error';
  }

  @override
  String get shareViewLinkPreviewUnavailable => 'Preview unavailable';

  @override
  String get shareFullLinkShow => 'Show full link';

  @override
  String get shareFullLinkHide => 'Hide full link';

  @override
  String get shareTitle => 'Share Fractal';

  @override
  String shareSubtitle(Object fractalName) {
    return 'Check out this $fractalName fractal I created!';
  }

  @override
  String get tooltipShare => 'Share';

  @override
  String get shareExportTitle => 'Share & export';

  @override
  String get shareLinkAction => 'Copy view link';

  @override
  String get actionCopy => 'Copy';

  @override
  String get actionShare => 'Share';

  @override
  String get linkCopied => 'Link copied to clipboard';

  @override
  String shareMessage(Object fractalName, Object link) {
    return 'Check out this $fractalName fractal! $link';
  }

  @override
  String shareSubject(Object fractalName) {
    return '$fractalName Fractal - Flutter Fractals';
  }

  @override
  String get videoExportTitle => 'Export Video';

  @override
  String get videoPresetQuickGif => 'Quick GIF';

  @override
  String get videoPresetSocial => 'Social';

  @override
  String get videoPresetHighQuality => 'High Quality';

  @override
  String get videoPresetLoop => 'Loop GIF';

  @override
  String get videoTabAnimation => 'Animation';

  @override
  String get videoTabQuality => 'Quality';

  @override
  String get videoTabAdvanced => 'Advanced';

  @override
  String get videoAnimationType => 'Animation Type';

  @override
  String get videoDuration => 'Duration';

  @override
  String get videoFrames => 'frames';

  @override
  String get videoZoomFactor => 'Zoom Factor';

  @override
  String get videoEasing => 'Easing';

  @override
  String get videoParameterSweep => 'Parameter Sweep';

  @override
  String get videoSelectParameter => 'Select Parameter';

  @override
  String get videoSweepStart => 'Start Value';

  @override
  String get videoSweepEnd => 'End Value';

  @override
  String get videoPingPong => 'Ping-Pong';

  @override
  String get videoPingPongHint => 'Animate back to start value';

  @override
  String get videoFormat => 'Format';

  @override
  String get videoResolution => 'Resolution';

  @override
  String get videoFrameRate => 'Frame Rate';

  @override
  String get videoQualityPreset => 'Quality';

  @override
  String get videoLoop => 'Loop';

  @override
  String get videoLoopHint => 'Repeat animation continuously';

  @override
  String get videoWatermark => 'Add Watermark';

  @override
  String get videoWatermarkHint => 'Add \'Flutter Fractals\' branding';

  @override
  String get videoEstimatedOutput => 'Estimated Output';

  @override
  String get videoTotalFrames => 'Total Frames';

  @override
  String get videoEstimatedSize => 'Est. File Size';

  @override
  String get videoExportNow => 'Export Video';

  @override
  String get videoExporting => 'Exporting video...';

  @override
  String videoExportProgress(Object current, Object total) {
    return 'Rendering frame $current of $total';
  }

  @override
  String get videoExportComplete => 'Video exported successfully';

  @override
  String videoExportFailed(Object error) {
    return 'Video export failed: $error';
  }

  @override
  String get tooltipExportVideo => 'Export Video';

  @override
  String get tooltipOpenHistory => 'History';

  @override
  String get autoPilotAlignmentLabel =>
      'Auto-pilot paused. Align zoom with the center crosshair.';

  @override
  String get autoExploreTitle => 'Auto-Explore';

  @override
  String get autoExploreSubtitle => 'Automatically discover interesting areas';

  @override
  String get autoExplorePausedUserCorrection =>
      'Auto-pilot paused while you adjust the view.';

  @override
  String get autoExploreZoomOnlyDescription =>
      'Auto Explore pans toward detail in 2D fractals. In 3D, it only zooms.';

  @override
  String get autoExploreMiniCopyTitle => 'Dive to a mini copy';

  @override
  String get autoExploreMiniCopyUnavailable =>
      'Could not plan a mini copy dive. Zoom out and try again, or turn off mini copy dives.';

  @override
  String get autoExploreContinueTitle => 'Continue to next fractal';

  @override
  String get autoExploreContinueSubtitle =>
      'Explore a random fractal after each dive.';

  @override
  String get autoExploreTourLength => 'Tour length';

  @override
  String get autoExploreEndlessTour => 'Endless';

  @override
  String get autoExploreTourFinished => 'Tour finished';

  @override
  String get autoExploreContinueTour => 'Continue';

  @override
  String get actionResume => 'Resume';

  @override
  String get tooltipStartExplore => 'Start auto-explore';

  @override
  String get tooltipPauseExplore => 'Pause auto-explore';

  @override
  String get statusIdle => 'Ready to explore';

  @override
  String get statusPaused => 'Paused';

  @override
  String get statusExploring => 'Exploring...';

  @override
  String get speedLabel => 'Speed';

  @override
  String get speedSlow => 'Slow';

  @override
  String get speedFast => 'Fast';

  @override
  String get actionPlay => 'Play';

  @override
  String get actionPause => 'Pause';

  @override
  String get actionStop => 'Stop';

  @override
  String get historyTitle => 'History';

  @override
  String historyPosition(Object current, Object total) {
    return '$current of $total';
  }

  @override
  String get historyGoBack => 'Go back';

  @override
  String get historyGoForward => 'Go forward';

  @override
  String get historyTabHistory => 'History';

  @override
  String get historyTabFavorites => 'Favorites';

  @override
  String get historyEmptyTitle => 'No history yet';

  @override
  String get historyEmptySubtitle =>
      'Start exploring fractals to build your history';

  @override
  String get favoritesEmptyTitle => 'No favorites yet';

  @override
  String get favoritesEmptySubtitle =>
      'Save your favorite views to access them quickly';

  @override
  String get saveFavoriteTitle => 'Save Favorite';

  @override
  String get favoritePlaceholder => 'Enter a name for this view';

  @override
  String get buttonCancel => 'Cancel';

  @override
  String get buttonSave => 'Save';

  @override
  String get renameFavoriteTitle => 'Rename Favorite';

  @override
  String get deleteFavoriteTitle => 'Delete Favorite';

  @override
  String deleteFavoriteMessage(Object name) {
    return 'Delete \"$name\"? This cannot be undone.';
  }

  @override
  String get buttonDelete => 'Delete';

  @override
  String get alreadyFavorite => 'Already saved';

  @override
  String get saveAsFavorite => 'Save as favorite';

  @override
  String get disable3dMessage =>
      '3D fractals are disabled on this device.\n(Mandelbulb shader load stalls.)';

  @override
  String get deepZoomCpuFallback => 'Deep Zoom — tap for CPU precision';

  @override
  String get rendererAuto => 'Renderer preference: Auto';

  @override
  String get rendererCpu => 'Renderer preference: CPU only';

  @override
  String get rendererGpu => 'Renderer preference: GPU only (debug)';

  @override
  String get tooltipGpuDebug => 'GPU debug report';

  @override
  String get tooltipRandomFractal => 'Random Fractal';

  @override
  String get deletePresetTitle => 'Delete Preset';

  @override
  String deletePresetMessage(Object name) {
    return 'Delete \"$name\"? This cannot be undone.';
  }

  @override
  String get presetDeleted => 'Preset deleted';

  @override
  String get presetDeleteFailed => 'Couldn\'t delete preset';

  @override
  String get renamePresetTitle => 'Rename Preset';

  @override
  String get renamePresetHint => 'New preset name';

  @override
  String get presetRenamed => 'Preset renamed';

  @override
  String get presetRenameFailed => 'Couldn\'t rename preset';

  @override
  String get tooltipDeletePreset => 'Delete preset';

  @override
  String get tooltipRenamePreset => 'Rename preset';

  @override
  String get quickActionSaveLocation => 'Save location';

  @override
  String get quickActionOpenPresets => 'Open presets';

  @override
  String get quickActionRandomFractal => 'Random fractal';

  @override
  String get quickActionBackInHistory => 'Back in view history';

  @override
  String get quickActionForwardInHistory => 'Forward in view history';

  @override
  String get quickActionRendererMode => 'Renderer mode';

  @override
  String get quickActionViewLogs => 'View logs';

  @override
  String get quickActionGpuDebugReport => 'GPU debug report';

  @override
  String get debugReportOpenShaderLab => 'Open Shader Lab';

  @override
  String get debugReportCopyJson => 'Copy JSON';

  @override
  String get rendererBackendTitle => 'Renderer Backend';

  @override
  String get rendererBackendSubtitle =>
      'Choose how fractals are rendered. Auto is recommended.';

  @override
  String get rendererBackendAuto => 'Auto';

  @override
  String get rendererBackendAutoSubtitle =>
      'Use GPU when healthy; fall back to CPU when needed.';

  @override
  String get rendererBackendCpuOnly => 'CPU only (stable)';

  @override
  String get rendererBackendCpuOnlySubtitle =>
      'Always use the stable CPU renderer.';

  @override
  String get rendererBackendGpuOnly => 'GPU only (debug)';

  @override
  String get rendererBackendGpuOnlySubtitle =>
      'Always try GPU rendering. May show black/invalid output on some devices.';

  @override
  String get cpuFallbackTryGpu => 'Try GPU';

  @override
  String get cpuFallbackReport => 'Report';

  @override
  String get cpuFallbackBannerMessage =>
      'CPU fallback enabled (GPU output appeared black).';

  @override
  String get looperTitle => 'Camera looper';

  @override
  String get looperKeyframeLoop => 'A/B loop';

  @override
  String get looperSeamlessZoom => 'Seamless zoom';

  @override
  String get looperSuggestMiniCopy => 'Use a mini copy for B';

  @override
  String get looperMiniCopyUnavailable =>
      'No deeper mini copy found. Set B manually or try a wider view for A.';

  @override
  String get looperSeamlessDeeperB => 'Zoom in farther, then set B again.';

  @override
  String get looperSeamlessUnsupported =>
      'Seamless zoom needs a shader-based 2D view. Use the A/B loop for this view.';

  @override
  String get looperCrossfade => 'Seam crossfade';

  @override
  String get looperCloseMatch => 'Close match';

  @override
  String get looperPartialMatch => 'Partial match';

  @override
  String get looperPoorMatch => 'Poor match';

  @override
  String looperSimilaritySemantics(String match, double difference) {
    final intl.NumberFormat differenceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String differenceString = differenceNumberFormat.format(difference);

    return '$match. Mean greyscale difference: $differenceString out of 255.';
  }

  @override
  String get looperSimilarityPending => 'Checking the match…';

  @override
  String get looperSimilarityUnavailable => 'Match estimate unavailable.';

  @override
  String looperGifSummary(String duration) {
    return 'GIF · $duration · Repeats forever';
  }

  @override
  String get looperSeamlessCpuPrecision =>
      'This zoom needs a CPU renderer. Choose shallower keyframes or use the A/B loop.';

  @override
  String looperCrossfadeValue(int percent) {
    return '$percent%';
  }

  @override
  String get looperSubtitle =>
      'Save camera + parameter keyframes, then preview or export a looping GIF. Max 15s.';

  @override
  String get looperSetStartHint => 'Move to a starting view, then set A.';

  @override
  String get looperSetEndHint => 'Move to the next view, then set B.';

  @override
  String get looperIdenticalKeyframes =>
      'All keyframes are the same. Move the view or change a parameter, then set B again.';

  @override
  String looperReadyStatus(Object count) {
    return '$count keyframes ready. Preview the loop or export it.';
  }

  @override
  String get looperSetA => 'Set A';

  @override
  String get looperSetB => 'Set B';

  @override
  String looperRandomizePoint(Object label) {
    return 'Randomize $label';
  }

  @override
  String looperPointRandomized(Object label) {
    return 'Camera point $label randomized. Preview is stopped.';
  }

  @override
  String looperPointUnchanged(Object label) {
    return 'Camera point $label unchanged: unavailable, invalid, or at its bounds.';
  }

  @override
  String get looperAddRandomPoint => 'Add random point';

  @override
  String get looperRandomUnavailableTrajectory =>
      'Random camera points are unavailable while trajectory settings are active.';

  @override
  String looperUpdatePoint(Object label) {
    return 'Update $label';
  }

  @override
  String looperAddPoint(Object label) {
    return 'Add $label';
  }

  @override
  String looperRemovePoint(Object label) {
    return 'Remove keyframe $label';
  }

  @override
  String get looperDuration => 'Duration';

  @override
  String looperDurationValue(Object seconds) {
    return '${seconds}s / 15s max';
  }

  @override
  String looperSeconds(Object seconds) {
    return '${seconds}s';
  }

  @override
  String get looperPreview => 'Preview';

  @override
  String get looperStop => 'Stop';

  @override
  String get looperExportGif => 'Export GIF';

  @override
  String get looperShareLoopTooLarge => 'The loop was too large for the link.';

  @override
  String get looperExportSuccess => 'Looper GIF exported';

  @override
  String looperExportFailed(Object error) {
    return 'Looper GIF export failed: $error';
  }

  @override
  String get looperExportSavedShareFailed =>
      'Looper GIF saved. Sharing did not open; share the saved file manually.';

  @override
  String get shaderErrorTryAgain => 'Try Again';

  @override
  String get shaderErrorGoBack => 'Go Back';

  @override
  String logViewerTitle(Object filtered, Object total) {
    return 'Log ($filtered/$total)';
  }

  @override
  String logExportTitle(Object count) {
    return 'Export Log ($count entries)';
  }

  @override
  String get logCopyText => 'Copy Text';

  @override
  String get logShareText => 'Share Text';

  @override
  String get logShareJson => 'Share JSON';

  @override
  String get logCopied => 'Log copied to clipboard';

  @override
  String logShareFailed(Object error) {
    return 'Share failed: $error';
  }

  @override
  String get logFilterTooltip => 'Filter level';

  @override
  String get logFilterAll => 'All';

  @override
  String get logFilterDebug => 'Debug+';

  @override
  String get logFilterInfo => 'Info+';

  @override
  String get logFilterWarn => 'Warn+';

  @override
  String get logFilterError => 'Error';

  @override
  String get logNoEntries => 'No log entries';

  @override
  String get logTooltipExport => 'Export';

  @override
  String get logTooltipClear => 'Clear';

  @override
  String get exportSimpleModeHint =>
      'Simple mode — choose a quick preset, then tap Save image or Save & share.';

  @override
  String get exportCustomizeModeHint =>
      'Customization enabled — full export controls visible.';

  @override
  String get exportButtonSimple => 'Simple';

  @override
  String get exportButtonCustomize => 'Customize';

  @override
  String get exportFormatPng => 'PNG';

  @override
  String get exportFormatJpg => 'JPG';

  @override
  String get exportFormatWebp => 'WebP';

  @override
  String get homeLinkBusy =>
      'Finish the current operation, then open the link again.';

  @override
  String get homeLinkRenderUnconfirmed =>
      'The previous viewer did not finish rendering, so the link was not opened.';

  @override
  String get homeOpenLinkAnyway => 'Open link anyway';

  @override
  String homeUnknownFractalType(Object type) {
    return 'Unknown fractal type: $type';
  }

  @override
  String get homeFractalCountBadge => '1106 fractals';

  @override
  String get catalogAllFractals => 'All Fractals';

  @override
  String get catalogCategoriesScrollForward => 'More categories';

  @override
  String get catalogCategoriesScrollBack => 'Previous categories';

  @override
  String get catalogFilterAll => 'All';

  @override
  String get catalogFilterSortOrder => 'Sort order';

  @override
  String get catalogSortByCategory => 'By Category';

  @override
  String get catalogSortAlphabetical => 'Alphabetical A-Z';

  @override
  String get catalogSortAlphabeticalShort => 'A-Z';

  @override
  String get catalogSwitchToList => 'Switch to list view';

  @override
  String get catalogSwitchToMiniatures => 'Switch to miniatures';

  @override
  String get catalogSwitchToGrid => 'Switch to grid view';

  @override
  String get catalogListView => 'List view';

  @override
  String get catalogGridView => 'Grid view';

  @override
  String get catalogFeatured => 'FEATURED';

  @override
  String get catalogFilterCategories => 'Categories';

  @override
  String get catalogResults => 'Results';

  @override
  String get catalogCategories => 'Categories';

  @override
  String get actionClearFilters => 'Clear filters';

  @override
  String get historyCurrentLocation => 'HERE';

  @override
  String get historySaveAsFavorite => 'Save as favorite';

  @override
  String get historyUnnamed => 'Unnamed';

  @override
  String get historyRename => 'Rename';

  @override
  String get historyDelete => 'Delete';

  @override
  String get navBack => 'Back';

  @override
  String get navDockZoomOutTooltip => 'Zoom out';

  @override
  String get navDockZoomInTooltip => 'Zoom in';

  @override
  String get viewerSecondaryActionHint =>
      'Long press or Shift+Enter opens the secondary action.';

  @override
  String get viewerSecondaryActionTouchHint =>
      'Long press opens the secondary action.';

  @override
  String get viewerRandomizeShape => 'Randomize shape';

  @override
  String get viewerRandomizeColors => 'Randomize colors';

  @override
  String get viewerRandomizeHint => 'Tap to randomize. Hold to edit.';

  @override
  String get viewerDismissRandomHint => 'Dismiss tip';

  @override
  String get tooltipFullscreen => 'Fullscreen view';

  @override
  String semanticSliderAdjust(Object min, Object max) {
    return 'Adjust from $min to $max';
  }

  @override
  String semanticSectionHeader(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fractals',
      one: '1 fractal',
    );
    return '$name section, $_temp0';
  }

  @override
  String semanticCatalogFilterChip(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fractals',
      one: '1 fractal',
    );
    return '$label filter, $_temp0';
  }

  @override
  String semanticControlsSectionHeader(Object title) {
    return '$title controls section';
  }

  @override
  String get tooltipReportFractal => 'Report fractal';

  @override
  String get randomOptionsTitle => 'Random options';

  @override
  String get randomOptionsSubtitle =>
      'Shuffle fractals, parameters, or colors. Pick categories.';

  @override
  String get randomCategoriesTitle => 'Random categories';

  @override
  String get randomCategoriesSubtitle =>
      'Choose the fractal categories random can pick from.';

  @override
  String get randomCategoriesAll => 'All categories';

  @override
  String get randomCategoriesRequired => 'Keep at least one category selected.';

  @override
  String get randomOptionsCatalogDescription =>
      'Switch to another catalog entry.';

  @override
  String get randomOptionsParamsDescription =>
      'Stay on this fractal and randomize its controls.';

  @override
  String get randomOptionsColors => 'Random colors';

  @override
  String get randomOptionsColorsDescription =>
      'Stay on this fractal and pick another palette.';

  @override
  String get exportOptionsSubtitleWithWallpaper =>
      'Save, share, or fit the current render to your device.';

  @override
  String get exportOptionsSubtitle => 'Save or share the current render.';

  @override
  String get exportOptionsExportDescription =>
      'Choose resolution and transparent-background options.';

  @override
  String get exportOptionsLinkDescription =>
      'Copy a replayable link to this exact view.';

  @override
  String get exportOptionsImageDescription =>
      'Render an image and send it to installed apps.';

  @override
  String get exportOptionsWallpaperDescription =>
      'Set this view as your home or lock screen wallpaper.';

  @override
  String get kaleidoscopeOptionsTitle => 'Kaleidoscope sections';

  @override
  String get kaleidoscopeOptionsSubtitle =>
      'Pick a symmetry count and mirror behavior for this view.';

  @override
  String get kaleidoscopeWedgeCount => 'Wedge count';

  @override
  String get kaleidoscopeMirrorWedges => 'Mirror wedges';

  @override
  String get kaleidoscopeMirrorWedgesDescription =>
      'Reflect each wedge for sharper radial symmetry.';

  @override
  String get hudPalette => 'Palette';

  @override
  String get hudKaleidoscope => 'Kaleidoscope';

  @override
  String get hudRotation => 'Rotation';

  @override
  String get hudResetViewLabel => 'Reset view';

  @override
  String get hudResetParamsLabel => 'Reset parameters';

  @override
  String get hudRandomizeTooltip => 'Randomize parameters';

  @override
  String get hudSemanticKaleidoscopeSectors => 'Kaleidoscope sectors';

  @override
  String get hudSemanticKaleidoscopeRotation => 'Kaleidoscope rotation';

  @override
  String get palettePickerSubtitle => 'Choose a palette for this render.';

  @override
  String get settingsAccessibilitySubtitle =>
      'High contrast, reduced motion, large targets';

  @override
  String get settingsControlsSubtitle =>
      'Adjust touch gestures and viewer tools';

  @override
  String get controlsDragSensitivity => 'Drag sensitivity';

  @override
  String controlsDragSensitivityValue(double factor) {
    final intl.NumberFormat factorNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String factorString = factorNumberFormat.format(factor);

    return '$factorString×';
  }

  @override
  String get controlsDoubleTapZoom => 'Double-tap zoom';

  @override
  String get controlsViewerToolbar => 'Viewer toolbar';

  @override
  String controlsMoveToolUp(String tool) {
    return 'Move $tool up';
  }

  @override
  String controlsMoveToolDown(String tool) {
    return 'Move $tool down';
  }

  @override
  String get settingsPaletteSubtitle => 'Customize color palettes';

  @override
  String get settingsFormulaLab => 'Formula Lab';

  @override
  String get settingsFormulaLabSubtitle =>
      'Write & preview custom FRM formulas';

  @override
  String get settingsDebugMode => 'Debug mode';

  @override
  String get settingsDebugModeSubtitle =>
      'Show the Report fractal button in the viewer';

  @override
  String get ambientSound => 'Ambient sound';

  @override
  String get ambientSoundVolume => 'Ambient sound volume';

  @override
  String ambientSoundVolumePercent(int percent) {
    return 'Ambient sound volume: $percent%';
  }

  @override
  String get ambientSoundUnavailable =>
      'Ambient sound unavailable. Turn it on again to retry.';

  @override
  String get settingsExplorationReminder => 'Exploration time reminder';

  @override
  String get settingsExplorationReminderInterval => 'Reminder interval';

  @override
  String settingsExplorationReminderMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String viewerExplorationReminder(int minutes) {
    return 'You have been exploring for $minutes minutes.';
  }

  @override
  String get settingsAbout => 'About';

  @override
  String settingsVersion(Object version) {
    return 'Version $version';
  }

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemeDarkDescription =>
      'Cosmic purple theme with dark gray background';

  @override
  String get settingsThemeOled => 'OLED Black';

  @override
  String get settingsThemeOledDescription =>
      'Pure black background for OLED displays';

  @override
  String get settingsThemeHighContrast => 'High Contrast';

  @override
  String get settingsThemeHighContrastDescription =>
      'Maximum contrast for accessibility';

  @override
  String get exportResolutionScreen => 'Screen';

  @override
  String get exportResolutionHd => 'HD (1280×720)';

  @override
  String get exportResolutionFullHd => 'Full HD (1920×1080)';

  @override
  String get exportResolutionQuadHd => '2K (2560×1440)';

  @override
  String get exportResolution4k => '4K (3840×2160)';

  @override
  String get exportResolutionInstagram => 'Instagram (1080×1080)';

  @override
  String get exportResolutionInstagramStory => 'Instagram Story (1080×1920)';

  @override
  String get exportResolutionTwitter => 'Twitter (2400×1350)';

  @override
  String get exportResolutionCustom => 'Custom';

  @override
  String get settingsColorTheme => 'Color Theme';

  @override
  String get settingsColorThemeSubtitle =>
      'Choose a contrast and surface style.';

  @override
  String get settingsAboutBlurb =>
      'GPU-accelerated exploration of 1106 production fractals, with deep zoom and real-time rendering.';

  @override
  String get settingsSourceCode => 'Source code';

  @override
  String get settingsSourceCodeSubtitle => 'View Fractal Forge on GitHub ↗';

  @override
  String get settingsSourceCodeOpenFailed => 'Unable to open source code.';

  @override
  String get settingsLicencesAndCredits => 'Licences and credits';

  @override
  String get settingsLicencesLoadFailed =>
      'Unable to load licences and credits. Please try again.';

  @override
  String get frmFormulaFieldLabel => 'FRM formula';

  @override
  String get frmRender => 'Render';

  @override
  String get frmTapRenderToPreview => 'Tap Render to preview';

  @override
  String get frmSyntaxHelp =>
      'Supports + - * / ^, functions (sqr, conj, exp, sin, …) and (re, im) literals with variables pixel / z / c. Escape defaults to |z|² > 4; add a line like cabs2(z) <= 4 to set your own.';

  @override
  String get debugReportTitle => 'GPU Debug Report';

  @override
  String debugReportSavedReport(Object path) {
    return 'Saved report: $path';
  }

  @override
  String debugReportSavedScreenshot(Object path) {
    return 'Saved screenshot: $path';
  }

  @override
  String get debugReportCopiedJson =>
      'Copied GPU debug JSON to clipboard. Paste it into Telegram.';

  @override
  String fractalReportSaved(Object path) {
    return 'Saved report: $path';
  }

  @override
  String fractalReportFailed(Object error) {
    return 'Report failed: $error';
  }

  @override
  String get reportDialogTitle => 'Report rendering issue';

  @override
  String get reportDialogSymptoms => 'Pick every symptom you see';

  @override
  String get reportDialogSymptomsHint =>
      'This saves the current view, params, and tags.';

  @override
  String get reportDialogNotes => 'Notes';

  @override
  String get reportDialogNotesHint => 'Optional details for the fix pass';

  @override
  String get reportDialogCopyHint =>
      'Select labels and add notes, then copy the report to an AI coding agent. Nothing is sent automatically.';

  @override
  String get reportDialogPreview => 'Report preview';

  @override
  String get reportDialogCopiedText => 'Report copied';

  @override
  String get reportDialogAiInstructions =>
      'Please investigate and fix or improve this fractal in Flutter Fractal Forge based on the selected labels and notes below. Use the reproduction link and captured parameters/view to reproduce it. Renderer status describes the selected backend, not a measured performance result. Identify the cause, make a focused change, and verify it with relevant tests and rendering checks.';

  @override
  String get reportDialogSave => 'Save report';

  @override
  String get reportDialogCopyJsonTitle => 'Copy report JSON';

  @override
  String get reportDialogCopiedJson => 'Report JSON copied';

  @override
  String get reportTagLowPerformance => 'Low performance';

  @override
  String get reportTagWeakDeepZoom => 'Weak deep zoom';

  @override
  String get reportTagLowDetail => 'Low detail';

  @override
  String get reportTagNoImage => 'No image';

  @override
  String get reportTagBadInitialView => 'Bad initial view';

  @override
  String get reportTagBadDefaultParams => 'Bad default params';

  @override
  String get reportTagNeedsMoreControlParams => 'Needs more Control Params';

  @override
  String get reportTagRandomizeBreaks => 'Randomize breaks';

  @override
  String get reportTagRemoveCandidate => 'Remove candidate';

  @override
  String get reportTagBadThumbnail => 'Bad thumbnail';

  @override
  String get reportTagWrongFractal => 'Wrong fractal';

  @override
  String get reportTagMissingShader => 'Missing shader';

  @override
  String get reportTagOther => 'Other';

  @override
  String get moduleZetaCriticalStrip => 'Riemann Zeta Critical Strip';

  @override
  String get zetaContours => 'Colour contours';

  @override
  String get zetaPhaseOnly => 'Phase only';

  @override
  String get zetaPhaseAndModulus => 'Phase + modulus bands';

  @override
  String get zetaGpuOnly =>
      'This zeta plot requires its shader. Switch to the GPU renderer to view it; no CPU substitute is available.';

  @override
  String get zetaGuides => 'Strip and window guides';

  @override
  String get moduleRecamanArcs => 'Recamán\'s Sequence';

  @override
  String get moduleSacksSpiral => 'Sacks Spiral';

  @override
  String get sacksMarks => 'Marks';

  @override
  String get sacksPrimes => 'Primes';

  @override
  String get sacksPrimesAndSquares => 'Primes and squares';

  @override
  String get moduleUlamSpiral => 'Ulam Spiral';

  @override
  String get ulamStartValue => 'Centre value';

  @override
  String get ulamPattern => 'Pattern';

  @override
  String get ulamPrimes => 'Primes';

  @override
  String get ulamRandom => 'Random with prime density';

  @override
  String get recamanTerms => 'Terms';

  @override
  String get recamanLineWidth => 'Line width (px)';

  @override
  String get recamanLayout => 'Arc layout';

  @override
  String get recamanAlternating => 'Alternating';

  @override
  String get recamanAllAbove => 'All above';

  @override
  String get modulePerronTree => 'Besicovitch — Perron Tree (Finite)';

  @override
  String get perronDepth => 'Construction depth';

  @override
  String get perronOverlap => 'Heart scale';

  @override
  String get perronAngle => 'Rotation (degrees)';

  @override
  String get perronGlow => 'Glow strength';

  @override
  String get perronStyle => 'Render style';

  @override
  String get perronGeometric => 'Geometric';

  @override
  String get perronLuminous => 'Luminous';

  @override
  String get perronHue => 'Hue';

  @override
  String get perronGpuOnly =>
      'This finite Perron-tree visualization requires the shader renderer. CPU rendering is not available; no substitute image is shown.';

  @override
  String get recursiveSineSphereName => 'Recursive Sine-Warped Sphere';

  @override
  String get recursiveSineSphereDepth => 'Warp depth';

  @override
  String get recursiveSineSphereStrength => 'Warp strength';

  @override
  String get recursiveSineSphereRadius => 'Sphere radius';

  @override
  String get recursiveSineSpherePhase => 'Phase (radians)';

  @override
  String get recursiveSineSphereRaySteps => 'Ray step budget';

  @override
  String get recursiveSineSphereAnimate => 'Animate phase';

  @override
  String get viewerFormulaDetails => 'Formula details';

  @override
  String viewerShowFormulaAndLimits(String name) {
    return '$name. Show formula and limits.';
  }

  @override
  String get viewerUndo => 'Undo';

  @override
  String get viewerRedo => 'Redo';

  @override
  String get viewerPlayCompact => 'Play';

  @override
  String get viewerEditCompact => 'Edit';

  @override
  String get viewerColorCompact => 'Color';

  @override
  String get viewerMixCompact => 'Mix';

  @override
  String get viewerSaveCompact => 'Save';

  @override
  String get viewerEditTools => 'Edit fractal';

  @override
  String get viewerChooseColors => 'Choose colors. Long press to randomize';

  @override
  String get viewerToolsCompact => 'Tools';

  @override
  String get viewerMoreTools => 'Tools';

  @override
  String get viewerToolOptions => 'Options';

  @override
  String get viewerCopyLinkAction => 'Copy link';

  @override
  String get viewerActionSectionSaveShare => 'Save & share';

  @override
  String get viewerActionSectionExploreAnimate => 'Explore & animate';

  @override
  String get viewerActionSectionVisualEffects => 'Visual effects';

  @override
  String get viewerActionSectionViewReport => 'View & report';

  @override
  String get viewerActionSettingsPalette => 'Palette settings';

  @override
  String get viewerActionSettingsExplore => 'Exploration settings';

  @override
  String get viewerActionSettingsKaleidoscope => 'Kaleidoscope settings';

  @override
  String get viewerActionSettingsFourier => 'Fourier settings';

  @override
  String get viewerActionSettingsText => 'Edit text overlay';

  @override
  String get viewerActionSettingsCyclePalette => 'Next palette';

  @override
  String get viewerActionSettingsExploreCompact => 'Explore setup';

  @override
  String get viewerActionSettingsPaletteCompact => 'Edit palette';

  @override
  String get viewerActionSettingsCyclePaletteCompact => 'Next palette';

  @override
  String get viewerActionSettingsFourierCompact => 'Fourier setup';

  @override
  String get viewerActionSettingsTextCompact => 'Edit text';

  @override
  String get viewerActionSettingsTextCompactTitle => 'Text';

  @override
  String get viewerActionSettingsReportCompact => 'Report';

  @override
  String get viewerActionSettingsRandomCompact => 'Random choices';

  @override
  String get viewerActionSettingsFourierCompactTitle => 'Fourier';

  @override
  String get paletteRainbow => 'Rainbow';

  @override
  String paletteReliefName(String base, int number) {
    return '$base relief $number';
  }

  @override
  String get paletteHueRed => 'Red';

  @override
  String get paletteHueOrange => 'Orange';

  @override
  String get paletteHueYellow => 'Yellow';

  @override
  String get paletteHueLime => 'Lime';

  @override
  String get paletteHueGreen => 'Green';

  @override
  String get paletteHueTeal => 'Teal';

  @override
  String get paletteHueCyan => 'Cyan';

  @override
  String get paletteHueBlue => 'Blue';

  @override
  String get paletteHueViolet => 'Violet';

  @override
  String get paletteHueMagenta => 'Magenta';

  @override
  String get paletteHuePink => 'Pink';

  @override
  String get palettePreviewUnavailable => 'Palette preview unavailable';

  @override
  String get mathStartingConfiguration => 'Starting configuration';

  @override
  String get mathCurrentRule => 'Current rule / formula';

  @override
  String get mathFibonacciStatus =>
      '2D initial slice of C², not invariant. Dark: not escaped within N, not proven bounded. Floating comparisons are not proofs.';

  @override
  String get moduleEpicycles => 'Epicycles';

  @override
  String get epicyclesPath => 'Path';

  @override
  String get epicyclesStar => 'Star';

  @override
  String get epicyclesSquare => 'Square';

  @override
  String get epicyclesKoch => 'Koch snowflake';

  @override
  String get epicyclesHilbert => 'Hilbert loop';

  @override
  String get epicyclesCustom => 'Custom path';

  @override
  String get epicyclesTerms => 'Terms';

  @override
  String get epicyclesSpeed => 'Speed';

  @override
  String get epicyclesShowCircles => 'Show circles';

  @override
  String get epicyclesShowTrace => 'Show trace';

  @override
  String get epicyclesWave => 'Circle and wave';

  @override
  String get epicyclesDrawing => 'Drawing with circles';

  @override
  String get epicyclesDraw => 'Draw';

  @override
  String get epicyclesTime => 'Time';

  @override
  String get epicyclesReadyToDraw =>
      'Draw one stroke on the plot. It will close when you release.';

  @override
  String get epicyclesShortStroke =>
      'Draw a longer stroke (at least 8 points). The previous path was kept.';

  @override
  String get epicyclesEmptyStroke =>
      'Draw a stroke that moves across the plot. The previous path was kept.';

  @override
  String get epicyclesUnavailable =>
      'Epicycles could not load. Reopen the module to try again.';

  @override
  String epicyclesPlotValue(String path, int count, double error) {
    final intl.NumberFormat errorNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 2,
        );
    final String errorString = errorNumberFormat.format(error);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count circles',
      one: '1 circle',
    );
    return 'Epicycles: $path, $_temp0, error $errorString% of path size.';
  }

  @override
  String get epicyclesWaveValue =>
      'Circle and wave: the rotating point’s height traces a sine wave.';

  @override
  String get param4DSlice => '4D Slice';

  @override
  String get moduleTesseract => 'Tesseract';

  @override
  String get tesseractView => '4D view';

  @override
  String get tesseractWireframe => 'Tesseract wireframe';

  @override
  String get tesseractHypersphere => 'Hypersphere slice';

  @override
  String get tesseractSlicePosition => 'Slice position (w)';

  @override
  String tesseractAngle(String plane) {
    return '$plane rotation';
  }

  @override
  String get tesseractProjectionDistance => 'Projection distance (w)';

  @override
  String tesseractAxis(String axis) {
    return '$axis axis';
  }

  @override
  String tesseractRotationSummary(String angles) {
    return 'Rotation: $angles.';
  }

  @override
  String tesseractEmpty(double w) {
    final intl.NumberFormat wNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String wString = wNumberFormat.format(w);

    return 'Slice at w = $wString: empty. Move w between −1 and 1 to see a slice.';
  }

  @override
  String tesseractPoint(double w) {
    final intl.NumberFormat wNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String wString = wNumberFormat.format(w);

    return 'Slice at w = $wString: a point.';
  }

  @override
  String tesseractBall(double w, double radius) {
    final intl.NumberFormat wNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String wString = wNumberFormat.format(w);
    final intl.NumberFormat radiusNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String radiusString = radiusNumberFormat.format(radius);

    return 'Slice at w = $wString: a ball of radius $radiusString.';
  }

  @override
  String get tesseractLoading => 'Loading 4D geometry…';

  @override
  String get tesseractUnavailable =>
      '4D geometry could not load. Restart the app or reload the page to try again.';

  @override
  String get coastlineMeasure => 'Measure';

  @override
  String get coastlineTitle => 'Coastline ruler';

  @override
  String get coastlineShape => 'Reference shape';

  @override
  String get coastlineSnowflake => 'Koch snowflake';

  @override
  String get coastlineOpenCurve => 'Open Koch curve';

  @override
  String get coastlineReference =>
      'Compass steps on the reference curve. Lengths are in units of one base side.';

  @override
  String get coastlineRuler => 'Ruler length';

  @override
  String coastlineRulerValue(String ruler) {
    return 'Ruler length: $ruler';
  }

  @override
  String get coastlineLength => 'Measured length';

  @override
  String coastlineLengthValue(String length) {
    return 'Measured length: $length';
  }

  @override
  String coastlineEstimate(String estimate, String known) {
    return 'Dimension estimate: $estimate. Known: $known.';
  }

  @override
  String coastlineRange(int depth, String small, String large) {
    return 'Depth $depth · Ruler range: $small to $large';
  }

  @override
  String get coastlineChart => 'Log-log fit · Dimension = 1 − slope';

  @override
  String get coastlineLogRuler => 'ln(ruler length)';

  @override
  String get coastlineLogLength => 'ln(measured length)';

  @override
  String coastlineTableRow(String ruler, String length) {
    return 'Ruler length $ruler; measured length $length.';
  }

  @override
  String get coastlineLoading => 'Measuring the reference curve…';

  @override
  String get coastlineUnavailable =>
      'Could not load the measurement. Close Measure and reopen it to try again, or reload the app if the problem persists.';
}
