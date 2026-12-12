// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get moduleMilnorBrieskorn =>
      'Milnor — Órbita de Brieskorn (Inspirada)';

  @override
  String get milnorGpuOnly =>
      'Esta órbita inspirada requiere el renderizador de shaders. La vista CPU no es compatible; no se muestra una imagen sustituta.';

  @override
  String get appTitle => 'Fractal Forge';

  @override
  String get tabExplore => 'Explorar';

  @override
  String get gaussianWalk => 'Caminar';

  @override
  String get gaussianZoomIn => 'Acercar';

  @override
  String get gaussianZoomOut => 'Alejar';

  @override
  String get gaussianMapOnly =>
      'Mapa exacto acotado — caminar y buscar componentes aún no están disponibles.';

  @override
  String gaussianDomain(int bound) {
    return 'Dominio calculado B=$bound: −B ≤ a,b ≤ B; el exterior no está calculado';
  }

  @override
  String get gaussianComputing => 'Calculando primos exactos…';

  @override
  String gaussianReady(int count) {
    return 'Listo: $count primos exactos';
  }

  @override
  String get gaussianError =>
      'El cálculo falló. Reintenta o reduce el dominio.';

  @override
  String get gaussianBound => 'Semiancho del dominio B (1–128)';

  @override
  String get gaussianInvalidBound => 'Introduce un entero de 1 a 128.';

  @override
  String get gaussianCoordinates => 'Introduce coordenadas enteras a y b.';

  @override
  String get gaussianSelect => 'Seleccionar candidato';

  @override
  String get gaussianSetStart => 'Fijar inicio';

  @override
  String get gaussianStepLimit => 'Paso máximo al cuadrado';

  @override
  String get gaussianPlay => 'Reproducir crecimiento del radio';

  @override
  String get gaussianPause => 'Pausar crecimiento del radio';

  @override
  String get gaussianStep => 'Avanzar al candidato';

  @override
  String get gaussianUndo => 'Deshacer paso';

  @override
  String get gaussianResetPath => 'Reiniciar recorrido';

  @override
  String get gaussianBoundaryUnknown => ' · puede continuar fuera del límite';

  @override
  String get gaussianBoundaryContained => ' · sin contacto con el límite';

  @override
  String gaussianPathState(int steps, int size, String truncated) {
    return 'Recorrido: $steps pasos · componente: $size primos$truncated';
  }

  @override
  String gaussianRoot(int a, int b, int steps) {
    return 'Inicio: ($a, $b) · $steps pasos';
  }

  @override
  String gaussianCandidate(int a, int b, int norm, String state) {
    return 'Candidato: ($a, $b) · norma $norm · $state';
  }

  @override
  String get gaussianPrime => 'primo gaussiano';

  @override
  String get gaussianComposite => 'no es primo gaussiano';

  @override
  String get gaussianUncomputed => 'sin calcular — fuera del dominio';

  @override
  String get gaussianUnavailable =>
      'Los efectos, la comparación y Fourier solo están disponibles en Explorar.';

  @override
  String get gaussianAbout => 'Acerca de las matemáticas';

  @override
  String get gaussianMath =>
      'Fuera de los ejes, a+bi es primo cuando a²+b² es un primo ordinario. En un eje, la coordenada absoluta debe ser prima y congruente con 3 módulo 4. Se excluyen el origen y las unidades. Este mapa finito no certifica un teorema de fosos infinitos.';

  @override
  String get quaternionBack => 'Volver al mapa gaussiano';

  @override
  String get quaternionTitle => 'Rebanada de cuaterniones de norma prima';

  @override
  String quaternionDisclosure(int slice) {
    return 'Puntos enteros (a,b,c,d), −6 ≤ a,b,c ≤ 6 · d = $slice · N(q)=a²+b²+c²+d² es primo ordinario; solo la rebanada fija d.';
  }

  @override
  String quaternionSelected(int a, int b, int c, int d, int norm) {
    return 'Seleccionado ($a, $b, $c, $d) · norma $norm';
  }

  @override
  String quaternionWalkState(int steps, int size, int slice, String boundary) {
    return 'Recorrido: $steps pasos · componente $size · solo d=$slice fijo · $boundary';
  }

  @override
  String get quaternionBoundaryMayContinue => 'el límite puede continuar';

  @override
  String get quaternionBoundaryContained => 'componente dentro del límite';

  @override
  String quaternionStepLimit(int limit) {
    return 'Límite del paso al cuadrado: $limit';
  }

  @override
  String get quaternionStep => 'Avanzar';

  @override
  String get quaternionUndo => 'Deshacer paso';

  @override
  String get quaternionResetPath => 'Reiniciar recorrido';

  @override
  String get quaternionCapture => 'Capturar PNG';

  @override
  String get quaternionCaptureRequires3d =>
      'Cambia a la vista 3D para capturar el gráfico PNG.';

  @override
  String get quaternionCaptured => 'Vista de d fijo capturada como PNG';

  @override
  String get quaternionDecreaseSlice => 'Disminuir d fijo';

  @override
  String get quaternionIncreaseSlice => 'Aumentar d fijo';

  @override
  String get quaternionCoordinateList => 'Lista de coordenadas';

  @override
  String get quaternionView3d => 'Vista 3D';

  @override
  String get quaternionResetView => 'Restablecer vista';

  @override
  String get quaternionNormLegend =>
      'Leyenda de norma: se muestran las normas primas ordinarias · la rotación cambia la proyección, no la pertenencia';

  @override
  String get quaternionPointsSemantic =>
      'Puntos de cuaterniones de norma prima; usa las flechas para rotar y Lista de coordenadas para elegir puntos superpuestos';

  @override
  String get quaternionListSemantic =>
      'Coordenadas de cuaterniones de norma prima; activa una fila para previsualizar un punto';

  @override
  String get tabFavorites => 'Favoritos';

  @override
  String get tabSettings => 'Ajustes';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get catalogTitle => 'Catálogo de fractales';

  @override
  String get semanticExploreCatalog => 'Explorar catálogo';

  @override
  String get viewerBackToCatalog => 'Volver al catálogo';

  @override
  String get viewerAddToFavorites => 'Añadir a favoritos';

  @override
  String get viewerRemoveFromFavorites => 'Quitar de favoritos';

  @override
  String get autoExploreSaveView => 'Guardar esta vista';

  @override
  String get viewerAddedToFavorites => 'Añadido a favoritos';

  @override
  String get viewerRemovedFromFavorites => 'Quitado de favoritos';

  @override
  String get catalogFavoriteSaveFailed =>
      'No se pudo guardar el cambio en favoritos. Inténtalo de nuevo.';

  @override
  String get catalogStartHere => 'Empieza aquí';

  @override
  String get catalogRecent => 'Recientes';

  @override
  String get catalogAllDimensions => 'Todas las dimensiones';

  @override
  String catalogDimensionFilterLabel(String value) {
    return 'Filtro de dimensión: $value';
  }

  @override
  String get catalogDimensionFilterHint => 'Abre un menú';

  @override
  String get catalogSearchByNameFormulaOrFamily =>
      'Buscar por nombre, fórmula o familia';

  @override
  String get catalogNameFormulaOrFamily => 'Nombre, fórmula o familia';

  @override
  String get catalogSearchHint => 'Buscar fractales';

  @override
  String get catalogFavoritesEmpty =>
      'Aún no hay favoritos. Toca la estrella de un fractal para guardarlo aquí.';

  @override
  String get catalogRecentEmpty =>
      'Aún no has abierto ningún fractal. Los fractales que abras aparecerán aquí.';

  @override
  String get catalogGoToExplore => 'Ir a Explorar';

  @override
  String get catalogSearchEmpty =>
      'No hay fractales que coincidan con tu búsqueda.';

  @override
  String get catalogSearchSuggestion =>
      'Prueba con un nombre de familia, como Julia o Lyapunov.';

  @override
  String get catalogApproximatePreview =>
      'Vista previa aproximada; calidad reducida';

  @override
  String get catalogApproximatePreviewShort => 'Vista previa aproximada';

  @override
  String get catalogMathDetails => 'Fórmula y límites';

  @override
  String get actionClearSearch => 'Borrar búsqueda';

  @override
  String get catalogClearFilters => 'Limpiar todo';

  @override
  String catalogResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count resultados',
      one: '1 resultado',
    );
    return '$_temp0';
  }

  @override
  String get viewerTitle => 'Visor de fractales';

  @override
  String get semanticFractalCanvas => 'Lienzo fractal interactivo';

  @override
  String get controlsTitle => 'Controles';

  @override
  String get presetsTitle => 'Presets';

  @override
  String get batchExportTitle => 'Exportación por lote';

  @override
  String get batchExportAllPresets => 'Exportar todos los presets';

  @override
  String get batchExportPreparing => 'Preparando…';

  @override
  String get batchExportCancelling => 'Cancelando…';

  @override
  String get batchExportCancelled => 'Cancelado';

  @override
  String get batchExportDone => 'Listo';

  @override
  String batchExportPartial(int exported, int total) {
    return '$exported de $total exportados';
  }

  @override
  String batchExportGalleryCopyFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count imágenes no se copiaron a la galería (guardadas solo en la carpeta de la aplicación).',
      one:
          '$count imagen no se copió a la galería (guardada solo en la carpeta de la aplicación).',
    );
    return '$_temp0';
  }

  @override
  String get batchExportNoPresets => 'No hay presets para exportar.';

  @override
  String get batchExportSavedTo => 'Guardado en:';

  @override
  String get batchExportContactSheet => 'Hoja de contacto';

  @override
  String get batchExportCancel => 'Cancelar';

  @override
  String get actionClose => 'Cerrar';

  @override
  String get actionDismiss => 'Descartar';

  @override
  String get actionCancel => 'Cancelar';

  @override
  String get actionApply => 'Aplicar';

  @override
  String get builtInPresets => 'Incluidos';

  @override
  String get userPresets => 'Tus presets';

  @override
  String get loadingPresets => 'Cargando presets…';

  @override
  String get noUserPresets => 'Aún no tienes presets guardados.';

  @override
  String get presetsLoadFailed => 'No se pudieron cargar los presets.';

  @override
  String get savePreset => 'Guardar preset';

  @override
  String get presetNameHint => 'Nombre del preset';

  @override
  String get presetSaved => 'Preset guardado';

  @override
  String get presetNameRequired => 'Escribe un nombre para el preset.';

  @override
  String presetSaveFailed(Object error) {
    return 'No se pudo guardar el preset: $error';
  }

  @override
  String get sectionActions => 'Acciones';

  @override
  String get sectionParameters => 'Parámetros';

  @override
  String get sectionGlow => 'Brillo';

  @override
  String get glowEnable => 'Activar';

  @override
  String get glowStrength => 'Intensidad';

  @override
  String get glowSoftness => 'Suavidad';

  @override
  String get resetView => 'Restablecer vista';

  @override
  String get resetParams => 'Restablecer parámetros';

  @override
  String get randomize => 'Aleatorizar';

  @override
  String get kaleidoscopeEnable => 'Activar';

  @override
  String get kaleidoscopeSectors => 'Sectores';

  @override
  String get kaleidoscopeRotation => 'Rotar';

  @override
  String get kaleidoscopeMirror => 'Espejo';

  @override
  String get kaleidoscopeMirrorAlternate => 'Alternado';

  @override
  String get kaleidoscopeMirrorDouble => 'Doble';

  @override
  String get kaleidoscopeMirrorTriple => 'Triple';

  @override
  String get kaleidoscopeMirrorNone => 'Sin';

  @override
  String get exportTitle => 'Exportar';

  @override
  String get exportQuickPresets => 'Presets Rápidos';

  @override
  String get exportPresetSocial => 'Social';

  @override
  String get exportPresetHighQuality => 'Alta Calidad';

  @override
  String get exportPresetWeb => 'Web';

  @override
  String get exportPresetTransparent => 'Transparente';

  @override
  String get exportFormat => 'Formato';

  @override
  String get exportFormatHintPng =>
      'Calidad sin pérdida, soporta transparencia. Ideal para edición.';

  @override
  String get exportFormatHintJpg =>
      'Archivo más pequeño, excelente para compartir. Sin transparencia.';

  @override
  String get exportFormatHintWebp =>
      'WebP aún no se codifica; la exportación usa PNG de respaldo.';

  @override
  String get exportResolution => 'Resolución';

  @override
  String get exportWidth => 'Ancho';

  @override
  String get exportHeight => 'Alto';

  @override
  String get exportQuality => 'Calidad';

  @override
  String get exportAdvancedOptions => 'Opciones Avanzadas';

  @override
  String get exportTransparentBg => 'Fondo Transparente';

  @override
  String get exportTransparentBgHint =>
      'Eliminar el fondo para usar como superposición';

  @override
  String get exportEmbedMetadata => 'Incluir Metadatos';

  @override
  String get exportEmbedMetadataHint =>
      'Incluir los parámetros del fractal en el archivo';

  @override
  String get exportWatermark => 'Marca de agua';

  @override
  String get exportWatermarkHint =>
      'Añade una pequeña etiqueta @FractalForge en la esquina';

  @override
  String get exportQuoteOverlay => 'Texto superpuesto';

  @override
  String get exportQuoteOverlayHint =>
      'El texto se exporta invirtiendo cada píxel del glifo sobre el fractal.';

  @override
  String get exportQuoteOverlayPlaceholder => 'Escribe una cita para centrarla';

  @override
  String get textOverlayTitle => 'Texto superpuesto';

  @override
  String get textOverlaySubtitle =>
      'Añade un texto breve sobre la imagen fractal renderizada.';

  @override
  String get tooltipTextOverlayOn =>
      'Texto superpuesto activado. Mantén presionado para editar.';

  @override
  String get tooltipTextOverlayOff =>
      'Texto superpuesto desactivado. Toca para añadir texto.';

  @override
  String get exportScreenResolution => 'Tamaño de pantalla';

  @override
  String get exportSummary => 'Resumen de Exportación';

  @override
  String get exportNow => 'Exportar Ahora';

  @override
  String get exportPng => 'PNG';

  @override
  String get exportTransparentPng => 'PNG transparente';

  @override
  String exportFailed(Object error) {
    return 'Error al exportar: $error';
  }

  @override
  String get exportSaved => 'Exportación guardada';

  @override
  String get exportSavedAppFolderOnly =>
      'Guardado solo en la carpeta de la aplicación.';

  @override
  String get exportSavedAppFolderOnlyShareFailed =>
      'Guardado solo en la carpeta de la aplicación. No se abrió el menú para compartir.';

  @override
  String get exporting => 'Exportando...';

  @override
  String get actionRetry => 'Reintentar';

  @override
  String get actionOpenSettings => 'Abrir ajustes';

  @override
  String get share => 'Compartir';

  @override
  String get loadingShaders => 'Cargando shaders...';

  @override
  String get moduleMandelbrot => 'Mandelbrot';

  @override
  String get moduleJulia => 'Julia';

  @override
  String get moduleFibonacciComplexJulia => 'Julia de Fibonacci de grado primo';

  @override
  String get fibonacciComplexLegend =>
      'H_c(z,w) = (zw+c,z), c fijo; estado inicial (z,w) = (p,p). C² tiene cuatro coordenadas reales; esta sección inicial 2D no es invariante. Tras k actualizaciones, la primera coordenada tiene grado F(k+2). Dorado: escape con grado primo (k=1: 2; k=2: 3; k=3: 5; k=5: 13). Azul: otros pasos de escape. Oscuro: sin escape en N, no demuestra acotación. Magenta: resultado numérico sin resolver, siempre opaco. Ambos módulos deben superar R=max(2+|c|, radio de escape); las comparaciones flotantes no son demostraciones. Un índice primo no basta: F19 = 4181 = 37 × 113. Los acentos primos están siempre activos; estas bandas discretas fijas no usan suavizado cuadrático.';

  @override
  String get fibonacciComplexCpuTransparencyUnavailable =>
      'El PNG transparente de Fibonacci requiere un renderizador GPU operativo. La salida CPU solo tiene RGB. Elige una exportación opaca o cambia a GPU.';

  @override
  String get moduleBurningShip => 'Barco ardiente';

  @override
  String get modulePhoenix => 'Fénix';

  @override
  String get moduleMandelbulb => 'Mandelbulb';

  @override
  String get numberWalls => 'Muros numéricos';

  @override
  String get numberWallSource => 'Secuencia';

  @override
  String get numberWallPrime => 'Módulo primo';

  @override
  String get numberWallColumns => 'Columnas';

  @override
  String get numberWallRows => 'Filas';

  @override
  String get numberWallOrigin => 'Origen de columna';

  @override
  String get numberWallColorMode => 'Color de celda';

  @override
  String get numberWallWindows => 'Ventanas binarias';

  @override
  String get numberWallPrimeHint =>
      'Introduce dígitos decimales y aplícalos para verificar que sea primo.';

  @override
  String get numberWallApplyPrime => 'Aplicar primo verificado';

  @override
  String get numberWallCheckingPrime => 'Verificando primalidad exacta…';

  @override
  String get numberWallPrimeApplied => 'Se aplicó el número primo verificado.';

  @override
  String get numberWallPrimeUnverified =>
      'No se pudo verificar; se conserva el valor anterior.';

  @override
  String get numberWallPrimeInvalid =>
      'Primo no válido; se conserva el valor anterior.';

  @override
  String get numberWallVerifying => 'Verificando módulo…';

  @override
  String get numberWallComputing => 'Calculando muro exacto de campo finito…';

  @override
  String get numberWallVerificationFailed =>
      'No se pudieron verificar los parámetros del muro numérico.';

  @override
  String get numberWallRetainedUnverified =>
      'Módulo sin verificar; se conserva el muro exacto anterior.';

  @override
  String get numberWallRetainedInvalid =>
      'Módulo primo no válido; se conserva el muro exacto anterior.';

  @override
  String get numberWallRetainedOrigin =>
      'El origen de columna es demasiado pequeño; se conserva el muro anterior.';

  @override
  String get numberWallCancelled =>
      'Verificación cancelada; se conserva el muro anterior.';

  @override
  String get numberWallContinue => 'Continuar verificando';

  @override
  String get numberWallExactCanvas =>
      'Campo entero exacto · Visualización Canvas';

  @override
  String get numberWallExactSampler =>
      'Campo entero exacto · Visualización GPU';

  @override
  String get numberWallGpuUnavailable =>
      'Visualización GPU no disponible; elige Auto o CPU.';

  @override
  String numberWallCell(
    Object row,
    Object column,
    Object prime,
    Object residue,
    Object divisibility,
  ) {
    return 'Celda m=$row, n=$column, p=$prime, residuo=$residue. $divisibility';
  }

  @override
  String get numberWallDivisible => 'Divisible por p';

  @override
  String get numberWallNonzero => 'No divisible por p';

  @override
  String get numberWallForeground => 'Color de no ceros';

  @override
  String get numberWallZero => 'Color de ceros';

  @override
  String get numberWallBackground => 'Color de fondo';

  @override
  String get numberWallGrid => 'Líneas de cuadrícula';

  @override
  String get numberWallRandomizeModulus =>
      'Aleatorizar módulo (solo primos verificados)';

  @override
  String get numberWallSeed => 'Semilla aleatoria';

  @override
  String get numberWallUndo => 'Deshacer aleatorización';

  @override
  String get numberWallReplay => 'Repetir semilla';

  @override
  String get numberWallColorHex => 'Hexadecimal RGB (RRGGBB)';

  @override
  String get numberWallUnsupportedTools =>
      'Muro exacto estático: animación, bucles, música y efectos visuales no disponibles.';

  @override
  String get numberWallResidues => 'Residuos';

  @override
  String get numberWallSignedPagoda => 'Pagoda con signo';

  @override
  String get numberWallRook => 'Torre';

  @override
  String get numberWallThueMorse => 'Thue–Morse';

  @override
  String get numberWallRudinShapiro => 'Rudin–Shapiro';

  @override
  String get numberWallFibonacci => 'Fibonacci';

  @override
  String get numberWallSquares => 'Cuadrados';

  @override
  String get dimension2d => '2D';

  @override
  String get dimension3d => '3D';

  @override
  String get dimensionKaleidoscope => 'Kaleidoscopio';

  @override
  String get paramIterations => 'Iteraciones';

  @override
  String get moduleFeedbackLoop => 'Bucle de realimentación';

  @override
  String get feedbackRotation => 'Rotación por fotograma (°)';

  @override
  String get feedbackScale => 'Escala por fotograma';

  @override
  String get feedbackOffsetX =>
      'Desplazamiento horizontal (fracción del ancho)';

  @override
  String get feedbackOffsetY => 'Desplazamiento vertical (fracción del alto)';

  @override
  String get feedbackHue => 'Cambio de tono por fotograma (°)';

  @override
  String get feedbackDecay => 'Atenuación por fotograma';

  @override
  String get feedbackSeed => 'Forma de la semilla';

  @override
  String get feedbackDot => 'Punto';

  @override
  String get feedbackRing => 'Anillo';

  @override
  String get feedbackLine => 'Línea';

  @override
  String get feedbackTunnel => 'Túnel';

  @override
  String get feedbackBloom => 'Floración';

  @override
  String get feedbackStep => 'Avanzar';

  @override
  String get feedbackReset => 'Reiniciar bucle';

  @override
  String feedbackFrame(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Fotograma $countString';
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

    return 'Rotación $rotationString°, escala $scaleString, atenuación $decayString, desplazamiento $offsetXString horizontal y $offsetYString vertical, cambio de tono $hueString°, semilla $seed';
  }

  @override
  String get feedbackReducedMotion =>
      'El movimiento reducido está activado. Usa Avanzar para ver el siguiente fotograma.';

  @override
  String get feedbackRenderFailed =>
      'No se pudo dibujar el fotograma. Reinicia el bucle y prueba Avanzar.';

  @override
  String get langtonAntRule => 'Regla de giro (L/R)';

  @override
  String get langtonAntInvalidRule =>
      'Introduce entre 2 y 20 letras, solo L o R.';

  @override
  String get langtonAntComputing => 'Calculando la cuadrícula de la hormiga…';

  @override
  String langtonAntBoundary(int steps) {
    return 'Se detuvo en el paso $steps: llegó al límite de la cuadrícula.';
  }

  @override
  String langtonAntCurrentStep(int steps) {
    return 'Paso actual: $steps';
  }

  @override
  String get paramSteps => 'Pasos';

  @override
  String get paramBailout => 'Escape';

  @override
  String get paramPower => 'Potencia';

  @override
  String get paramColorScheme => 'Esquema de color';

  @override
  String get paramFractalType => 'Tipo de fractal';

  @override
  String get paramJuliaCReal => 'Julia C (Real)';

  @override
  String get paramJuliaCImag => 'Julia C (Imag)';

  @override
  String get paramPhoenixCReal => 'Fénix C (Real)';

  @override
  String get paramPhoenixCImag => 'Fénix C (Imag)';

  @override
  String get paramPhoenixP => 'Fénix P (Memoria)';

  @override
  String get paramOpacity => 'Opacidad';

  @override
  String get paramLockOverlay => 'Bloquear superposición';

  @override
  String get paramTransparentBg => 'Fondo transparente';

  @override
  String get fractalSection2d => '2D';

  @override
  String get fractalSection3d => '3D';

  @override
  String get colorSculptural => 'Escultural';

  @override
  String get colorFire => 'Fuego';

  @override
  String get colorOcean => 'Océano';

  @override
  String get colorPsychedelic => 'Psicodélico';

  @override
  String get colorGrayscale => 'Escala de grises';

  @override
  String get colorPhoenix => 'Fénix';

  @override
  String get fractalTypeMandelbulb => 'Mandelbulb';

  @override
  String get fractalTypeMandelbox => 'Mandelbox';

  @override
  String get fractalTypeJulia => 'Julia';

  @override
  String get fractalTypeSierpinski => 'Sierpinski';

  @override
  String get tooltipOpenControls => 'Controles';

  @override
  String get tooltipOpenPresets => 'Presets';

  @override
  String get tooltipExport => 'Exportar';

  @override
  String get viewerActionsMenu => 'Acciones del visor';

  @override
  String get tooltipWallpaper => 'Establecer como Fondo';

  @override
  String get tooltipResetViewWithParams =>
      'Restablecer vista. Mantén presionado para restablecer parámetros';

  @override
  String get tooltipIncreaseIterationsWithDecrease =>
      'Iteraciones +. Mantén presionado para −';

  @override
  String get tooltipColorSchemeWithPalette =>
      'Esquema de color. Mantén presionado para paleta';

  @override
  String get tooltipRandomizePaletteWithSettings =>
      'Aleatorizar paleta. Mantén presionado para ajustes de paleta';

  @override
  String get tooltipQuickSaveWithOptions =>
      'Guardar imagen. Mantén presionado para ver las opciones de guardado y uso compartido';

  @override
  String get tooltipKaleidoscopeOn => 'Kaleidoscopio activado';

  @override
  String get tooltipKaleidoscopeOff => 'Kaleidoscopio desactivado';

  @override
  String get tooltipCameraLooper => 'Bucle de cámara';

  @override
  String get tooltipPlayLooper => 'Reproducir bucle de cámara';

  @override
  String get tooltipPauseLooper => 'Pausar bucle de cámara';

  @override
  String get tooltipFourierOn => 'Vista de Fourier activada';

  @override
  String get tooltipFourierOff => 'Vista de Fourier desactivada';

  @override
  String get fourierOptionsDescription =>
      'Muestra el fractal actual en los dominios espacial y de frecuencia.';

  @override
  String get fourierSettingsTitle => 'Vista de Fourier';

  @override
  String get fourierDisplay => 'Visualización';

  @override
  String get fourierSplit => 'Dividida';

  @override
  String get fourierSpectrum => 'Espectro';

  @override
  String get fourierResolution => 'Resolución';

  @override
  String get fourierResolutionAuto => 'Automática';

  @override
  String get fourierWindowHann => 'Aplicar ventana a la imagen (Hann)';

  @override
  String get fourierRemoveDc => 'Eliminar nivel promedio (DC)';

  @override
  String get fourierOpenLab => 'Abrir Laboratorio de Incertidumbre Fractal';

  @override
  String get fourierSpatialUnitsNote =>
      'Las frecuencias espaciales son ciclos por vista, no hercios.';

  @override
  String get fourierFiniteDisclaimer =>
      'Experimento numérico finito, no una demostración matemática.';

  @override
  String get fourierUnavailable => 'El análisis de Fourier no está disponible';

  @override
  String get fourierUpdatingSpectrum => 'Actualizando el espectro…';

  @override
  String get fourierFrameUnavailable =>
      'Espectro no disponible para este fotograma';

  @override
  String get fourierFrameUnavailableRetained =>
      'El espectro no está disponible para el fotograma actual. Se muestra el último resultado disponible.';

  @override
  String get fourierSpectrumSemantic => 'Espectro de Fourier';

  @override
  String get fourierLowPower => 'potencia de baja frecuencia';

  @override
  String get fourierMidPower => 'potencia de frecuencia media';

  @override
  String get fourierHighPower => 'potencia de alta frecuencia';

  @override
  String get fourierDominantVariation => 'Eje dominante de energía de Fourier';

  @override
  String get fourierNoStrongDirectionalAxis =>
      'No se detectó un eje direccional fuerte';

  @override
  String get fourierOrientationHorizontal => 'horizontal';

  @override
  String get fourierOrientationVertical => 'vertical';

  @override
  String get fourierOrientationDiagonal => 'diagonal';

  @override
  String get fourierDegrees => 'grados';

  @override
  String get fourierAt => 'a';

  @override
  String get fourierPercent => 'por ciento';

  @override
  String get fourierEntropy => 'entropía espectral';

  @override
  String get fourierFlatness => 'planitud espectral';

  @override
  String get fourierAnisotropy => 'anisotropía';

  @override
  String get fourierFlux => 'flujo espectral';

  @override
  String get fourierViewportAnalysis =>
      'Análisis numérico finito del campo base de la vista actual.';

  @override
  String get fourierBaseFieldNote =>
      'El análisis reproduce el campo base efectivo del renderizador visible. Se excluyen los efectos de fluido, transformación, celebración y la interfaz.';

  @override
  String get compareDivider => 'Divisor de comparación';

  @override
  String get fourierSpatialPane => 'Campo base espacial renderizado';

  @override
  String get fourierSpectrumPane => 'Magnitud de Fourier muestreada';

  @override
  String get uncertaintyLabTitle => 'Laboratorio de incertidumbre fractal';

  @override
  String get uncertaintyLabIntro =>
      'Estima cuánto puede permanecer concentrada una señal finita en las máscaras espaciales y de Fourier seleccionadas. Las coordenadas del espectro son frecuencias de una cuadrícula finita, no hercios audibles.';

  @override
  String get uncertaintyExperiment => 'Experimento';

  @override
  String get uncertaintyProductDust => 'Polvo producto de tercios medios';

  @override
  String get uncertaintySierpinski => 'Alfombra de Sierpiński';

  @override
  String get uncertaintyOrthogonalLines => 'Par de líneas ortogonales';

  @override
  String get uncertaintyLineObstruction =>
      'Obstrucción conocida por líneas ortogonales';

  @override
  String get uncertaintyLineObstructionExplanation =>
      'La porosidad en bolas por sí sola no excluye corredores rectos de frecuencia. El teorema de Cohen en dimensiones superiores supone porosidad en bolas del espacio físico y porosidad en líneas del espacio de frecuencias a través de las escalas relevantes.';

  @override
  String get uncertaintyRecursionDepth => 'Profundidad de recursión';

  @override
  String get uncertaintyBaseGrid => 'Cuadrícula de base 3';

  @override
  String get uncertaintySpatialMask => 'Máscara espacial X';

  @override
  String get uncertaintyFourierMask => 'Máscara de Fourier Y';

  @override
  String get uncertaintyOccupiedCells => 'celdas ocupadas';

  @override
  String get uncertaintyTotalCells => 'celdas totales';

  @override
  String get uncertaintyEstimating => 'Estimando…';

  @override
  String get uncertaintyRun => 'Ejecutar experimento finito';

  @override
  String get uncertaintyUnavailable => 'Experimento no disponible';

  @override
  String get uncertaintyEstimatedNorm =>
      'Norma de Fourier restringida estimada';

  @override
  String get uncertaintyRetainedEnergy => 'Energía máxima retenida estimada';

  @override
  String get uncertaintyWorstLeakage => 'Fuga mínima estimada';

  @override
  String get uncertaintyHilbertSchmidt => 'Cota de Hilbert–Schmidt';

  @override
  String get uncertaintyConvergenceResidual => 'Residuo de convergencia';

  @override
  String get uncertaintyAfterIterations => 'después de iteraciones';

  @override
  String get uncertaintyConverged => 'convergió';

  @override
  String get uncertaintyNotConverged => 'no convergió';

  @override
  String get uncertaintyFiniteEstimate => 'Estimación empírica finita.';

  @override
  String get shareToSocialTargets => 'Compartir en X / Reddit';

  @override
  String get tooltipShareImage => 'Compartir imagen';

  @override
  String get wallpaperTitle => 'Fondo de pantalla';

  @override
  String get wallpaperAndroidNote =>
      'Exporta a la resolución nativa del dispositivo y lo establece como fondo.';

  @override
  String get wallpaperIosNote =>
      'iOS no permite que las apps establezcan el fondo directamente. Guardaremos la imagen en Fotos para que la configures desde ahí.';

  @override
  String get wallpaperTarget => 'Destino';

  @override
  String get wallpaperTargetHome => 'Inicio';

  @override
  String get wallpaperTargetLock => 'Bloqueo';

  @override
  String get wallpaperTargetBoth => 'Ambos';

  @override
  String get wallpaperPresets => 'Presets';

  @override
  String get wallpaperPresetPlain => 'Normal';

  @override
  String get wallpaperPresetHome => 'Optimizado (Inicio)';

  @override
  String get wallpaperPresetLock => 'Optimizado (Bloqueo)';

  @override
  String get wallpaperSaveCopy => 'Guardar una copia';

  @override
  String get wallpaperSaveCopySubtitle =>
      'También guarda una copia en tu galería.';

  @override
  String get wallpaperApply => 'Aplicar';

  @override
  String get wallpaperApplied => 'Fondo listo';

  @override
  String get wallpaperSavedToPhotos => 'Guardado en Fotos';

  @override
  String get wallpaperFailed => 'No se pudo aplicar el fondo';

  @override
  String get wallpaperAppliedCopyFailed =>
      'Fondo listo, pero no se pudo guardar la copia';

  @override
  String get wallpaperCopySavedAppFolderOnly =>
      'La copia se guardó solo en la carpeta de la aplicación.';

  @override
  String wallpaperFailedWithError(Object error) {
    return 'No se pudo aplicar el fondo: $error';
  }

  @override
  String get presetDefault => 'Predeterminado';

  @override
  String get presetClassic => 'Clásico';

  @override
  String get presetSoftGlow => 'Brillo suave';

  @override
  String get presetPsychedelic => 'Psicodélico';

  @override
  String get presetDeepBloom => 'Floración profunda';

  @override
  String get tooltipExpand => 'Expandir';

  @override
  String get tooltipCollapse => 'Contraer';

  @override
  String get tooltipPreviousParameter => 'Parámetro anterior';

  @override
  String get tooltipNextParameter => 'Parámetro siguiente';

  @override
  String get errorOverlayNotReady => 'Superposición no lista';

  @override
  String get errorCameraNotReady => 'Cámara no lista';

  @override
  String get shaderLoadFailed => 'Error al cargar el shader';

  @override
  String get contextMenuResetView => 'Restablecer vista';

  @override
  String get contextMenuOpenControls => 'Abrir controles';

  @override
  String get contextMenuOpenPresets => 'Abrir presets';

  @override
  String get contextMenuRandomize => 'Aleatorizar';

  @override
  String get contextMenuExport => 'Exportar';

  @override
  String get gestureDoubleTapReset => 'Vista restablecida';

  @override
  String get exportActionSaveImage => 'Guardar imagen';

  @override
  String get exportActionSaveAndShare => 'Guardar y compartir';

  @override
  String get exportSaveLocationHint =>
      'Se guarda en Imágenes/FractalForge. No requiere permiso de almacenamiento.';

  @override
  String get exportFormatFallbackPng => 'PNG de respaldo';

  @override
  String get exportSavedShareFailed =>
      'Exportación guardada. No se abrió compartir; intenta compartir la imagen guardada desde Fotos.';

  @override
  String get accessibilityTitle => 'Accesibilidad';

  @override
  String get accessibilityHighContrast => 'Alto Contraste';

  @override
  String get accessibilityHighContrastHint =>
      'Usar colores brillantes con máximo contraste';

  @override
  String get accessibilityReducedMotion => 'Reducir Movimiento';

  @override
  String get accessibilityReducedMotionHint =>
      'Minimizar animaciones y transiciones';

  @override
  String get accessibilityLargeTargets => 'Objetivos Táctiles Grandes';

  @override
  String get accessibilityLargeTargetsHint =>
      'Aumentar el tamaño de los elementos interactivos';

  @override
  String get accessibilityZoomButtons => 'Botones de zoom';

  @override
  String get accessibilityZoomButtonsHint =>
      'Mostrar botones para acercar y alejar en el visor de fractales';

  @override
  String get accessibilityZoomSizeComparison =>
      'Comparación de tamaños al ampliar';

  @override
  String get accessibilityZoomSizeComparisonHint =>
      'Compara la vista 2D con tamaños conocidos, suponiendo que la vista inicial mide un metro de ancho.';

  @override
  String viewerZoomPower(String exponent) {
    return '10$exponent×';
  }

  @override
  String viewerZoomPowerSpoken(int exponent) {
    return 'Aumento de alrededor de 10 elevado a $exponent.';
  }

  @override
  String viewerZoomSizeComparison(String size) {
    String _temp0 = intl.Intl.selectLogic(size, {
      'metre': 'un metro de ancho',
      'tenCentimetres': 'el ancho de diez centímetros en una regla',
      'centimetre': 'el ancho de un centímetro en una regla',
      'millimetre':
          'el ancho del espacio entre dos marcas de milímetro en una regla',
      'hair': 'el grosor de un cabello humano',
      'redBloodCell': 'el ancho de un glóbulo rojo',
      'bacterium': 'el ancho de una bacteria',
      'influenzaVirus': 'el ancho de un virus de la gripe',
      'antibody': 'el ancho de un anticuerpo',
      'glucoseMolecule': 'el ancho de una molécula de glucosa',
      'hydrogenAtom': 'el ancho de un átomo de hidrógeno',
      'tenthOfAtom': 'una décima parte del ancho de un átomo de hidrógeno',
      'other': 'una centésima parte del ancho de un átomo de hidrógeno',
    });
    return 'Si la vista inicial midiera un metro de ancho, esta vista tendría aproximadamente $_temp0.';
  }

  @override
  String get accessibilityScreenReaderActive =>
      'El lector de pantalla está activo';

  @override
  String get accessibilitySystemReducedMotion =>
      'El movimiento reducido está activado en el sistema';

  @override
  String get accessibilitySystemHighContrast =>
      'El alto contraste está activado en el sistema';

  @override
  String get soundEffectsTitle => 'Efectos de Sonido';

  @override
  String get soundEffectsEnabled => 'Sonidos de Interfaz';

  @override
  String get soundEffectsEnabledHint =>
      'Reproducir sonidos sutiles para toques y transiciones';

  @override
  String get soundEffectsVolume => 'Volumen';

  @override
  String get semanticFractalViewer =>
      'Visor de fractales interactivo. Pellizca para acercar, arrastra para desplazar.';

  @override
  String semanticFractalCard(Object name, Object dimension) {
    return 'Fractal $name, $dimension';
  }

  @override
  String semanticFractalCardStartHere(String name, String dimension) {
    return 'Fractal $name, $dimension, en Empieza aquí';
  }

  @override
  String semanticSlider(Object label, Object value, Object min, Object max) {
    return 'Control deslizante $label. Valor actual: $value. Mínimo: $min, Máximo: $max';
  }

  @override
  String get semanticNavExplore =>
      'Pestaña Explorar. Navegar por el catálogo de fractales.';

  @override
  String get semanticBackButton => 'Volver a la pantalla anterior';

  @override
  String get semanticCloseButton => 'Cerrar este diálogo';

  @override
  String get semanticSearchField => 'Buscar fractales por nombre';

  @override
  String get semanticExportButton => 'Exportar el fractal actual como imagen';

  @override
  String get semanticControlsButton =>
      'Abrir controles de parámetros del fractal';

  @override
  String get semanticPresetsButton => 'Abrir presets guardados';

  @override
  String get semanticRandomizeButton =>
      'Aleatorizar todos los parámetros del fractal';

  @override
  String get semanticResetViewButton =>
      'Restablecer la vista a la posición predeterminada';

  @override
  String get semanticResetParamsButton =>
      'Restablecer todos los parámetros a sus valores predeterminados';

  @override
  String semanticZoomLevel(Object percent) {
    return 'Nivel de zoom: $percent por ciento';
  }

  @override
  String get semanticLoadingShaders =>
      'Cargando shaders de fractales, por favor espere';

  @override
  String semanticExportProgress(Object percent) {
    return 'Exportando imagen, $percent por ciento completado';
  }

  @override
  String announceFractalLoaded(Object name) {
    return 'Fractal $name cargado';
  }

  @override
  String announcePresetApplied(Object name) {
    return 'Preset $name aplicado';
  }

  @override
  String get announceExportComplete => 'Exportación completada';

  @override
  String get announceViewReset =>
      'Vista restablecida a los valores predeterminados';

  @override
  String get announceParamsRandomized => 'Parámetros aleatorizados';

  @override
  String get semanticSplashScreen =>
      'Pantalla de presentación de Fractal Forge';

  @override
  String get splashTagline => 'Explora patrones matemáticos infinitos';

  @override
  String semanticOnboardingProgress(Object step, Object total) {
    return 'Progreso de incorporación, paso $step de $total';
  }

  @override
  String get tooltipExitFullscreen => 'Salir de pantalla completa';

  @override
  String get announceEnteredFullscreen => 'Pantalla completa activada';

  @override
  String get announceExitedFullscreen => 'Pantalla completa desactivada';

  @override
  String get shareViewLinkTitle => 'Compartir enlace interactivo';

  @override
  String get shareViewLinkDescription =>
      'Envía una vista interactiva que se puede abrir y explorar. Para compartir una imagen, usa Exportar imagen.';

  @override
  String get shareViewLinkCopy => 'Copiar enlace';

  @override
  String get shareViewLinkShare => 'Compartir enlace';

  @override
  String shareViewLinkFailed(String action, String error) {
    return 'No se pudo completar «$action»: $error';
  }

  @override
  String get shareViewLinkPreviewUnavailable => 'Vista previa no disponible';

  @override
  String get shareFullLinkShow => 'Mostrar enlace completo';

  @override
  String get shareFullLinkHide => 'Ocultar enlace completo';

  @override
  String get shareTitle => 'Compartir Fractal';

  @override
  String shareSubtitle(Object fractalName) {
    return '¡Mira este fractal $fractalName que creé!';
  }

  @override
  String get tooltipShare => 'Compartir';

  @override
  String get shareExportTitle => 'Compartir y exportar';

  @override
  String get shareLinkAction => 'Copiar enlace de la vista';

  @override
  String get actionCopy => 'Copiar';

  @override
  String get actionShare => 'Compartir';

  @override
  String get linkCopied => 'Enlace copiado al portapapeles';

  @override
  String shareMessage(Object fractalName, Object link) {
    return '¡Mira este fractal $fractalName! $link';
  }

  @override
  String shareSubject(Object fractalName) {
    return 'Fractal $fractalName - Flutter Fractals';
  }

  @override
  String get videoExportTitle => 'Exportar Video';

  @override
  String get videoPresetQuickGif => 'GIF Rápido';

  @override
  String get videoPresetSocial => 'Redes Sociales';

  @override
  String get videoPresetHighQuality => 'Alta Calidad';

  @override
  String get videoPresetLoop => 'GIF en Bucle';

  @override
  String get videoTabAnimation => 'Animación';

  @override
  String get videoTabQuality => 'Calidad';

  @override
  String get videoTabAdvanced => 'Avanzado';

  @override
  String get videoAnimationType => 'Tipo de Animación';

  @override
  String get videoDuration => 'Duración';

  @override
  String get videoFrames => 'cuadros';

  @override
  String get videoZoomFactor => 'Factor de Zoom';

  @override
  String get videoEasing => 'Suavizado';

  @override
  String get videoParameterSweep => 'Barrido de Parámetro';

  @override
  String get videoSelectParameter => 'Seleccionar Parámetro';

  @override
  String get videoSweepStart => 'Valor Inicial';

  @override
  String get videoSweepEnd => 'Valor Final';

  @override
  String get videoPingPong => 'Ping-Pong';

  @override
  String get videoPingPongHint => 'Animar de vuelta al valor inicial';

  @override
  String get videoFormat => 'Formato';

  @override
  String get videoResolution => 'Resolución';

  @override
  String get videoFrameRate => 'Cuadros por Segundo';

  @override
  String get videoQualityPreset => 'Calidad';

  @override
  String get videoLoop => 'Bucle';

  @override
  String get videoLoopHint => 'Repetir animación continuamente';

  @override
  String get videoWatermark => 'Agregar Marca de Agua';

  @override
  String get videoWatermarkHint => 'Agregar marca \'Flutter Fractals\'';

  @override
  String get videoEstimatedOutput => 'Salida Estimada';

  @override
  String get videoTotalFrames => 'Total de Cuadros';

  @override
  String get videoEstimatedSize => 'Tamaño Est. del Archivo';

  @override
  String get videoExportNow => 'Exportar Video';

  @override
  String get videoExporting => 'Exportando video...';

  @override
  String videoExportProgress(Object current, Object total) {
    return 'Renderizando cuadro $current de $total';
  }

  @override
  String get videoExportComplete => 'Video exportado exitosamente';

  @override
  String videoExportFailed(Object error) {
    return 'Exportación de video fallida: $error';
  }

  @override
  String get tooltipExportVideo => 'Exportar Video';

  @override
  String get tooltipOpenHistory => 'Historial';

  @override
  String get autoPilotAlignmentLabel =>
      'Piloto automático en pausa. Alinea el zoom con la retícula central.';

  @override
  String get autoExploreTitle => 'Auto-Explorar';

  @override
  String get autoExploreSubtitle =>
      'Descubre automáticamente áreas interesantes';

  @override
  String get autoExplorePausedUserCorrection =>
      'El piloto automático está en pausa mientras ajustas la vista.';

  @override
  String get autoExploreZoomOnlyDescription =>
      'Auto-Explorar se desplaza hacia las zonas con más detalle en fractales 2D. En 3D, solo ajusta el zoom.';

  @override
  String get autoExploreMiniCopyTitle => 'Sumergirse en una copia en miniatura';

  @override
  String get autoExploreMiniCopyUnavailable =>
      'No se pudo planificar la inmersión en una copia en miniatura. Aleja la vista y vuelve a intentarlo o desactiva esta opción.';

  @override
  String get autoExploreContinueTitle => 'Continuar al siguiente fractal';

  @override
  String get autoExploreContinueSubtitle =>
      'Explora un fractal aleatorio después de cada inmersión.';

  @override
  String get autoExploreTourLength => 'Duración del recorrido';

  @override
  String get autoExploreEndlessTour => 'Sin fin';

  @override
  String get autoExploreTourFinished => 'Recorrido terminado';

  @override
  String get autoExploreContinueTour => 'Continuar';

  @override
  String get actionResume => 'Reanudar';

  @override
  String get tooltipStartExplore => 'Iniciar auto-exploración';

  @override
  String get tooltipPauseExplore => 'Pausar auto-exploración';

  @override
  String get statusIdle => 'Listo para explorar';

  @override
  String get statusPaused => 'Pausado';

  @override
  String get statusExploring => 'Explorando...';

  @override
  String get speedLabel => 'Velocidad';

  @override
  String get speedSlow => 'Lento';

  @override
  String get speedFast => 'Rápido';

  @override
  String get actionPlay => 'Reproducir';

  @override
  String get actionPause => 'Pausar';

  @override
  String get actionStop => 'Detener';

  @override
  String get historyTitle => 'Historial';

  @override
  String historyPosition(Object current, Object total) {
    return '$current de $total';
  }

  @override
  String get historyGoBack => 'Atrás';

  @override
  String get historyGoForward => 'Adelante';

  @override
  String get historyTabHistory => 'Historial';

  @override
  String get historyTabFavorites => 'Favoritos';

  @override
  String get historyEmptyTitle => 'Sin historial';

  @override
  String get historyEmptySubtitle =>
      'Explora fractales para construir tu historial';

  @override
  String get favoritesEmptyTitle => 'Sin favoritos';

  @override
  String get favoritesEmptySubtitle =>
      'Guarda tus vistas favoritas para acceder rápidamente';

  @override
  String get saveFavoriteTitle => 'Guardar Favorito';

  @override
  String get favoritePlaceholder => 'Nombre para esta vista';

  @override
  String get buttonCancel => 'Cancelar';

  @override
  String get buttonSave => 'Guardar';

  @override
  String get renameFavoriteTitle => 'Renombrar Favorito';

  @override
  String get deleteFavoriteTitle => 'Eliminar Favorito';

  @override
  String deleteFavoriteMessage(Object name) {
    return '¿Eliminar \"$name\"? Esto no se puede deshacer.';
  }

  @override
  String get buttonDelete => 'Eliminar';

  @override
  String get alreadyFavorite => 'Ya guardado';

  @override
  String get saveAsFavorite => 'Guardar como favorito';

  @override
  String get disable3dMessage =>
      'Los fractales 3D están desactivados en este dispositivo.\n(La carga del shader Mandelbulb se detiene.)';

  @override
  String get deepZoomCpuFallback => 'Zoom profundo — toca para precisión CPU';

  @override
  String get rendererAuto => 'Preferencia de renderizado: Automático';

  @override
  String get rendererCpu => 'Preferencia de renderizado: Solo CPU';

  @override
  String get rendererGpu => 'Preferencia de renderizado: Solo GPU (depuración)';

  @override
  String get tooltipGpuDebug => 'Informe de depuración GPU';

  @override
  String get tooltipRandomFractal => 'Fractal aleatorio';

  @override
  String get deletePresetTitle => 'Eliminar preset';

  @override
  String deletePresetMessage(Object name) {
    return '¿Eliminar \"$name\"? Esto no se puede deshacer.';
  }

  @override
  String get presetDeleted => 'Preset eliminado';

  @override
  String get presetDeleteFailed => 'No se pudo eliminar el preset';

  @override
  String get renamePresetTitle => 'Renombrar preset';

  @override
  String get renamePresetHint => 'Nuevo nombre del preset';

  @override
  String get presetRenamed => 'Preset renombrado';

  @override
  String get presetRenameFailed => 'No se pudo renombrar el preset';

  @override
  String get tooltipDeletePreset => 'Eliminar preset';

  @override
  String get tooltipRenamePreset => 'Renombrar preset';

  @override
  String get quickActionSaveLocation => 'Guardar ubicación';

  @override
  String get quickActionOpenPresets => 'Abrir presets';

  @override
  String get quickActionRandomFractal => 'Fractal aleatorio';

  @override
  String get quickActionBackInHistory => 'Atrás en el historial';

  @override
  String get quickActionForwardInHistory => 'Adelante en el historial';

  @override
  String get quickActionRendererMode => 'Modo de renderizado';

  @override
  String get quickActionViewLogs => 'Ver registros';

  @override
  String get quickActionGpuDebugReport => 'Informe de depuración GPU';

  @override
  String get debugReportOpenShaderLab => 'Abrir Shader Lab';

  @override
  String get debugReportCopyJson => 'Copiar JSON';

  @override
  String get rendererBackendTitle => 'Motor de renderizado';

  @override
  String get rendererBackendSubtitle =>
      'Elige cómo se renderizan los fractales. Se recomienda Automático.';

  @override
  String get rendererBackendAuto => 'Automático';

  @override
  String get rendererBackendAutoSubtitle =>
      'Usa GPU cuando está sana; cambia a CPU cuando es necesario.';

  @override
  String get rendererBackendCpuOnly => 'Solo CPU (estable)';

  @override
  String get rendererBackendCpuOnlySubtitle =>
      'Usa siempre el renderizador CPU estable.';

  @override
  String get rendererBackendGpuOnly => 'Solo GPU (depuración)';

  @override
  String get rendererBackendGpuOnlySubtitle =>
      'Siempre intenta el renderizado GPU. Puede mostrar salida negra o inválida en algunos dispositivos.';

  @override
  String get cpuFallbackTryGpu => 'Probar GPU';

  @override
  String get cpuFallbackReport => 'Reportar';

  @override
  String get cpuFallbackBannerMessage =>
      'Respaldo de CPU activado (la salida de GPU se veía negra).';

  @override
  String get looperTitle => 'Bucle de cámara';

  @override
  String get looperKeyframeLoop => 'Bucle A/B';

  @override
  String get looperSeamlessZoom => 'Zoom continuo';

  @override
  String get looperSuggestMiniCopy => 'Usar una copia en miniatura para B';

  @override
  String get looperMiniCopyUnavailable =>
      'No se encontró una copia en miniatura más profunda. Ajusta B manualmente o elige una vista más amplia para A.';

  @override
  String get looperSeamlessDeeperB => 'Acerca más la vista y vuelve a fijar B.';

  @override
  String get looperSeamlessUnsupported =>
      'El zoom continuo necesita una vista 2D con sombreador. Usa el bucle A/B para esta vista.';

  @override
  String get looperCrossfade => 'Fundido de la unión';

  @override
  String get looperCloseMatch => 'Coincidencia alta';

  @override
  String get looperPartialMatch => 'Coincidencia parcial';

  @override
  String get looperPoorMatch => 'Coincidencia baja';

  @override
  String looperSimilaritySemantics(String match, double difference) {
    final intl.NumberFormat differenceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String differenceString = differenceNumberFormat.format(difference);

    return '$match. Diferencia media en escala de grises: $differenceString de 255.';
  }

  @override
  String get looperSimilarityPending => 'Comprobando la coincidencia…';

  @override
  String get looperSimilarityUnavailable =>
      'Estimación de coincidencia no disponible.';

  @override
  String looperGifSummary(String duration) {
    return 'GIF · $duration · Se repite indefinidamente';
  }

  @override
  String get looperSeamlessCpuPrecision =>
      'Este zoom necesita un renderizador por CPU. Elige fotogramas clave menos profundos o usa el bucle A/B.';

  @override
  String looperCrossfadeValue(int percent) {
    return '$percent %';
  }

  @override
  String get looperSubtitle =>
      'Guarda fotogramas clave de cámara y parámetros, luego previsualiza o exporta un GIF en bucle. Máx. 15 s.';

  @override
  String get looperSetStartHint => 'Ve a una vista inicial y fija A.';

  @override
  String get looperSetEndHint => 'Ve a la siguiente vista y fija B.';

  @override
  String get looperIdenticalKeyframes =>
      'Todos los fotogramas clave son iguales. Mueve la vista o cambia un parámetro y vuelve a fijar B.';

  @override
  String looperReadyStatus(Object count) {
    return '$count fotogramas clave listos. Previsualiza el bucle o expórtalo.';
  }

  @override
  String get looperSetA => 'Fijar A';

  @override
  String get looperSetB => 'Fijar B';

  @override
  String looperRandomizePoint(Object label) {
    return 'Aleatorizar $label';
  }

  @override
  String looperPointRandomized(Object label) {
    return 'Punto de cámara $label aleatorizado. Previsualización detenida.';
  }

  @override
  String looperPointUnchanged(Object label) {
    return 'Punto de cámara $label sin cambios: no disponible, no válido o en sus límites.';
  }

  @override
  String get looperAddRandomPoint => 'Añadir punto aleatorio';

  @override
  String get looperRandomUnavailableTrajectory =>
      'Los puntos de cámara aleatorios no están disponibles con ajustes de trayectoria activos.';

  @override
  String looperUpdatePoint(Object label) {
    return 'Actualizar $label';
  }

  @override
  String looperAddPoint(Object label) {
    return 'Añadir $label';
  }

  @override
  String looperRemovePoint(Object label) {
    return 'Eliminar el fotograma clave $label';
  }

  @override
  String get looperDuration => 'Duración';

  @override
  String looperDurationValue(Object seconds) {
    return '$seconds s / máx. 15 s';
  }

  @override
  String looperSeconds(Object seconds) {
    return '$seconds s';
  }

  @override
  String get looperPreview => 'Previsualizar';

  @override
  String get looperStop => 'Detener';

  @override
  String get looperExportGif => 'Exportar GIF';

  @override
  String get looperShareLoopTooLarge =>
      'El bucle era demasiado grande para el enlace.';

  @override
  String get looperExportSuccess => 'GIF en bucle exportado';

  @override
  String looperExportFailed(Object error) {
    return 'Error al exportar el GIF en bucle: $error';
  }

  @override
  String get looperExportSavedShareFailed =>
      'GIF en bucle guardado. No se abrió compartir; comparte el archivo guardado manualmente.';

  @override
  String get shaderErrorTryAgain => 'Intentar de nuevo';

  @override
  String get shaderErrorGoBack => 'Volver';

  @override
  String logViewerTitle(Object filtered, Object total) {
    return 'Registro ($filtered/$total)';
  }

  @override
  String logExportTitle(Object count) {
    return 'Exportar registro ($count entradas)';
  }

  @override
  String get logCopyText => 'Copiar texto';

  @override
  String get logShareText => 'Compartir texto';

  @override
  String get logShareJson => 'Compartir JSON';

  @override
  String get logCopied => 'Registro copiado al portapapeles';

  @override
  String logShareFailed(Object error) {
    return 'Error al compartir: $error';
  }

  @override
  String get logFilterTooltip => 'Filtrar nivel';

  @override
  String get logFilterAll => 'Todos';

  @override
  String get logFilterDebug => 'Debug+';

  @override
  String get logFilterInfo => 'Info+';

  @override
  String get logFilterWarn => 'Advertencia+';

  @override
  String get logFilterError => 'Error';

  @override
  String get logNoEntries => 'Sin entradas de registro';

  @override
  String get logTooltipExport => 'Exportar';

  @override
  String get logTooltipClear => 'Limpiar';

  @override
  String get exportSimpleModeHint =>
      'Modo simple — elige un preset rápido, luego toca Guardar imagen o Guardar y compartir.';

  @override
  String get exportCustomizeModeHint =>
      'Personalización activada — todos los controles de exportación visibles.';

  @override
  String get exportButtonSimple => 'Simple';

  @override
  String get exportButtonCustomize => 'Personalizar';

  @override
  String get exportFormatPng => 'PNG';

  @override
  String get exportFormatJpg => 'JPG';

  @override
  String get exportFormatWebp => 'WebP';

  @override
  String get homeLinkBusy =>
      'Termina la operación actual y vuelve a abrir el enlace.';

  @override
  String get homeLinkRenderUnconfirmed =>
      'El visor anterior no terminó de renderizar, así que no se abrió el enlace.';

  @override
  String get homeOpenLinkAnyway => 'Abrir enlace de todos modos';

  @override
  String homeUnknownFractalType(Object type) {
    return 'Tipo de fractal desconocido: $type';
  }

  @override
  String get homeFractalCountBadge => '1106 fractales';

  @override
  String get catalogAllFractals => 'Todos los fractales';

  @override
  String get catalogCategoriesScrollForward => 'Más categorías';

  @override
  String get catalogCategoriesScrollBack => 'Categorías anteriores';

  @override
  String get catalogFilterAll => 'Todos';

  @override
  String get catalogFilterSortOrder => 'Orden';

  @override
  String get catalogSortByCategory => 'Por categoría';

  @override
  String get catalogSortAlphabetical => 'Alfabético A-Z';

  @override
  String get catalogSortAlphabeticalShort => 'A-Z';

  @override
  String get catalogSwitchToList => 'Cambiar a vista de lista';

  @override
  String get catalogSwitchToMiniatures => 'Cambiar a miniaturas';

  @override
  String get catalogSwitchToGrid => 'Cambiar a vista de cuadrícula';

  @override
  String get catalogListView => 'Vista de lista';

  @override
  String get catalogGridView => 'Vista de cuadrícula';

  @override
  String get catalogFeatured => 'DESTACADOS';

  @override
  String get catalogFilterCategories => 'Categorías';

  @override
  String get catalogResults => 'Resultados';

  @override
  String get catalogCategories => 'Categorías';

  @override
  String get actionClearFilters => 'Limpiar filtros';

  @override
  String get historyCurrentLocation => 'AQUÍ';

  @override
  String get historySaveAsFavorite => 'Guardar como favorito';

  @override
  String get historyUnnamed => 'Sin nombre';

  @override
  String get historyRename => 'Renombrar';

  @override
  String get historyDelete => 'Eliminar';

  @override
  String get navBack => 'Atrás';

  @override
  String get navDockZoomOutTooltip => 'Alejar';

  @override
  String get navDockZoomInTooltip => 'Acercar';

  @override
  String get viewerSecondaryActionHint =>
      'Mantén pulsado o usa Mayús+Intro para abrir la acción secundaria.';

  @override
  String get viewerSecondaryActionTouchHint =>
      'Mantén pulsado para abrir la acción secundaria.';

  @override
  String get viewerRandomizeShape => 'Forma aleatoria';

  @override
  String get viewerRandomizeColors => 'Colores aleatorios';

  @override
  String get viewerRandomizeHint =>
      'Toca para aleatorizar. Mantén pulsado para editar.';

  @override
  String get viewerDismissRandomHint => 'Ocultar consejo';

  @override
  String get tooltipFullscreen => 'Pantalla completa';

  @override
  String semanticSliderAdjust(Object min, Object max) {
    return 'Ajustar de $min a $max';
  }

  @override
  String semanticSectionHeader(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fractales',
      one: '1 fractal',
    );
    return 'Sección $name, $_temp0';
  }

  @override
  String semanticCatalogFilterChip(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fractales',
      one: '1 fractal',
    );
    return 'Filtro: $label, $_temp0';
  }

  @override
  String semanticControlsSectionHeader(Object title) {
    return 'Sección de controles $title';
  }

  @override
  String get tooltipReportFractal => 'Informar sobre el fractal';

  @override
  String get randomOptionsTitle => 'Opciones aleatorias';

  @override
  String get randomOptionsSubtitle =>
      'Cambia el fractal, sus parámetros o colores. Elige categorías.';

  @override
  String get randomCategoriesTitle => 'Categorías aleatorias';

  @override
  String get randomCategoriesSubtitle =>
      'Elige las categorías de fractales que puede usar Aleatorio.';

  @override
  String get randomCategoriesAll => 'Todas las categorías';

  @override
  String get randomCategoriesRequired =>
      'Mantén al menos una categoría seleccionada.';

  @override
  String get randomOptionsCatalogDescription =>
      'Cambia a otra entrada del catálogo.';

  @override
  String get randomOptionsParamsDescription =>
      'Quédate en este fractal y aleatoriza sus controles.';

  @override
  String get randomOptionsColors => 'Colores aleatorios';

  @override
  String get randomOptionsColorsDescription =>
      'Quédate en este fractal y elige otra paleta.';

  @override
  String get exportOptionsSubtitleWithWallpaper =>
      'Guarda, comparte o ajusta el render actual a tu dispositivo.';

  @override
  String get exportOptionsSubtitle => 'Guarda o comparte el render actual.';

  @override
  String get exportOptionsExportDescription =>
      'Elige la resolución y las opciones de fondo transparente.';

  @override
  String get exportOptionsLinkDescription =>
      'Copia un enlace que reproduce esta vista exacta.';

  @override
  String get exportOptionsImageDescription =>
      'Genera una imagen y envíala a las apps instaladas.';

  @override
  String get exportOptionsWallpaperDescription =>
      'Establece esta vista como fondo de la pantalla de inicio o de bloqueo.';

  @override
  String get kaleidoscopeOptionsTitle => 'Secciones del kaleidoscopio';

  @override
  String get kaleidoscopeOptionsSubtitle =>
      'Elige el número de simetrías y el comportamiento del espejo para esta vista.';

  @override
  String get kaleidoscopeWedgeCount => 'Número de sectores';

  @override
  String get kaleidoscopeMirrorWedges => 'Reflejar sectores';

  @override
  String get kaleidoscopeMirrorWedgesDescription =>
      'Refleja cada sector para lograr una simetría radial más nítida.';

  @override
  String get hudPalette => 'Paleta';

  @override
  String get hudKaleidoscope => 'Kaleidoscopio';

  @override
  String get hudRotation => 'Rotación';

  @override
  String get hudResetViewLabel => 'Restablecer vista';

  @override
  String get hudResetParamsLabel => 'Restablecer parámetros';

  @override
  String get hudRandomizeTooltip => 'Aleatorizar parámetros';

  @override
  String get hudSemanticKaleidoscopeSectors => 'Sectores del kaleidoscopio';

  @override
  String get hudSemanticKaleidoscopeRotation => 'Rotación del kaleidoscopio';

  @override
  String get palettePickerSubtitle => 'Elige una paleta para este render.';

  @override
  String get settingsAccessibilitySubtitle =>
      'Alto contraste, movimiento reducido, objetivos grandes';

  @override
  String get settingsControlsSubtitle =>
      'Ajusta los gestos táctiles y las herramientas del visor';

  @override
  String get controlsDragSensitivity => 'Sensibilidad de arrastre';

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
  String get controlsDoubleTapZoom => 'Zoom con doble toque';

  @override
  String get controlsViewerToolbar => 'Herramientas del visor';

  @override
  String controlsMoveToolUp(String tool) {
    return 'Subir $tool';
  }

  @override
  String controlsMoveToolDown(String tool) {
    return 'Bajar $tool';
  }

  @override
  String get settingsPaletteSubtitle => 'Personaliza las paletas de color';

  @override
  String get settingsFormulaLab => 'Laboratorio de fórmulas';

  @override
  String get settingsFormulaLabSubtitle =>
      'Escribe y previsualiza fórmulas FRM personalizadas';

  @override
  String get settingsDebugMode => 'Modo de depuración';

  @override
  String get settingsDebugModeSubtitle =>
      'Mostrar el botón para reportar fractales en el visor';

  @override
  String get ambientSound => 'Sonido ambiental';

  @override
  String get ambientSoundVolume => 'Volumen del sonido ambiental';

  @override
  String ambientSoundVolumePercent(int percent) {
    return 'Volumen del sonido ambiental: $percent %';
  }

  @override
  String get ambientSoundUnavailable =>
      'Sonido ambiental no disponible. Vuelve a activarlo para reintentar.';

  @override
  String get settingsExplorationReminder =>
      'Recordatorio de tiempo de exploración';

  @override
  String get settingsExplorationReminderInterval =>
      'Intervalo del recordatorio';

  @override
  String settingsExplorationReminderMinutes(int minutes) {
    return '$minutes minutos';
  }

  @override
  String viewerExplorationReminder(int minutes) {
    return 'Llevas $minutes minutos explorando.';
  }

  @override
  String get settingsAbout => 'Acerca de';

  @override
  String settingsVersion(Object version) {
    return 'Versión $version';
  }

  @override
  String get settingsThemeDark => 'Oscuro';

  @override
  String get settingsThemeDarkDescription =>
      'Tema púrpura cósmico con fondo gris oscuro';

  @override
  String get settingsThemeOled => 'Negro OLED';

  @override
  String get settingsThemeOledDescription =>
      'Fondo negro puro para pantallas OLED';

  @override
  String get settingsThemeHighContrast => 'Alto contraste';

  @override
  String get settingsThemeHighContrastDescription =>
      'Contraste máximo para accesibilidad';

  @override
  String get exportResolutionScreen => 'Pantalla';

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
  String get exportResolutionInstagramStory =>
      'Historia de Instagram (1080×1920)';

  @override
  String get exportResolutionTwitter => 'Twitter (2400×1350)';

  @override
  String get exportResolutionCustom => 'Personalizada';

  @override
  String get settingsColorTheme => 'Tema de color';

  @override
  String get settingsColorThemeSubtitle =>
      'Elige un estilo de contraste y superficie.';

  @override
  String get settingsAboutBlurb =>
      'Exploración acelerada por GPU de 1106 fractales de producción, con zoom profundo y renderizado en tiempo real.';

  @override
  String get settingsSourceCode => 'Código fuente';

  @override
  String get settingsSourceCodeSubtitle => 'Ver Fractal Forge en GitHub ↗';

  @override
  String get settingsSourceCodeOpenFailed =>
      'No se pudo abrir el código fuente.';

  @override
  String get settingsLicencesAndCredits => 'Licencias y créditos';

  @override
  String get settingsLicencesLoadFailed =>
      'No se pudieron cargar las licencias y los créditos. Inténtalo de nuevo.';

  @override
  String get frmFormulaFieldLabel => 'Fórmula FRM';

  @override
  String get frmRender => 'Renderizar';

  @override
  String get frmTapRenderToPreview => 'Toca Renderizar para previsualizar';

  @override
  String get frmSyntaxHelp =>
      'Admite + - * / ^, funciones (sqr, conj, exp, sin, …) y literales (re, im) con las variables pixel / z / c. El escape predeterminado es |z|² > 4; añade una línea como cabs2(z) <= 4 para definir el tuyo.';

  @override
  String get debugReportTitle => 'Informe de depuración de GPU';

  @override
  String debugReportSavedReport(Object path) {
    return 'Informe guardado: $path';
  }

  @override
  String debugReportSavedScreenshot(Object path) {
    return 'Captura guardada: $path';
  }

  @override
  String get debugReportCopiedJson =>
      'Se copió el JSON de depuración de GPU al portapapeles. Pégalo en Telegram.';

  @override
  String fractalReportSaved(Object path) {
    return 'Informe guardado: $path';
  }

  @override
  String fractalReportFailed(Object error) {
    return 'No se pudo generar el informe: $error';
  }

  @override
  String get reportDialogTitle => 'Informar de un problema de renderizado';

  @override
  String get reportDialogSymptoms => 'Elige todos los síntomas que veas';

  @override
  String get reportDialogSymptomsHint =>
      'Se guardan la vista actual, los parámetros y las etiquetas.';

  @override
  String get reportDialogNotes => 'Notas';

  @override
  String get reportDialogNotesHint => 'Detalles opcionales para la corrección';

  @override
  String get reportDialogCopyHint =>
      'Selecciona etiquetas y añade notas; después copia el informe para un agente de programación con IA. No se envía nada automáticamente.';

  @override
  String get reportDialogPreview => 'Vista previa del informe';

  @override
  String get reportDialogCopiedText => 'Informe copiado';

  @override
  String get reportDialogAiInstructions =>
      'Investiga y corrige o mejora este fractal en Flutter Fractal Forge según las etiquetas y notas seleccionadas. Usa el enlace de reproducción y los parámetros y la vista capturados para reproducirlo. El estado del renderizador describe el motor seleccionado, no una medición de rendimiento. Identifica la causa, realiza un cambio acotado y verifícalo con pruebas y comprobaciones de renderizado pertinentes.';

  @override
  String get reportDialogSave => 'Guardar informe';

  @override
  String get reportDialogCopyJsonTitle => 'Copiar el JSON del informe';

  @override
  String get reportDialogCopiedJson => 'Se copió el JSON del informe';

  @override
  String get reportTagLowPerformance => 'Rendimiento bajo';

  @override
  String get reportTagWeakDeepZoom => 'Zoom profundo deficiente';

  @override
  String get reportTagLowDetail => 'Poco detalle';

  @override
  String get reportTagNoImage => 'Sin imagen';

  @override
  String get reportTagBadInitialView => 'Vista inicial incorrecta';

  @override
  String get reportTagBadDefaultParams =>
      'Parámetros predeterminados incorrectos';

  @override
  String get reportTagNeedsMoreControlParams => 'Faltan parámetros de control';

  @override
  String get reportTagRandomizeBreaks => 'La aleatorización falla';

  @override
  String get reportTagRemoveCandidate => 'Candidato a eliminar';

  @override
  String get reportTagBadThumbnail => 'Miniatura incorrecta';

  @override
  String get reportTagWrongFractal => 'Fractal incorrecto';

  @override
  String get reportTagMissingShader => 'Falta el sombreador';

  @override
  String get reportTagOther => 'Otro';

  @override
  String get moduleZetaCriticalStrip => 'Franja crítica de la zeta de Riemann';

  @override
  String get zetaContours => 'Contornos de color';

  @override
  String get zetaPhaseOnly => 'Solo fase';

  @override
  String get zetaPhaseAndModulus => 'Fase + bandas de módulo';

  @override
  String get zetaGpuOnly =>
      'Esta gráfica de la zeta requiere su sombreador. Cambia al motor de renderizado GPU para verla; no hay sustituto para CPU.';

  @override
  String get zetaGuides => 'Guías de franja y ventana';

  @override
  String get moduleRecamanArcs => 'Sucesión de Recamán';

  @override
  String get moduleSacksSpiral => 'Espiral de Sacks';

  @override
  String get sacksMarks => 'Marcas';

  @override
  String get sacksPrimes => 'Primos';

  @override
  String get sacksPrimesAndSquares => 'Primos y cuadrados';

  @override
  String get moduleUlamSpiral => 'Espiral de Ulam';

  @override
  String get ulamStartValue => 'Valor central';

  @override
  String get ulamPattern => 'Patrón';

  @override
  String get ulamPrimes => 'Primos';

  @override
  String get ulamRandom => 'Aleatorio con densidad de primos';

  @override
  String get recamanTerms => 'Términos';

  @override
  String get recamanLineWidth => 'Grosor de línea (px)';

  @override
  String get recamanLayout => 'Disposición de arcos';

  @override
  String get recamanAlternating => 'Alternada';

  @override
  String get recamanAllAbove => 'Todos arriba';

  @override
  String get modulePerronTree => 'Besicovitch — Árbol de Perron (finito)';

  @override
  String get perronDepth => 'Profundidad de construcción';

  @override
  String get perronOverlap => 'Escala del núcleo';

  @override
  String get perronAngle => 'Rotación (grados)';

  @override
  String get perronGlow => 'Intensidad del resplandor';

  @override
  String get perronStyle => 'Estilo de renderizado';

  @override
  String get perronGeometric => 'Geométrico';

  @override
  String get perronLuminous => 'Luminoso';

  @override
  String get perronHue => 'Tono';

  @override
  String get perronGpuOnly =>
      'Esta visualización finita del árbol de Perron requiere el renderizador de shaders. El renderizado por CPU no está disponible; no se muestra una imagen sustituta.';

  @override
  String get recursiveSineSphereName => 'Esfera recursiva deformada por seno';

  @override
  String get recursiveSineSphereDepth => 'Profundidad de deformación';

  @override
  String get recursiveSineSphereStrength => 'Intensidad de deformación';

  @override
  String get recursiveSineSphereRadius => 'Radio de la esfera';

  @override
  String get recursiveSineSpherePhase => 'Fase (radianes)';

  @override
  String get recursiveSineSphereRaySteps => 'Límite de pasos del rayo';

  @override
  String get recursiveSineSphereAnimate => 'Animar fase';

  @override
  String get viewerFormulaDetails => 'Detalles de la fórmula';

  @override
  String viewerShowFormulaAndLimits(String name) {
    return '$name. Mostrar fórmula y límites.';
  }

  @override
  String get viewerUndo => 'Deshacer';

  @override
  String get viewerRedo => 'Rehacer';

  @override
  String get viewerPlayCompact => 'Bucle';

  @override
  String get viewerEditCompact => 'Editar';

  @override
  String get viewerColorCompact => 'Color';

  @override
  String get viewerMixCompact => 'Azar';

  @override
  String get viewerSaveCompact => 'Guardar';

  @override
  String get viewerEditTools => 'Editar fractal';

  @override
  String get viewerChooseColors =>
      'Elegir colores. Mantén pulsado para aleatorizar';

  @override
  String get viewerToolsCompact => 'Herram.';

  @override
  String get viewerMoreTools => 'Herramientas';

  @override
  String get viewerToolOptions => 'Opciones';

  @override
  String get viewerCopyLinkAction => 'Copiar enlace';

  @override
  String get viewerActionSectionSaveShare => 'Guardar y compartir';

  @override
  String get viewerActionSectionExploreAnimate => 'Explorar y animar';

  @override
  String get viewerActionSectionVisualEffects => 'Efectos visuales';

  @override
  String get viewerActionSectionViewReport => 'Vista e informes';

  @override
  String get viewerActionSettingsPalette => 'Ajustes de paleta';

  @override
  String get viewerActionSettingsExplore => 'Ajustes de exploración';

  @override
  String get viewerActionSettingsKaleidoscope => 'Ajustes de caleidoscopio';

  @override
  String get viewerActionSettingsFourier => 'Ajustes de Fourier';

  @override
  String get viewerActionSettingsText => 'Editar texto superpuesto';

  @override
  String get viewerActionSettingsCyclePalette => 'Siguiente paleta';

  @override
  String get viewerActionSettingsExploreCompact => 'Ajustar ruta';

  @override
  String get viewerActionSettingsPaletteCompact => 'Editar paleta';

  @override
  String get viewerActionSettingsCyclePaletteCompact => 'Otra paleta';

  @override
  String get viewerActionSettingsFourierCompact => 'Ajustar Fourier';

  @override
  String get viewerActionSettingsTextCompact => 'Editar texto';

  @override
  String get viewerActionSettingsTextCompactTitle => 'Texto';

  @override
  String get viewerActionSettingsReportCompact => 'Informar';

  @override
  String get viewerActionSettingsRandomCompact => 'Azar: opciones';

  @override
  String get viewerActionSettingsFourierCompactTitle => 'Fourier';

  @override
  String get paletteRainbow => 'Arcoíris';

  @override
  String paletteReliefName(String base, int number) {
    return 'Relieve $base $number';
  }

  @override
  String get paletteHueRed => 'Rojo';

  @override
  String get paletteHueOrange => 'Naranja';

  @override
  String get paletteHueYellow => 'Amarillo';

  @override
  String get paletteHueLime => 'Lima';

  @override
  String get paletteHueGreen => 'Verde';

  @override
  String get paletteHueTeal => 'Verde azulado';

  @override
  String get paletteHueCyan => 'Cian';

  @override
  String get paletteHueBlue => 'Azul';

  @override
  String get paletteHueViolet => 'Violeta';

  @override
  String get paletteHueMagenta => 'Magenta';

  @override
  String get paletteHuePink => 'Rosa';

  @override
  String get palettePreviewUnavailable =>
      'Vista previa de paleta no disponible';

  @override
  String get mathStartingConfiguration => 'Configuración inicial';

  @override
  String get mathCurrentRule => 'Regla / fórmula actual';

  @override
  String get mathFibonacciStatus =>
      'Sección inicial 2D de C², no invariante. Oscuro: sin escape en N, no demuestra acotación. Las comparaciones flotantes no son pruebas.';

  @override
  String get moduleEpicycles => 'Epiciclos';

  @override
  String get epicyclesPath => 'Trayectoria';

  @override
  String get epicyclesStar => 'Estrella';

  @override
  String get epicyclesSquare => 'Cuadrado';

  @override
  String get epicyclesKoch => 'Copo de Koch';

  @override
  String get epicyclesHilbert => 'Bucle de Hilbert';

  @override
  String get epicyclesCustom => 'Trayectoria personalizada';

  @override
  String get epicyclesTerms => 'Términos';

  @override
  String get epicyclesSpeed => 'Velocidad';

  @override
  String get epicyclesShowCircles => 'Mostrar círculos';

  @override
  String get epicyclesShowTrace => 'Mostrar trazo';

  @override
  String get epicyclesWave => 'Círculo y onda';

  @override
  String get epicyclesDrawing => 'Dibujar con círculos';

  @override
  String get epicyclesDraw => 'Dibujar';

  @override
  String get epicyclesTime => 'Tiempo';

  @override
  String get epicyclesReadyToDraw =>
      'Dibuja un solo trazo en el gráfico. Se cerrará al soltar.';

  @override
  String get epicyclesShortStroke =>
      'Dibuja un trazo más largo (al menos 8 puntos). Se conservó la trayectoria anterior.';

  @override
  String get epicyclesEmptyStroke =>
      'Dibuja un trazo que recorra el gráfico. Se conservó la trayectoria anterior.';

  @override
  String get epicyclesUnavailable =>
      'No se pudo cargar Epiciclos. Vuelve a abrir el módulo para intentarlo de nuevo.';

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
      other: '$count círculos',
      one: '1 círculo',
    );
    return 'Epiciclos: $path, $_temp0, error del $errorString% respecto al tamaño de la trayectoria.';
  }

  @override
  String get epicyclesWaveValue =>
      'Círculo y onda: la altura del punto giratorio traza una onda senoidal.';

  @override
  String get param4DSlice => 'Corte 4D';

  @override
  String get moduleTesseract => 'Teseracto';

  @override
  String get tesseractView => 'Vista 4D';

  @override
  String get tesseractWireframe => 'Aristas del teseracto';

  @override
  String get tesseractHypersphere => 'Corte de la hiperesfera';

  @override
  String get tesseractSlicePosition => 'Posición del corte (w)';

  @override
  String tesseractAngle(String plane) {
    return 'Rotación $plane';
  }

  @override
  String get tesseractProjectionDistance => 'Distancia de proyección (w)';

  @override
  String tesseractAxis(String axis) {
    return 'Eje $axis';
  }

  @override
  String tesseractRotationSummary(String angles) {
    return 'Rotación: $angles.';
  }

  @override
  String tesseractEmpty(double w) {
    final intl.NumberFormat wNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String wString = wNumberFormat.format(w);

    return 'Corte en w = $wString: vacío. Mueve w entre −1 y 1 para ver un corte.';
  }

  @override
  String tesseractPoint(double w) {
    final intl.NumberFormat wNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String wString = wNumberFormat.format(w);

    return 'Corte en w = $wString: un punto.';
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

    return 'Corte en w = $wString: una bola de radio $radiusString.';
  }

  @override
  String get tesseractLoading => 'Cargando geometría 4D…';

  @override
  String get tesseractUnavailable =>
      'No se pudo cargar la geometría 4D. Reinicia la aplicación o recarga la página para volver a intentarlo.';

  @override
  String get coastlineMeasure => 'Medir';

  @override
  String get coastlineTitle => 'Regla costera';

  @override
  String get coastlineShape => 'Figura de referencia';

  @override
  String get coastlineSnowflake => 'Copo de Koch';

  @override
  String get coastlineOpenCurve => 'Curva de Koch abierta';

  @override
  String get coastlineReference =>
      'Pasos del compás sobre la curva de referencia. La unidad de longitud es un lado base.';

  @override
  String get coastlineRuler => 'Longitud de la regla';

  @override
  String coastlineRulerValue(String ruler) {
    return 'Longitud de la regla: $ruler';
  }

  @override
  String get coastlineLength => 'Longitud medida';

  @override
  String coastlineLengthValue(String length) {
    return 'Longitud medida: $length';
  }

  @override
  String coastlineEstimate(String estimate, String known) {
    return 'Dimensión estimada: $estimate. Conocida: $known.';
  }

  @override
  String coastlineRange(int depth, String small, String large) {
    return 'Profundidad $depth · Rango de la regla: de $small a $large';
  }

  @override
  String get coastlineChart => 'Ajuste log-log · Dimensión = 1 − pendiente';

  @override
  String get coastlineLogRuler => 'ln(longitud de la regla)';

  @override
  String get coastlineLogLength => 'ln(longitud medida)';

  @override
  String coastlineTableRow(String ruler, String length) {
    return 'Longitud de la regla $ruler; longitud medida $length.';
  }

  @override
  String get coastlineLoading => 'Midiendo la curva de referencia…';

  @override
  String get coastlineUnavailable =>
      'No se pudo cargar la medición. Cierra y vuelve a abrir Medir para reintentar. Si el problema persiste, recarga la aplicación.';
}
