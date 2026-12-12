import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Theme mode options for the app.
enum AppThemeMode {
  dark,
  oled,
  highContrast;

  String get displayName {
    switch (this) {
      case AppThemeMode.dark:
        return 'Dark';
      case AppThemeMode.oled:
        return 'OLED Black';
      case AppThemeMode.highContrast:
        return 'High Contrast';
    }
  }

  String get description {
    switch (this) {
      case AppThemeMode.dark:
        return 'Cosmic purple theme with dark gray background';
      case AppThemeMode.oled:
        return 'Pure black background for OLED displays';
      case AppThemeMode.highContrast:
        return 'Maximum contrast for accessibility';
    }
  }
}

/// Service for managing accessibility settings across the app.
///
/// Provides:
/// - High contrast mode for users with low vision
/// - Reduced motion mode for users with vestibular disorders
/// - Screen reader announcements helper
/// - Large text support detection
///
/// Settings are persisted to SharedPreferences and restored on app launch.
///
/// {@category Accessibility}
///
/// Example usage:
/// ```dart
/// final accessibility = AccessibilityService(prefs);
///
/// // Check if high contrast mode is enabled
/// if (accessibility.highContrastEnabled) {
///   // Use high contrast colors
/// }
///
/// // Announce to screen readers
/// accessibility.announce('Fractal loaded');
/// ```
class AccessibilityService extends ChangeNotifier {
  static const String _keyHighContrast = 'accessibility_high_contrast';
  static const String _keyReducedMotion = 'accessibility_reduced_motion';
  static const String _keyLargeTargets = 'accessibility_large_targets';
  static const String _keyZoomButtons = 'accessibility_zoom_buttons';
  static const String _keyZoomSizeComparison =
      'accessibility_zoom_size_comparison';
  static const String _keyThemeMode = 'app_theme_mode';
  static const String _keyPreviousThemeMode = 'app_previous_theme_mode';

  final SharedPreferences _prefs;

  bool _highContrastEnabled;
  bool _reducedMotionEnabled;
  bool _largeTargetsEnabled;
  bool _zoomButtonsEnabled;
  bool _zoomSizeComparisonEnabled;
  AppThemeMode _themeMode;
  AppThemeMode _previousThemeMode;
  Future<void>? _themeQueue;
  bool _disposed = false;

  void _notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }

  /// Creates an [AccessibilityService] with the given [SharedPreferences].
  AccessibilityService(this._prefs)
      : _highContrastEnabled =
            (_storedBool(_prefs, _keyHighContrast) ?? false) ||
                _storedThemeMode(_prefs) == AppThemeMode.highContrast,
        _reducedMotionEnabled = _storedBool(_prefs, _keyReducedMotion) ?? false,
        _largeTargetsEnabled = _storedBool(_prefs, _keyLargeTargets) ?? false,
        _zoomButtonsEnabled = _storedBool(_prefs, _keyZoomButtons) ?? false,
        _zoomSizeComparisonEnabled =
            _storedBool(_prefs, _keyZoomSizeComparison) ?? false,
        _themeMode = (_storedBool(_prefs, _keyHighContrast) ?? false)
            ? AppThemeMode.highContrast
            : _storedThemeMode(_prefs),
        _previousThemeMode = _storedPreviousThemeMode(_prefs);

  static bool? _storedBool(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    return value is bool ? value : null;
  }

  static int? _storedInt(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    return value is int ? value : null;
  }

  static AppThemeMode _storedThemeMode(SharedPreferences prefs) =>
      AppThemeMode.values[(_storedInt(prefs, _keyThemeMode) ?? 0)
          .clamp(0, AppThemeMode.values.length - 1)];

  static AppThemeMode _storedPreviousThemeMode(SharedPreferences prefs) {
    final previousIndex = _storedInt(prefs, _keyPreviousThemeMode);
    final mode = previousIndex == null
        ? _storedThemeMode(prefs)
        : AppThemeMode
            .values[previousIndex.clamp(0, AppThemeMode.values.length - 1)];
    return mode == AppThemeMode.highContrast ? AppThemeMode.dark : mode;
  }

  /// Creates an instance asynchronously by loading SharedPreferences.
  static Future<AccessibilityService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return AccessibilityService(prefs);
  }

  /// Whether high contrast mode is enabled.
  ///
  /// When true, the app should use higher contrast colors
  /// with more distinct borders and larger text.
  bool get highContrastEnabled => _highContrastEnabled;

  /// Whether reduced motion mode is enabled.
  ///
  /// When true, animations should be minimized or disabled
  /// to help users with vestibular disorders.
  bool get reducedMotionEnabled => _reducedMotionEnabled;

  /// Whether large touch targets are enabled.
  ///
  /// When true, interactive elements should have larger hit areas
  /// (minimum 48x48 logical pixels per WCAG guidelines).
  bool get largeTargetsEnabled => _largeTargetsEnabled;

  /// Whether the viewer shows on-screen zoom buttons with its toolbar.
  bool get zoomButtonsEnabled => _zoomButtonsEnabled;

  /// Whether 2D zoom readouts include a real-world size comparison.
  bool get zoomSizeComparisonEnabled => _zoomSizeComparisonEnabled;

  /// The current app theme mode.
  AppThemeMode get themeMode => _themeMode;

  Future<void> _enqueueThemeChange(Future<void> Function() apply) {
    final previous = _themeQueue;
    final result = previous == null ? apply() : previous.then((_) => apply());
    // Keep failures on the caller's future, not on the ordering chain.
    late final Future<void> tracked;
    tracked = result.catchError((Object _, StackTrace __) {}).whenComplete(() {
      if (identical(_themeQueue, tracked)) _themeQueue = null;
    });
    _themeQueue = tracked;
    return result;
  }

  /// Enables or disables high contrast mode.
  Future<void> setHighContrast(bool enabled) =>
      _enqueueThemeChange(() => _applyHighContrast(enabled));

  Future<void> _applyHighContrast(bool enabled) async {
    if (_highContrastEnabled == enabled) return;
    if (enabled) {
      if (_themeMode != AppThemeMode.highContrast) {
        _previousThemeMode = _themeMode;
      }
      _themeMode = AppThemeMode.highContrast;
      await _prefs.setInt(_keyPreviousThemeMode, _previousThemeMode.index);
    } else {
      _themeMode = _previousThemeMode;
    }
    _highContrastEnabled = enabled;
    await _prefs.setBool(_keyHighContrast, enabled);
    await _prefs.setInt(_keyThemeMode, _themeMode.index);
    _notifyIfAlive();
  }

  /// Enables or disables reduced motion mode.
  Future<void> setReducedMotion(bool enabled) async {
    if (_reducedMotionEnabled == enabled) return;
    _reducedMotionEnabled = enabled;
    await _prefs.setBool(_keyReducedMotion, enabled);
    _notifyIfAlive();
  }

  /// Enables or disables large touch targets.
  Future<void> setLargeTargets(bool enabled) async {
    if (_largeTargetsEnabled == enabled) return;
    _largeTargetsEnabled = enabled;
    await _prefs.setBool(_keyLargeTargets, enabled);
    _notifyIfAlive();
  }

  /// Shows or hides on-screen zoom buttons.
  Future<void> setZoomButtons(bool enabled) async {
    if (_zoomButtonsEnabled == enabled) return;
    _zoomButtonsEnabled = enabled;
    await _prefs.setBool(_keyZoomButtons, enabled);
    _notifyIfAlive();
  }

  /// Shows or hides the hypothetical size comparison in 2D viewers.
  Future<void> setZoomSizeComparison(bool enabled) async {
    if (_zoomSizeComparisonEnabled == enabled) return;
    _zoomSizeComparisonEnabled = enabled;
    await _prefs.setBool(_keyZoomSizeComparison, enabled);
    _notifyIfAlive();
  }

  /// Sets the app theme mode.
  Future<void> setThemeMode(AppThemeMode mode) =>
      _enqueueThemeChange(() => _applyThemeMode(mode));

  Future<void> _applyThemeMode(AppThemeMode mode) async {
    if (_themeMode == mode) return;
    if (mode == AppThemeMode.highContrast) {
      await _applyHighContrast(true);
      return;
    }
    _themeMode = mode;
    _previousThemeMode = mode;
    _highContrastEnabled = false;
    await _prefs.setInt(_keyThemeMode, mode.index);
    await _prefs.setInt(_keyPreviousThemeMode, mode.index);
    await _prefs.setBool(_keyHighContrast, false);
    _notifyIfAlive();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Announces a message to screen readers.
  ///
  /// Uses [SemanticsService] to make the message
  /// audible to TalkBack/VoiceOver users.
  ///
  /// [politeness] controls interruption behavior:
  /// - [Assertiveness.polite]: Waits for current speech to finish
  /// - [Assertiveness.assertive]: Interrupts current speech (use sparingly)
  static void announce(
    String message, {
    Assertiveness politeness = Assertiveness.polite,
  }) {
    // sendAnnouncement requires an explicit FlutterView. This app is
    // single-window, so the implicit view is the correct target; bail out if
    // there is no view to announce into.
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return;
    SemanticsService.sendAnnouncement(
      view,
      message,
      TextDirection.ltr,
      assertiveness: politeness,
    );
  }

  /// Checks if the system has accessibility features enabled.
  ///
  /// Returns true if any of these are active:
  /// - Screen reader (TalkBack/VoiceOver)
  /// - Reduce motion preference
  /// - Bold text preference
  /// - High contrast preference
  static bool isSystemAccessibilityEnabled(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    return mediaQuery.accessibleNavigation ||
        mediaQuery.disableAnimations ||
        mediaQuery.boldText ||
        mediaQuery.highContrast;
  }

  /// Checks if the system prefers reduced motion.
  ///
  /// This checks the OS-level "Reduce Motion" setting.
  static bool systemPrefersReducedMotion(BuildContext context) {
    return MediaQuery.of(context).disableAnimations;
  }

  /// Checks if a screen reader is active.
  ///
  /// Returns true when TalkBack (Android) or VoiceOver (iOS) is running.
  static bool isScreenReaderActive(BuildContext context) {
    return MediaQuery.of(context).accessibleNavigation;
  }

  /// Returns the appropriate animation duration based on settings.
  ///
  /// If reduced motion is enabled (either in-app or system-level),
  /// returns [Duration.zero] to disable animations.
  Duration getAnimationDuration(BuildContext context, Duration normalDuration) {
    if (_reducedMotionEnabled || systemPrefersReducedMotion(context)) {
      return Duration.zero;
    }
    return normalDuration;
  }
}

/// Extension to check accessibility preferences from BuildContext.
extension AccessibilityContext on BuildContext {
  /// Whether animations should be reduced based on user/system preferences.
  bool get shouldReduceMotion {
    return MediaQuery.of(this).disableAnimations;
  }

  /// Whether a screen reader is currently active.
  bool get isScreenReaderActive {
    return MediaQuery.of(this).accessibleNavigation;
  }

  /// Whether the system prefers high contrast.
  bool get prefersHighContrast {
    return MediaQuery.of(this).highContrast;
  }

  /// Whether bold text is enabled system-wide.
  bool get prefersBoldText {
    return MediaQuery.of(this).boldText;
  }
}
