import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_fractals/core/models/fractal_parameter.dart';
import 'package:flutter_fractals/core/modules/fractals/epicycles_module.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart' as rust;
import 'package:provider/provider.dart';

/// Presents the Rust-generated plot inside the viewer's 2D capture boundary.
class EpicyclesView extends StatefulWidget {
  const EpicyclesView({
    super.key,
    required this.boundaryKey,
    required this.params,
    required this.pathOptions,
    required this.onCustomPath,
    required this.animationEnabled,
    required this.interactive,
    required this.transparent,
  });

  final GlobalKey? boundaryKey;
  final Map<String, Object> params;
  final List<FractalParamOption> pathOptions;
  final VoidCallback onCustomPath;
  final bool animationEnabled, interactive, transparent;

  @override
  State<EpicyclesView> createState() => _EpicyclesViewState();
}

class _EpicyclesViewState extends State<EpicyclesView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier(0.0);
  Duration _lastTick = Duration.zero;
  double _manualTime = 1;
  bool _wave = false;
  bool _ready = false;
  bool _failed = false;
  bool _drawing = false;
  bool _saving = false;
  int _revision = 0;
  int? _pointer;
  final _stroke = <Offset>[];
  rust.EpicycleSeries? _builtin, _custom;
  rust.EpicycleTrace? _trace;
  String? Function(AppLocalizations)? _drawError;

  int get _path => widget.params['path'] as int;
  int get _terms => widget.params['terms'] as int;
  bool get _showTrace => widget.params['showTrace'] as bool;
  bool get _showCircles => widget.params['showCircles'] as bool;
  rust.EpicycleSeries? get _series =>
      _path == epicyclesCustomPath ? _custom : _builtin;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPath());
  }

  @override
  void didUpdateWidget(covariant EpicyclesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_path != oldWidget.params['path']) {
      _endDraw();
      _builtin?.dispose();
      _builtin = null;
      _resetTime();
      if (_path != epicyclesCustomPath || !_ready) {
        unawaited(_loadPath());
      } else {
        _revision++;
        _failed = false;
      }
      _updateTrace();
    } else if (_terms != oldWidget.params['terms']) {
      _updateTrace();
    }
  }

  void _updateTrace() => _trace = _series?.trace(terms: _terms);

  Future<void> _loadPath() async {
    final revision = ++_revision;
    final path = _path;
    _failed = false;
    try {
      await rust.initializeRustEngineBridge();
      if (!mounted || revision != _revision) return;
      final series = path == epicyclesCustomPath
          ? null
          : await rust.epicyclePrepare(path: path);
      if (!mounted || revision != _revision) {
        series?.dispose();
        return;
      }
      setState(() {
        _ready = true;
        _builtin = series;
        _updateTrace();
      });
    } catch (error, stack) {
      AppLogger.instance.error(
        'epicycles',
        'Could not prepare path',
        data: {'path': path, 'error': error, 'stack': stack},
      );
      if (mounted && revision == _revision) setState(() => _failed = true);
    }
  }

  void _tick(Duration elapsed) {
    if (_lastTick != Duration.zero) {
      final seconds = (elapsed - _lastTick).inMicroseconds / 1000000;
      // One traversal takes six seconds at speed 1.
      _time.value += seconds * (widget.params['speed'] as num) / 6;
    }
    _lastTick = elapsed;
  }

  void _resetTime() {
    _time.value = 0;
    _manualTime = 1;
  }

  void _endDraw() {
    _drawing = false;
    _saving = false;
    _pointer = null;
    _stroke.clear();
    _drawError = null;
  }

  Future<void> _finishStroke(Size size) async {
    if (_stroke.length < 8) {
      setState(() {
        _stroke.clear();
        _drawError = (l10n) => l10n.epicyclesShortStroke;
      });
      return;
    }
    final center = size.center(Offset.zero);
    final stroke = Float64List.fromList([
      for (final point in _stroke) ...[
        point.dx - center.dx,
        point.dy - center.dy,
      ],
    ]);
    final revision = _revision;
    setState(() => _saving = true);
    rust.EpicycleSeries? series;
    try {
      series = await rust.epicyclePrepare(path: _path, stroke: stroke);
    } catch (error, stack) {
      AppLogger.instance.error(
        'epicycles',
        'Could not prepare stroke',
        data: {'error': error, 'stack': stack},
      );
    }
    if (!mounted || !_drawing || revision != _revision) {
      series?.dispose();
      return;
    }
    setState(() {
      if (series == null) {
        _saving = false;
        _stroke.clear();
        _drawError = (l10n) => l10n.epicyclesEmptyStroke;
        return;
      }
      _custom?.dispose();
      _custom = series;
      _endDraw();
      _resetTime();
      widget.onCustomPath();
      _updateTrace();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _builtin?.dispose();
    _custom?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        context.watch<AccessibilityService?>()?.reducedMotionEnabled == true;
    final hasPlot = _wave ? _ready : _trace != null;
    final animate = widget.animationEnabled && !reduced && !_drawing && hasPlot;
    if (animate && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (!animate && _ticker.isActive) {
      _ticker.stop();
    }
    final message =
        _drawError?.call(l10n) ??
        (_drawing
            ? l10n.epicyclesReadyToDraw
            : _failed
            ? l10n.epicyclesUnavailable
            : !hasPlot && _path == epicyclesCustomPath
            ? l10n.epicyclesReadyToDraw
            : null);
    final value = hasPlot
        ? _wave
              ? l10n.epicyclesWaveValue
              : l10n.epicyclesPlotValue(
                  widget.pathOptions[_path].label(l10n),
                  _terms,
                  _trace!.errorPercent,
                )
        : null;
    Widget plot = CustomPaint(
      painter: _EpicyclesPainter(
        phase: _time,
        staticTime: animate ? null : _manualTime,
        wave: _wave && _ready,
        series: _series,
        trace: _trace,
        terms: _terms,
        showCircles: _showCircles,
        showTrace: _showTrace,
        stroke: List.of(_stroke),
        transparent: widget.transparent,
      ),
      child: const SizedBox.expand(),
    );
    if (hasPlot) {
      plot = RepaintBoundary(key: widget.boundaryKey, child: plot);
    }
    if (!widget.interactive) return plot;

    return Stack(
      fit: StackFit.expand,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            return Semantics(
              key: const Key('epicyclesPlot'),
              container: true,
              value: value,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) {
                  if (!_drawing ||
                      _saving ||
                      _pointer != null ||
                      event.buttons != kPrimaryButton)
                    return;
                  setState(() {
                    _pointer = event.pointer;
                    _drawError = null;
                    _stroke.add(event.localPosition);
                  });
                },
                onPointerMove: (event) {
                  if (event.pointer != _pointer ||
                      event.localPosition == _stroke.last)
                    return;
                  setState(() => _stroke.add(event.localPosition));
                },
                onPointerUp: (event) {
                  if (event.pointer != _pointer) return;
                  _pointer = null;
                  unawaited(_finishStroke(constraints.biggest));
                },
                onPointerCancel: (event) {
                  if (event.pointer != _pointer) return;
                  setState(() {
                    _pointer = null;
                    _stroke.clear();
                  });
                },
                child: plot,
              ),
            );
          },
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 62, 16, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      FilledButton.tonal(
                        onPressed: _ready && !_saving
                            ? () => setState(() {
                                _endDraw();
                                _resetTime();
                                _wave = !_wave;
                              })
                            : null,
                        child: Text(
                          _wave ? l10n.epicyclesDrawing : l10n.epicyclesWave,
                        ),
                      ),
                      if (!_wave)
                        FilledButton.tonal(
                          onPressed: _ready && !_saving
                              ? () => setState(() {
                                  if (_drawing) {
                                    _endDraw();
                                  } else {
                                    _drawing = true;
                                  }
                                })
                              : null,
                          child: Text(
                            _drawing ? l10n.actionCancel : l10n.epicyclesDraw,
                          ),
                        ),
                    ],
                  ),
                  if (message != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (reduced && hasPlot && !_drawing)
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 78),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.epicyclesTime,
                        style: const TextStyle(color: Colors.white),
                      ),
                      Slider(
                        key: const Key('epicyclesTime'),
                        value: _manualTime,
                        semanticFormatterCallback: (value) =>
                            '${l10n.epicyclesTime}: ${(value * 100).round()}%',
                        onChanged: (value) =>
                            setState(() => _manualTime = value),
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

class _EpicyclesPainter extends CustomPainter {
  _EpicyclesPainter({
    required this.phase,
    required this.staticTime,
    required this.wave,
    required this.series,
    required this.trace,
    required this.terms,
    required this.showCircles,
    required this.showTrace,
    required this.stroke,
    required this.transparent,
  }) : super(repaint: phase);

  final ValueNotifier<double> phase;
  final double? staticTime;
  final bool wave, showCircles, showTrace, transparent;
  final rust.EpicycleSeries? series;
  final rust.EpicycleTrace? trace;
  final int terms;
  final List<Offset> stroke;

  static const _guideColor = Color(0xff7492b9);
  static final _guide = Paint()
    ..color = _guideColor
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;
  static final _ringPaint = Paint()..color = _guideColor;
  static final _ink = Paint()
    ..color = const Color(0xff5ce8d3)
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  static final _tip = Paint()..color = const Color(0xffffd78e);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (!transparent) canvas.drawColor(const Color(0xff0c1527), BlendMode.src);
    final t = staticTime ?? phase.value;
    if (wave) {
      _paintWave(canvas, size, t % 1);
    } else if (trace case final data?) {
      _paintCurve(
        canvas,
        size,
        data,
        t % 1,
        staticTime == null ? math.min(t, 1) : 1,
      );
    }
    if (stroke.isNotEmpty) {
      final draft = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (final point in stroke.skip(1)) {
        draft.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(draft, _ink);
    }
    canvas.restore();
  }

  void _paintCurve(
    Canvas canvas,
    Size size,
    rust.EpicycleTrace data,
    double t,
    double progress,
  ) {
    final reference = data.reference;
    var minX = reference[0], maxX = minX;
    var minY = reference[1], maxY = minY;
    for (var i = 2; i < reference.length; i += 2) {
      minX = math.min(minX, reference[i]);
      maxX = math.max(maxX, reference[i]);
      minY = math.min(minY, reference[i + 1]);
      maxY = math.max(maxY, reference[i + 1]);
    }
    final scale = size.shortestSide * 0.62 / math.max(maxX - minX, maxY - minY);
    final origin =
        size.center(Offset.zero) -
        Offset((minX + maxX) / 2, (minY + maxY) / 2) * scale;
    Offset map(double x, double y) => origin + Offset(x, y) * scale;
    Path line(Float64List points, int count) {
      final first = map(points[0], points[1]);
      final path = Path()..moveTo(first.dx, first.dy);
      for (var i = 1; i < count; i++) {
        final p = map(points[i * 2], points[i * 2 + 1]);
        path.lineTo(p.dx, p.dy);
      }
      return path;
    }

    if (showTrace) {
      canvas.drawPath(line(reference, reference.length ~/ 2)..close(), _guide);
      final points = data.points;
      canvas.drawPath(
        line(points, 1 + ((points.length ~/ 2 - 1) * progress).floor()),
        _ink,
      );
    }
    final chain = series!.chain(terms: terms, time: t);
    var center = origin;
    for (var i = 0; i < chain.length; i += 3) {
      final next = map(chain[i], chain[i + 1]);
      final radius = chain[i + 2] * scale;
      if (showCircles && radius > 0.5) {
        _paintRing(canvas, center, radius);
        canvas.drawLine(center, next, _guide);
      }
      center = next;
    }
    canvas.drawCircle(center, 3.5, _tip);
  }

  void _paintWave(Canvas canvas, Size size, double time) {
    final data = rust.epicycleWave(time: time, showTrace: showTrace);
    final radius = math.min(size.width * 0.17, size.height * 0.28);
    final center = Offset(size.width * 0.24, size.height * 0.5);
    final point = center + Offset(data[0], -data[1]) * radius;
    if (showCircles) {
      _paintRing(canvas, center, radius);
      canvas.drawLine(center, point, _guide);
    }
    if (showTrace) {
      final left = size.width * 0.48;
      final right = size.width * 0.94;
      canvas.drawLine(
        Offset(left, center.dy),
        Offset(right, center.dy),
        _guide,
      );
      final wave = Path()..moveTo(left, point.dy);
      for (var i = 3; i < data.length; i++) {
        final x = left + (right - left) * (i - 2) / (data.length - 3);
        wave.lineTo(x, center.dy - data[i] * radius);
      }
      canvas.drawLine(point, Offset(left, point.dy), _guide);
      canvas.drawPath(wave, _ink);
      canvas.drawCircle(Offset(left, point.dy), 3.5, _tip);
    }
    canvas.drawCircle(point, 3.5, _tip);
  }

  // Filling the ring avoids artifacts observed with wide circle outlines on
  // the Linux software renderer's stroked-circle fast path.
  void _paintRing(Canvas canvas, Offset center, double radius) {
    final halfWidth = _guide.strokeWidth / 2;
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: radius + halfWidth));
    if (radius > halfWidth) {
      ring.addOval(Rect.fromCircle(center: center, radius: radius - halfWidth));
    }
    canvas.drawPath(ring, _ringPaint);
  }

  @override
  bool shouldRepaint(covariant _EpicyclesPainter oldDelegate) => true;
}
