// Third-party: flatland-slicing, tesseract-narration, see THIRD_PARTY_NOTICES.md.
import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/modules/fractals/tesseract_module.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:fractal_engine_bridge/fractal_engine_bridge.dart' as rust;

const _background = Color(0xff101622);
const _axes = [
  ('X', Color(0xffff8b85)),
  ('Y', Color(0xff6ee7ad)),
  ('Z', Color(0xff91bfff)),
  ('W', Color(0xffffd36c)),
];

/// Static Canvas presentation of the Rust projection or the current 3-ball.
class TesseractView extends StatefulWidget {
  const TesseractView({super.key, required this.params, this.boundaryKey});

  final Map<String, Object> params;
  final GlobalKey? boundaryKey;

  @override
  State<TesseractView> createState() => _TesseractViewState();
}

class _TesseractViewState extends State<TesseractView> {
  late final _ready = _initialize();

  Future<void> _initialize() async {
    try {
      await rust.initializeRustEngineBridge();
    } catch (error, stack) {
      AppLogger.instance.error(
        'tesseract',
        'Could not load the geometry engine',
        data: {'error': error, 'stack': stack},
      );
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    const textStyle = TextStyle(color: Colors.white);
    return ColoredBox(
      color: _background,
      child: FutureBuilder<void>(
        future: _ready,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(child: Text(l10n.tesseractLoading, style: textStyle));
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(l10n.tesseractUnavailable, style: textStyle),
            );
          }
          final params = widget.params;
          final angles = [
            for (final plane in tesseractPlanes)
              (params[plane.toLowerCase()] as num).toDouble(),
          ];
          final slice = params['viewMode'] == 1;
          final w = (params['sliceW'] as num).toDouble();
          final radius = slice ? rust.hypersphereSliceRadius(w: w) : null;
          final projection = slice
              ? null
              : rust.tesseractProject(
                  anglesDegrees: angles,
                  distance: (params['projectionDistance'] as num).toDouble(),
                );
          final rotation = l10n.tesseractRotationSummary(
            [
              for (final (i, plane) in tesseractPlanes.indexed)
                '$plane ${angles[i].round()}°',
            ].join(', '),
          );
          final sliceStatus = !slice
              ? null
              : switch (radius) {
                  null => l10n.tesseractEmpty(w),
                  0 => l10n.tesseractPoint(w),
                  final r => l10n.tesseractBall(w, r),
                };
          return RepaintBoundary(
            key: widget.boundaryKey,
            child: ColoredBox(
              color: _background,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Semantics(
                    key: const Key('tesseractPlot'),
                    container: true,
                    label: slice
                        ? l10n.tesseractHypersphere
                        : l10n.tesseractWireframe,
                    value: sliceStatus == null
                        ? rotation
                        : '$rotation $sliceStatus',
                    child: CustomPaint(
                      painter: _TesseractPainter(projection, radius),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, 0.68),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: sliceStatus != null
                          ? ExcludeSemantics(
                              child: Text(
                                sliceStatus,
                                style: textStyle,
                                textAlign: TextAlign.center,
                              ),
                            )
                          : Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 16,
                              runSpacing: 6,
                              children: [
                                for (final (axis, color) in _axes)
                                  Text(
                                    l10n.tesseractAxis(axis),
                                    style: TextStyle(color: color),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TesseractPainter extends CustomPainter {
  const _TesseractPainter(this.projection, this.radius);

  final rust.TesseractProjection? projection;
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    // Leave room below even the closest projection for the axis legend.
    final center = const Alignment(0, -0.08).alongSize(size);
    final scale = size.shortestSide * 0.13;
    if (projection case final frame?) {
      final paint = Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      Offset point(int vertex) =>
          center +
          Offset(frame.vertices[2 * vertex], -frame.vertices[2 * vertex + 1]) *
              scale;
      for (var i = 0; i < frame.edges.length; i += 3) {
        paint.color = _axes[frame.edges[i + 2]].$2;
        canvas.drawLine(
          point(frame.edges[i]),
          point(frame.edges[i + 1]),
          paint,
        );
      }
    } else if (radius case final ball?) {
      if (ball == 0) {
        canvas.drawCircle(center, 2.5, Paint()..color = _axes[2].$2);
        return;
      }
      final bounds = Rect.fromCircle(center: center, radius: ball * scale);
      final shading = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 0.8,
        colors: [_axes[2].$2, const Color(0xff3568af)],
      );
      canvas.drawCircle(
        center,
        bounds.width / 2,
        Paint()..shader = shading.createShader(bounds),
      );
    }
  }

  @override
  bool shouldRepaint(_TesseractPainter oldDelegate) =>
      projection != oldDelegate.projection || radius != oldDelegate.radius;
}
