// Third-party: coastline-narration, see THIRD_PARTY_NOTICES.md.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_fractals/core/services/engine/rust_engine_adapter.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart' as rust;
import 'package:intl/intl.dart';

class CoastlineMeasureDialog extends StatefulWidget {
  const CoastlineMeasureDialog({super.key, required this.moduleId});

  final String moduleId;

  static bool supports(String id) =>
      id == 'koch_snowflake' || id == 'f0223_koch_curve';

  @override
  State<CoastlineMeasureDialog> createState() => _CoastlineMeasureDialogState();
}

class _CoastlineMeasureDialogState extends State<CoastlineMeasureDialog> {
  late bool _snowflake = widget.moduleId == 'koch_snowflake';
  late Future<({rust.CoastlineMeasurement data, Path reference, Rect bounds})>
  _measurement = _load(_snowflake);
  int _selected = 0;

  Future<({rust.CoastlineMeasurement data, Path reference, Rect bounds})> _load(
    bool snowflake,
  ) async {
    try {
      if (!RustEngineAdapter.isAvailable()) {
        throw StateError('Rust bridge disabled or unsupported');
      }
      await rust.initializeRustEngineBridge();
      final data = await rust.coastlineMeasure(snowflake: snowflake);
      final reference = _path(data.curve);
      return (data: data, reference: reference, bounds: reference.getBounds());
    } catch (error, stack) {
      AppLogger.instance.error(
        'coastline',
        'Could not measure reference curve',
        data: {'snowflake': snowflake, 'error': error, 'stack': stack},
      );
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.coastlineTitle),
      scrollable: true,
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.coastlineShape),
            DropdownButton<bool>(
              isExpanded: true,
              value: _snowflake,
              items: [
                DropdownMenuItem(
                  value: true,
                  child: Text(l10n.coastlineSnowflake),
                ),
                DropdownMenuItem(
                  value: false,
                  child: Text(l10n.coastlineOpenCurve),
                ),
              ],
              onChanged: (snowflake) {
                if (snowflake == null || snowflake == _snowflake) return;
                setState(() {
                  _snowflake = snowflake;
                  _selected = 0;
                  _measurement = _load(snowflake);
                });
              },
            ),
            FutureBuilder(
              key: ValueKey(_snowflake),
              future: _measurement,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Semantics(
                    liveRegion: true,
                    child: Text(l10n.coastlineUnavailable),
                  );
                }
                if (!snapshot.hasData) {
                  return Semantics(
                    liveRegion: true,
                    child: Text(l10n.coastlineLoading),
                  );
                }
                final result = snapshot.requireData;
                return _content(
                  context,
                  l10n,
                  result.data,
                  result.reference,
                  result.bounds,
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionClose),
        ),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    AppLocalizations l10n,
    rust.CoastlineMeasurement data,
    Path reference,
    Rect bounds,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final heading = theme.textTheme.titleSmall?.copyWith(
      color: colors.onSurface,
    );
    final decimal = NumberFormat.decimalPatternDigits(
      locale: l10n.localeName,
      decimalDigits: 4,
    );
    final integer = NumberFormat.decimalPattern(l10n.localeName);
    String ruler(rust.CoastlineReading r) =>
        '1/${integer.format(r.denominator)}';
    final readings = data.readings;
    final current = readings[_selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.coastlineReference),
        const SizedBox(height: 8),
        SizedBox(
          height: 160,
          child: ColoredBox(
            color: colors.surfaceContainerLow,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _WalkPainter(
                      reference,
                      bounds,
                      colors.onSurfaceVariant,
                    ),
                  ),
                ),
                CustomPaint(
                  painter: _WalkPainter(
                    _path(current.marks),
                    bounds,
                    colors.primary,
                    marks: current.marks,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(child: Text(l10n.coastlineRulerValue(ruler(current)))),
        Slider(
          key: const Key('coastlineRulerSlider'),
          value: _selected.toDouble(),
          max: (readings.length - 1).toDouble(),
          divisions: readings.length - 1,
          label: ruler(current),
          semanticFormatterCallback: (value) =>
              l10n.coastlineRulerValue(ruler(readings[value.round()])),
          onChanged: (value) => setState(() => _selected = value.round()),
        ),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.coastlineLengthValue(decimal.format(current.length)),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.coastlineEstimate(
            decimal.format(data.dimension),
            decimal.format(data.knownDimension),
          ),
          style: heading,
        ),
        Text(
          l10n.coastlineRange(
            data.depth,
            ruler(readings.last),
            ruler(readings.first),
          ),
        ),
        const SizedBox(height: 12),
        ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.coastlineChart, style: heading),
              const SizedBox(height: 6),
              Row(
                children: [
                  RotatedBox(
                    quarterTurns: 3,
                    child: Text(
                      l10n.coastlineLogLength,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SizedBox(
                      height: 88,
                      child: CustomPaint(
                        painter: _LogPlot(readings, _selected, colors),
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                l10n.coastlineLogRuler,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
        const Divider(),
        Table(
          children: [
            TableRow(
              children: [
                Text(l10n.coastlineRuler, style: heading),
                Text(l10n.coastlineLength, style: heading),
              ],
            ),
            for (final r in readings)
              TableRow(
                children: [
                  Semantics(
                    label: l10n.coastlineTableRow(
                      ruler(r),
                      decimal.format(r.length),
                    ),
                    excludeSemantics: true,
                    child: Text(ruler(r)),
                  ),
                  ExcludeSemantics(child: Text(decimal.format(r.length))),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

Path _path(Float64List points) {
  final path = Path()..moveTo(points[0], points[1]);
  for (var i = 2; i < points.length; i += 2) {
    path.lineTo(points[i], points[i + 1]);
  }
  return path;
}

class _WalkPainter extends CustomPainter {
  const _WalkPainter(this.path, this.bounds, this.color, {this.marks});

  final Path path;
  final Rect bounds;
  final Color color;
  final Float64List? marks;

  @override
  void paint(Canvas canvas, Size size) {
    final scale =
        math.min(size.width / bounds.width, size.height / bounds.height) * .88;
    final steps = marks;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale, -scale)
      ..translate(-bounds.center.dx, -bounds.center.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = (steps == null ? 1.2 : 2) / scale,
    );
    if (steps != null) {
      final dots = Paint()..color = color;
      final radius = math.min(
        2.5 / scale,
        (Offset(steps[2] - steps[0], steps[3] - steps[1])).distance / 5,
      );
      for (var i = 0; i < steps.length; i += 2) {
        canvas.drawCircle(Offset(steps[i], steps[i + 1]), radius, dots);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WalkPainter oldDelegate) =>
      oldDelegate.bounds != bounds ||
      oldDelegate.color != color ||
      (marks == null ? oldDelegate.path != path : oldDelegate.marks != marks);
}

class _LogPlot extends CustomPainter {
  _LogPlot(this.readings, this.selected, this.colors);

  final List<rust.CoastlineReading> readings;
  final int selected;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final left = readings.last;
    final right = readings.first;
    var low = double.infinity;
    var high = double.negativeInfinity;
    for (final r in readings) {
      low = math.min(low, math.min(r.logLength, r.fittedLogLength));
      high = math.max(high, math.max(r.logLength, r.fittedLogLength));
    }
    Offset project(rust.CoastlineReading r, double y) => Offset(
      10 +
          (size.width - 20) *
              (r.logRuler - left.logRuler) /
              (right.logRuler - left.logRuler),
      size.height - 10 - (size.height - 20) * (y - low) / (high - low),
    );
    final axes = Paint()..color = colors.outline;
    final origin = Offset(0, size.height - 1);
    canvas
      ..drawLine(origin, Offset.zero, axes)
      ..drawLine(origin, Offset(size.width, origin.dy), axes)
      ..drawLine(
        project(left, left.fittedLogLength),
        project(right, right.fittedLogLength),
        Paint()
          ..color = colors.onSurfaceVariant
          ..strokeWidth = 1.5,
      );
    for (final (i, r) in readings.indexed) {
      canvas.drawCircle(
        project(r, r.logLength),
        i == selected ? 5 : 3,
        Paint()..color = colors.primary,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LogPlot oldDelegate) =>
      oldDelegate.readings != readings ||
      oldDelegate.selected != selected ||
      oldDelegate.colors != colors;
}
