import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User-facing renderer backend preference.
///
/// This setting lets users prefer CPU (stable) or GPU (fast) rendering.
///
/// - [RendererBackendMode.auto]: Use policy + health checks (recommended).
/// - [RendererBackendMode.cpuOnly]: Always use CPU renderer.
/// - [RendererBackendMode.gpuOnly]: Always try GPU renderer (debug).
///
/// Stored in SharedPreferences.
enum RendererBackendMode { auto, cpuOnly, gpuOnly }

/// Stable identities for viewer commands, including the configurable rail.
enum ViewerTool {
  previous,
  redo,
  play,
  controls,
  palette,
  randomFractal,
  saveShare,
  saveShareOptions,
  randomOptions,
  autoExplore,
  colorCycle,
  kaleidoscope,
  fourier,
  textOverlay,
  fullscreen,
  report,
  export,
  shareLink,
  shareImage,
  wallpaper,
}

class RendererSettingsService extends ChangeNotifier {
  static const String _keyBackendMode = 'renderer_backend_mode';
  static const String _keyDebugMode = 'debug_mode_enabled';
  static const _keyExplorationReminder = 'exploration_reminder_enabled';
  static const _keyExplorationReminderMinutes = 'exploration_reminder_minutes';
  static const _keyAmbientSound = 'ambient_sound_enabled';
  static const _keyAmbientVolume = 'ambient_sound_volume';

  /// Available exploration reminder intervals, in minutes.
  static const explorationReminderIntervals = [30, 45, 60];

  static const _keyDragSensitivity = 'drag_sensitivity';
  static const _keyDoubleTapZoom = 'double_tap_zoom_enabled';
  static const _keyViewerToolOrder = 'viewer_tool_order';
  static const _keyAutoExploreMiniCopy = 'auto_explore_mini_copy';
  static const _keyAutoExploreContinue = 'auto_explore_continue_to_next';
  static const _keyAutoExploreTourLength = 'auto_explore_tour_length';

  /// The choice for continuous exploration without a tour stop.
  static const endlessAutoExploreTour = 0;

  /// Available lengths for continuous auto-explore, in fractals.
  static const autoExploreTourLengths = [5, 10, 20, endlessAutoExploreTour];

  static const _keyHiddenViewerTools = 'viewer_hidden_tools';

  static const defaultDragSensitivity = 1.0;
  static const minDragSensitivity = 0.5;
  static const maxDragSensitivity = 2.0;
  static const defaultViewerToolOrder = <ViewerTool>[
    ViewerTool.previous,
    ViewerTool.play,
    ViewerTool.controls,
    ViewerTool.palette,
    ViewerTool.randomFractal,
    ViewerTool.saveShare,
  ];

  final SharedPreferences _prefs;

  RendererBackendMode _backendMode;
  bool _debugModeEnabled;
  bool _explorationReminderEnabled;
  int _explorationReminderMinutes;
  bool _ambientSoundEnabled;
  double _ambientSoundVolume;
  double _dragSensitivity;
  bool _doubleTapZoomEnabled;
  bool _autoExploreMiniCopy;
  bool _autoExploreContinueToNext;
  int _autoExploreTourLength;
  List<ViewerTool> _viewerToolOrder;
  Set<ViewerTool> _hiddenViewerTools;
  bool _disposed = false;

  void _notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }

  RendererSettingsService(this._prefs)
      : _backendMode = _decode(_prefs.get(_keyBackendMode)),
        _debugModeEnabled = _prefs.getBool(_keyDebugMode) ?? false,
        _explorationReminderEnabled =
            _prefs.get(_keyExplorationReminder) == true,
        _explorationReminderMinutes = _decodeExplorationReminderMinutes(
            _prefs.get(_keyExplorationReminderMinutes)),
        _ambientSoundEnabled = _prefs.get(_keyAmbientSound) == true,
        _ambientSoundVolume = _decodeAmbientVolume(_prefs.get(_keyAmbientVolume)),
        _dragSensitivity = _validSensitivity(_prefs.get(_keyDragSensitivity))
            ? _prefs.get(_keyDragSensitivity) as double
            : defaultDragSensitivity,
        _doubleTapZoomEnabled = _prefs.get(_keyDoubleTapZoom) != false,
        _autoExploreMiniCopy = _prefs.get(_keyAutoExploreMiniCopy) == true,
        _autoExploreContinueToNext =
            _prefs.get(_keyAutoExploreContinue) == true,
        _autoExploreTourLength =
            _decodeAutoExploreTourLength(_prefs.get(_keyAutoExploreTourLength)),
        _viewerToolOrder = _decodeOrder(_prefs.get(_keyViewerToolOrder)),
        _hiddenViewerTools = Set.unmodifiable(
            _decodeRailTools(_prefs.get(_keyHiddenViewerTools)) ?? const []);

  static Future<RendererSettingsService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return RendererSettingsService(prefs);
  }

  RendererBackendMode get backendMode => _backendMode;

  bool get debugModeEnabled => _debugModeEnabled;

  Future<void> setDebugModeEnabled(bool enabled) async {
    if (_debugModeEnabled == enabled) return;
    _debugModeEnabled = enabled;
    await _prefs.setBool(_keyDebugMode, enabled);
    _notifyIfAlive();
  }

  /// Whether to show periodic notes during an exploration session.
  bool get explorationReminderEnabled => _explorationReminderEnabled;

  /// The chosen interval, in minutes, even when reminders are off.
  int get explorationReminderMinutes => _explorationReminderMinutes;

  /// Persists whether exploration reminders are enabled.
  Future<void> setExplorationReminderEnabled(bool enabled) async {
    if (_explorationReminderEnabled == enabled) return;
    _explorationReminderEnabled = enabled;
    await _prefs.setBool(_keyExplorationReminder, enabled);
    _notifyIfAlive();
  }

  /// Persists an interval from [explorationReminderIntervals].
  Future<void> setExplorationReminderMinutes(int minutes) async {
    if (!explorationReminderIntervals.contains(minutes) ||
        _explorationReminderMinutes == minutes) return;
    _explorationReminderMinutes = minutes;
    await _prefs.setInt(_keyExplorationReminderMinutes, minutes);
    _notifyIfAlive();
  }

  static int _decodeExplorationReminderMinutes(Object? raw) =>
      raw is int && explorationReminderIntervals.contains(raw) ? raw : 45;

  /// Whether the user opted in to the viewer drone. Defaults to false.
  bool get ambientSoundEnabled => _ambientSoundEnabled;

  /// The saved listening volume, normalized to 0–1.
  double get ambientSoundVolume => _ambientSoundVolume;

  /// Saves the same opt-in for the viewer Tools sheet and Settings.
  Future<void> setAmbientSoundEnabled(bool enabled) async {
    if (_ambientSoundEnabled == enabled) return;
    _ambientSoundEnabled = enabled;
    await _prefs.setBool(_keyAmbientSound, enabled);
    _notifyIfAlive();
  }

  /// Saves the volume independently of whether the drone is enabled.
  Future<void> setAmbientSoundVolume(double volume) async {
    if (!volume.isFinite || volume < 0 || volume > 1 ||
        _ambientSoundVolume == volume) return;
    _ambientSoundVolume = volume;
    await _prefs.setDouble(_keyAmbientVolume, volume);
    _notifyIfAlive();
  }

  static double _decodeAmbientVolume(Object? value) =>
      value is double && value.isFinite && value >= 0 && value <= 1
          ? value
          : 0.6;

  Future<void> setBackendMode(RendererBackendMode mode) async {
    if (_backendMode == mode) return;
    _backendMode = mode;
    await _prefs.setString(_keyBackendMode, mode.name);
    _notifyIfAlive();
  }

  double get dragSensitivity => _dragSensitivity;
  bool get doubleTapZoomEnabled => _doubleTapZoomEnabled;
  List<ViewerTool> get viewerToolOrder => _viewerToolOrder;
  Set<ViewerTool> get hiddenViewerTools => _hiddenViewerTools;

  Future<void> setDragSensitivity(double sensitivity) async {
    if (!_validSensitivity(sensitivity) || _dragSensitivity == sensitivity) {
      return;
    }
    _dragSensitivity = sensitivity;
    await _prefs.setDouble(_keyDragSensitivity, sensitivity);
    _notifyIfAlive();
  }

  Future<void> setDoubleTapZoomEnabled(bool enabled) async {
    if (_doubleTapZoomEnabled == enabled) return;
    _doubleTapZoomEnabled = enabled;
    await _prefs.setBool(_keyDoubleTapZoom, enabled);
    _notifyIfAlive();
  }

  /// Whether supported Mandelbrot dives should target a mini copy.
  bool get autoExploreMiniCopy => _autoExploreMiniCopy;

  /// Saves the user's opt-in to mini-copy dives.
  Future<void> setAutoExploreMiniCopy(bool enabled) async {
    if (_autoExploreMiniCopy == enabled) return;
    _autoExploreMiniCopy = enabled;
    await _prefs.setBool(_keyAutoExploreMiniCopy, enabled);
    _notifyIfAlive();
  }

  /// Whether auto-explore should pick another fractal after a dive.
  bool get autoExploreContinueToNext => _autoExploreContinueToNext;

  /// Saves the user's opt-in to continuous auto-explore.
  Future<void> setAutoExploreContinueToNext(bool enabled) async {
    if (_autoExploreContinueToNext == enabled) return;
    _autoExploreContinueToNext = enabled;
    await _prefs.setBool(_keyAutoExploreContinue, enabled);
    _notifyIfAlive();
  }

  /// The saved tour length, even when continuous auto-explore is off.
  int get autoExploreTourLength => _autoExploreTourLength;

  /// Saves a length from [autoExploreTourLengths].
  Future<void> setAutoExploreTourLength(int length) async {
    if (!autoExploreTourLengths.contains(length) ||
        _autoExploreTourLength == length) return;
    _autoExploreTourLength = length;
    await _prefs.setInt(_keyAutoExploreTourLength, length);
    _notifyIfAlive();
  }

  static int _decodeAutoExploreTourLength(Object? raw) =>
      raw is int && autoExploreTourLengths.contains(raw) ? raw : 10;

  Future<void> setViewerToolOrder(List<ViewerTool> order) async {
    if (!_validOrder(order) || listEquals(_viewerToolOrder, order)) return;
    _viewerToolOrder = List.unmodifiable(order);
    await _prefs.setStringList(
        _keyViewerToolOrder, order.map((tool) => tool.name).toList());
    _notifyIfAlive();
  }

  Future<void> setViewerToolVisible(ViewerTool tool, bool visible) async {
    if (!defaultViewerToolOrder.contains(tool)) return;
    final hidden = {..._hiddenViewerTools};
    final changed = visible ? hidden.remove(tool) : hidden.add(tool);
    if (!changed) return;
    _hiddenViewerTools = Set.unmodifiable(hidden);
    await _prefs.setStringList(
        _keyHiddenViewerTools, hidden.map((tool) => tool.name).toList());
    _notifyIfAlive();
  }

  static bool _validSensitivity(Object? raw) =>
      raw is double && raw >= minDragSensitivity && raw <= maxDragSensitivity;

  static bool _validOrder(List<ViewerTool> order) =>
      order.length == defaultViewerToolOrder.length &&
      order.toSet().containsAll(defaultViewerToolOrder);

  static List<ViewerTool> _decodeOrder(Object? raw) {
    final tools = _decodeRailTools(raw);
    return tools != null && _validOrder(tools)
        ? List.unmodifiable(tools)
        : defaultViewerToolOrder;
  }

  static List<ViewerTool>? _decodeRailTools(Object? raw) {
    if (raw is! List) return null;
    final byName = {for (final tool in defaultViewerToolOrder) tool.name: tool};
    final tools = <ViewerTool>[];
    for (final name in raw) {
      final tool = byName[name];
      if (tool == null || tools.contains(tool)) return null;
      tools.add(tool);
    }
    return tools;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static RendererBackendMode _decode(Object? raw) {
    switch (raw) {
      case 'cpuOnly':
        return RendererBackendMode.cpuOnly;
      case 'gpuOnly':
        return RendererBackendMode.gpuOnly;
      case 'auto':
      default:
        return RendererBackendMode.auto;
    }
  }
}
