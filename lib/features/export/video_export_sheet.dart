import 'package:flutter/material.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';

import 'package:flutter_fractals/core/models/video_export_options.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/shared/widgets/app_bottom_sheet.dart';

/// Minimal UI scaffold for video export.
///
/// The app's video export pipeline lives in [VideoExportService]. This sheet
/// intentionally stays lightweight so the viewer can launch it without build
/// errors even when advanced UI is still evolving.
class VideoExportSheet extends StatelessWidget {
  final VideoExportOptions initialOptions;
  final String fractalType;
  final List<String> availableParameters;
  final Map<String, (double, double)> parameterRanges;
  final ValueChanged<VideoExportOptions>? onExport;

  const VideoExportSheet({
    super.key,
    required this.initialOptions,
    required this.fractalType,
    required this.availableParameters,
    required this.parameterRanges,
    required this.onExport,
  });

  /// Confirms a seamless loop with its fixed duration and supported format.
  VideoExportSheet.loopGif({super.key, required Duration duration})
      : initialOptions = VideoExportOptions(
            format: VideoExportFormat.gif, duration: duration, loop: true),
        fractalType = '',
        availableParameters = const [],
        parameterRanges = const {},
        onExport = null;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final legacyExport = onExport;
    return AppSheetScaffold(
      maxHeightFactor: 0.85,
      icon: Icons.movie_creation_outlined,
      title: legacyExport == null ? l10n.videoExportTitle : 'Export Video',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.all(AppSpacing.xl),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            legacyExport == null
                ? l10n.looperGifSummary(
                    l10n.looperSeconds(initialOptions.duration.inSeconds))
                : 'Video export UI is scaffolded. Tap Export to run with default options.',
            style:
                AppTypography.bodyMedium.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                if (legacyExport == null) {
                  Navigator.of(context).pop(true);
                } else {
                  Navigator.of(context).pop();
                  legacyExport(initialOptions);
                }
              },
              icon: const Icon(Icons.movie_creation_outlined),
              label: Text(legacyExport == null
                  ? l10n.looperExportGif
                  : l10n.exportTitle),
            ),
          ),
        ],
      ),
    );
  }
}
