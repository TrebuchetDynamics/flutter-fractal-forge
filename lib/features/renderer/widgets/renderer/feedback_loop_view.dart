import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/modules/fractals/feedback_loop_frame.dart';
import 'package:flutter_fractals/core/modules/fractals/feedback_loop_module.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

/// Displays one private feedback history and captures only its artwork.
class FeedbackLoopView extends StatefulWidget {
  /// Creates a surface with an initial still and optional frame controls.
  const FeedbackLoopView({
    super.key,
    required this.settings,
    required this.boundaryKey,
    required this.animationEnabled,
    required this.interactive,
    required this.wrapCanvas,
  });

  /// Settings to use for the next iteration.
  final FeedbackLoopSettings settings;

  /// The viewer's existing PNG capture boundary.
  final GlobalKey? boundaryKey;

  /// Whether automatic playback is permitted by the viewer.
  final bool animationEnabled;

  /// Whether this is a viewer, rather than a passive preview.
  final bool interactive;

  /// Adds the existing viewer context menu to the canvas only.
  final Widget Function(Widget) wrapCanvas;

  @override
  State<FeedbackLoopView> createState() => _FeedbackLoopViewState();
}

class _FeedbackLoopViewState extends State<FeedbackLoopView>
    with WidgetsBindingObserver {
  final _frame = FeedbackLoopFrame();
  ui.Image? _image;
  Timer? _playback;
  int? _count;
  bool _busy = true;
  bool _failed = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _foreground =
        binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    binding.addObserver(this);
    for (var i = 0; i < FeedbackLoopFrame.initialSteps; i++) {
      _frame.prepareNext(widget.settings);
      _frame.commitNext();
    }
    unawaited(_show(_frame.rgba(), initial: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    setState(() {
      _foreground = foreground;
      if (!foreground) _stop();
    });
  }

  void _stop() {
    _playback?.cancel();
    _playback = null;
  }

  void _reset() {
    setState(() {
      _stop();
      _frame.reset();
      _replaceImage(null);
      _count = 0;
      _failed = false;
    });
  }

  void _replaceImage(ui.Image? image) {
    _image?.dispose();
    _image = image;
  }

  void _advance([Timer? playback]) {
    if (_busy || !_foreground) return;
    if (playback == null) {
      setState(() => _busy = true);
    } else {
      _busy = true;
    }
    _frame.prepareNext(widget.settings);
    unawaited(_show(_frame.rgba(pending: true), playback: playback));
  }

  bool _acceptsFrame(Timer? playback) =>
      mounted && (playback == null || identical(playback, _playback));

  Future<void> _show(
    Uint8List rgba, {
    bool initial = false,
    Timer? playback,
  }) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
      late final ui.Image image;
      try {
        final descriptor = ui.ImageDescriptor.raw(
          buffer,
          width: _frame.side,
          height: _frame.side,
          pixelFormat: ui.PixelFormat.rgba8888,
        );
        try {
          final codec = await descriptor.instantiateCodec();
          try {
            image = (await codec.getNextFrame()).image;
          } finally {
            codec.dispose();
          }
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
      if (!_acceptsFrame(playback)) {
        image.dispose();
        return;
      }
      setState(() {
        _replaceImage(image);
        if (!initial) _frame.commitNext();
        _count = initial ? FeedbackLoopFrame.initialSteps : (_count ?? 0) + 1;
      });
    } catch (error) {
      if (!_acceptsFrame(playback)) return;
      AppLogger.instance.error(
        'renderer',
        'Feedback Loop frame failed',
        data: {'error': '$error'},
      );
      setState(() {
        _stop();
        _failed = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final reducedMotion =
        MediaQuery.disableAnimationsOf(context) ||
        context.watch<AccessibilityService?>()?.reducedMotionEnabled == true;
    final active = _foreground && TickerMode.valuesOf(context).enabled;
    final canPlay =
        active &&
        widget.interactive &&
        widget.animationEnabled &&
        !reducedMotion;
    if (!canPlay) _stop();
    final playing = _playback != null;
    final settings = widget.settings;
    final image = _image;
    final count = _count;
    final buttons = FilledButton.styleFrom(minimumSize: const Size(48, 48));
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          container: true,
          image: true,
          label: l10n.moduleFeedbackLoop,
          value: l10n.feedbackSettings(
            settings.rotation,
            settings.scale,
            settings.decay,
            settings.offsetX,
            settings.offsetY,
            settings.hueShift,
            switch (settings.seedShape) {
              1 => l10n.feedbackRing,
              2 => l10n.feedbackLine,
              _ => l10n.feedbackDot,
            },
          ),
          child: widget.wrapCanvas(
            RepaintBoundary(
              // Do not cache or export an initialization placeholder. A
              // successful Reset still has a capturable black boundary.
              key: count != null ? widget.boundaryKey : null,
              child: ColoredBox(
                color: Colors.black,
                child: image == null
                    ? null
                    : Center(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: RawImage(
                            image: image,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.none,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
        if (widget.interactive)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 68,
            left: 8,
            right: 8,
            child: Center(
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          // Do not animate bright digits over the bounded
                          // artwork. Report the settled count when paused.
                          if (count != null && !playing)
                            Semantics(
                              container: true,
                              child: Text(l10n.feedbackFrame(count)),
                            ),
                          if (canPlay)
                            FilledButton(
                              style: buttons,
                              onPressed: playing || (!_busy && !_failed)
                                  ? () {
                                      setState(() {
                                        if (playing) {
                                          _stop();
                                        } else {
                                          _playback = Timer.periodic(
                                            const Duration(milliseconds: 33),
                                            _advance,
                                          );
                                        }
                                      });
                                    }
                                  : null,
                              child: Text(
                                playing ? l10n.actionPause : l10n.actionPlay,
                              ),
                            ),
                          FilledButton.tonal(
                            style: buttons,
                            onPressed: active && !playing && !_busy && !_failed
                                ? () => _advance()
                                : null,
                            child: Text(l10n.feedbackStep),
                          ),
                          TextButton(
                            style: buttons,
                            onPressed: active && (playing || !_busy)
                                ? _reset
                                : null,
                            child: Text(l10n.feedbackReset),
                          ),
                        ],
                      ),
                      if (_failed || reducedMotion)
                        Semantics(
                          container: true,
                          child: Text(
                            _failed
                                ? l10n.feedbackRenderFailed
                                : l10n.feedbackReducedMotion,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
