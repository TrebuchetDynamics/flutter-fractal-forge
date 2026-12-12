import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_fractals/core/controllers/input/fractal_view_input_bounds.dart';
import 'package:flutter_fractals/core/services/diagnostics/logging/app_logger_service.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

const _openingRootHz = 110.0;
const _openingCutoffHz = 750.0;
const _deepCutoffHz = 260.0;
const _pitchRangeInOctaves = 1.0;

/// The two synth parameters controlled by the view's zoom.
typedef AmbientTone = ({double rootHz, double cutoffHz});

/// Maps logarithmic depth from the module's opening zoom to the camera limit.
/// Pass null zoom for a view without a 2D camera; invalid values also use the
/// fixed opening tone.
AmbientTone ambientTone({required double? zoom, required double openingZoom}) {
  const upper = FractalViewInputBounds.maxZoom;
  if (zoom == null ||
      !zoom.isFinite ||
      zoom <= 0 ||
      !openingZoom.isFinite ||
      openingZoom <= 0 ||
      openingZoom >= upper) {
    return (rootHz: _openingRootHz, cutoffHz: _openingCutoffHz);
  }
  final depth =
      math.log(zoom.clamp(openingZoom, upper) / openingZoom) /
      math.log(upper / openingZoom);
  return (
    rootHz: _openingRootHz * math.pow(2, -depth * _pitchRangeInOctaves),
    cutoffHz: _openingCutoffHz + (_deepCutoffHz - _openingCutoffHz) * depth,
  );
}

/// Output device and synth operations; tests substitute a silent fake.
abstract interface class AmbientSoundEngine {
  /// Opens the audio device and starts the voices at zero output volume.
  Future<void> initialize();

  /// Applies the tone over [glide], or immediately when starting from silence.
  void setTone(AmbientTone tone, Duration glide);

  /// Changes the normalized listening volume over [fade].
  void setVolume(double volume, Duration fade);

  /// Stops playback and releases the output device, including partial starts.
  Future<void> release();
}

/// Owns the app-wide drone, opening the device only for an opted-in viewer.
class AmbientSoundService with WidgetsBindingObserver {
  AmbientSoundService({AmbientSoundEngine? engine})
    : _engine = engine ?? _SoLoudAmbientSoundEngine() {
    WidgetsBinding.instance.addObserver(this);
  }

  static const _fadeIn = Duration(seconds: 2);
  static const _fadeOut = Duration(seconds: 1);
  static const _glide = Duration(seconds: 1);
  final AmbientSoundEngine _engine;
  Object? _owner;
  ({AmbientTone tone, double volume})? _target;
  VoidCallback? _onUnavailable;
  Timer? _releaseTimer;
  bool _ready = false;
  bool _changingDevice = false;

  /// Requests playback for [viewer]. Repeated targets don't restart a fade.
  void play(
    Object viewer,
    AmbientTone tone,
    double volume, {
    required VoidCallback onUnavailable,
  }) {
    final previous = _target;
    _owner = viewer;
    _onUnavailable = onUnavailable;
    _target = (tone: tone, volume: volume);
    _releaseTimer?.cancel();
    _releaseTimer = null;
    if (!_ready) {
      if (!_changingDevice) unawaited(_open());
      return;
    }
    try {
      if (previous?.tone != tone) _engine.setTone(tone, _glide);
      if (previous?.volume != volume) {
        _engine.setVolume(volume, previous == null ? _fadeIn : _glide);
      }
    } catch (error) {
      _fail(error);
    }
  }

  /// Fades out when muted or leaving; export and lifecycle loss mute now.
  void stop(Object viewer, {bool immediately = false}) {
    if (!identical(_owner, viewer)) return;
    final wasPlaying = _target != null;
    _target = null;
    _onUnavailable = null;
    if (!_ready || (!wasPlaying && !immediately)) return;
    _releaseTimer?.cancel();
    _releaseTimer = null;
    try {
      _engine.setVolume(0, immediately ? Duration.zero : _fadeOut);
    } catch (error) {
      _fail(error);
      return;
    }
    if (immediately) {
      unawaited(_close());
    } else {
      _releaseTimer = Timer(_fadeOut, _close);
    }
  }

  Future<void> _open() async {
    _changingDevice = true;
    try {
      await _engine.initialize();
      final target = _target;
      if (target == null) {
        await _close();
        return;
      }
      _engine.setTone(target.tone, Duration.zero);
      _engine.setVolume(target.volume, _fadeIn);
      _ready = true;
      _changingDevice = false;
    } catch (error) {
      _fail(error);
    }
  }

  Future<void> _close() async {
    _ready = false;
    _changingDevice = true;
    try {
      await _engine.release();
    } catch (error) {
      AppLogger.instance.warn(
        'audio',
        'Ambient sound could not release: $error',
      );
    } finally {
      _changingDevice = false;
      if (_target != null) {
        unawaited(_open());
      } else {
        _owner = null;
      }
    }
  }

  void _fail(Object error) {
    AppLogger.instance.warn('audio', 'Ambient sound unavailable: $error');
    final notify = _onUnavailable;
    _target = null;
    _onUnavailable = null;
    if (notify != null) scheduleMicrotask(notify);
    unawaited(_close());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final owner = _owner;
    if (state != AppLifecycleState.resumed && owner != null) {
      stop(owner, immediately: true);
    }
  }

  /// Removes the lifecycle observer and releases any open device.
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final owner = _owner;
    if (owner != null) stop(owner, immediately: true);
  }
}

class _SoLoudAmbientSoundEngine implements AmbientSoundEngine {
  static const _voices = [
    (ratio: 1.0, level: 0.36, driftSeconds: 37),
    (ratio: 1.5, level: 0.25, driftSeconds: 43),
    (ratio: 2.0, level: 0.19, driftSeconds: 53),
  ];
  // Even the sum of the three voice maxima is below -18 dBFS at this gain,
  // with headroom for the low-pass filter and light reverb.
  static const _peakGain = 0.10;
  final _handles = <SoundHandle>[];
  SoLoud get _audio => SoLoud.instance;

  @override
  Future<void> initialize() async {
    await _audio.init();
    _audio.setGlobalVolume(0);
    final lowPass = _audio.filters.biquadResonantFilter..activate();
    lowPass.type.value = 0; // LOWPASS
    lowPass.resonance.value = 0.707;
    final reverb = _audio.filters.freeverbFilter..activate();
    reverb.wet.value = 0.08;
    reverb.roomSize.value = 0.35;
    for (final voice in _voices) {
      final source = await _audio.loadWaveform(WaveForm.triangle, false, 0, 0);
      _audio.setWaveformFreq(source, _openingRootHz * voice.ratio);
      final handle = _audio.play(source, volume: voice.level * 0.9);
      _handles.add(handle);
      _audio.oscillateVolume(
        handle,
        voice.level * 0.8,
        voice.level,
        Duration(seconds: voice.driftSeconds),
      );
    }
  }

  @override
  void setTone(AmbientTone tone, Duration glide) {
    final rate = tone.rootHz / _openingRootHz;
    final cutoff = _audio.filters.biquadResonantFilter.frequency;
    if (glide == Duration.zero) {
      for (final handle in _handles) {
        _audio.setRelativePlaySpeed(handle, rate);
      }
      cutoff.value = tone.cutoffHz;
    } else {
      for (final handle in _handles) {
        _audio.fadeRelativePlaySpeed(handle, rate, glide);
      }
      cutoff.fadeFilterParameter(to: tone.cutoffHz, time: glide);
    }
  }

  @override
  void setVolume(double volume, Duration fade) {
    final gain = _peakGain * volume;
    if (fade == Duration.zero) {
      _audio.setGlobalVolume(gain);
    } else {
      _audio.fadeGlobalVolume(gain, fade);
    }
  }

  @override
  Future<void> release() async {
    _handles.clear();
    if (_audio.isInitialized) await _audio.deinitAsync();
  }
}
