import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_fractals/shared/widgets/app_bottom_sheet.dart'
    show AppSheetScaffold;

class LooperSheet extends StatelessWidget {
  final LooperController controller;
  final bool isExporting;
  final VoidCallback onClose;
  final VoidCallback onExportGif;

  /// Measures the two unblended endpoint rasters without moving the viewer.
  final Future<double> Function(LooperPlan)? measureSimilarity;
  final VoidCallback? onSuggestMiniCopy;

  /// Keeps looper feedback on the app messenger when embedded in the viewer.
  final ScaffoldMessengerState? feedbackMessenger;

  const LooperSheet({
    super.key,
    required this.controller,
    required this.isExporting,
    required this.onClose,
    required this.onExportGif,
    this.feedbackMessenger,
    this.measureSimilarity,
    this.onSuggestMiniCopy,
  });

  void _randomize(BuildContext context, int index, {bool append = false}) {
    final l10n = AppLocalizations.of(context)!;
    final label = LooperController.labelForIndex(index);
    final changed = !isExporting &&
        (append
            ? controller.addRandomPoint()
            : controller.randomizePoint(index));
    (feedbackMessenger ?? ScaffoldMessenger.of(context)).showSnackBar(SnackBar(
      content: Text(changed
          ? l10n.looperPointRandomized(label)
          : l10n.looperPointUnchanged(label)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AnimatedBuilder(
      animation: Listenable.merge([controller, controller.controller]),
      builder: (context, _) {
        final seconds = controller.duration.inSeconds;
        final secondsLabel = l10n.looperSeconds(seconds);
        final seamless = controller.kind == LooperKind.seamlessZoom;
        final crossfadeLabel =
            l10n.looperCrossfadeValue(controller.crossfadePercent);
        final identicalKeyframes = controller.hasIdenticalKeyframes;
        final loopReady = controller.canLoop && !identicalKeyframes;
        final (statusText, statusIcon) = switch (controller.points.length) {
          0 => (l10n.looperSetStartHint, Icons.looks_one_outlined),
          1 => (l10n.looperSetEndHint, Icons.looks_two_outlined),
          _ when seamless && !controller.supportsSeamlessZoom => (
              l10n.looperSeamlessUnsupported,
              Icons.info_outline
            ),
          _ when seamless && controller.seamlessKeyframesNeedCpu => (
              l10n.looperSeamlessCpuPrecision,
              Icons.info_outline
            ),
          _ when seamless && !controller.canLoop => (
              l10n.looperSeamlessDeeperB,
              Icons.info_outline
            ),
          _ when identicalKeyframes => (
              l10n.looperIdenticalKeyframes,
              Icons.info_outline
            ),
          final count => (
              l10n.looperReadyStatus(seamless ? 2 : count),
              Icons.check_circle_rounded
            ),
        };
        return AppSheetScaffold(
          inline: true,
          icon: Icons.loop_rounded,
          title: l10n.looperTitle,
          subtitle: l10n.looperSubtitle,
          onClose: onClose,
          bodyPadding: const EdgeInsets.all(AppSpacing.md),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  ChoiceChip(
                    label: Text(l10n.looperKeyframeLoop),
                    labelStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface),
                    selected: !seamless,
                    onSelected: isExporting
                        ? null
                        : (_) => controller.setKind(LooperKind.keyframes),
                  ),
                  ChoiceChip(
                    label: Text(l10n.looperSeamlessZoom),
                    labelStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface),
                    selected: seamless,
                    onSelected: isExporting
                        ? null
                        : (_) => controller.setKind(LooperKind.seamlessZoom),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                key: const ValueKey('looperWorkflowStatus'),
                container: true,
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.border.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        statusIcon,
                        color: loopReady
                            ? AppColors.success
                            : AppColors.primaryLight,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          statusText,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (controller.hasTrajectoryPoints)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    l10n.looperRandomUnavailableTrajectory,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('looperSetAButton'),
                    onPressed: controller.setAFromCurrent,
                    icon: Icon(controller.a == null
                        ? Icons.looks_one_outlined
                        : Icons.check_circle_rounded),
                    label: Text(l10n.looperSetA),
                  ),
                  IconButton(
                    key: const ValueKey('looperRandomizeAButton'),
                    tooltip: l10n.looperRandomizePoint('A'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: isExporting || !controller.canRandomizePoints
                        ? null
                        : () => _randomize(context, 0),
                    icon: const Icon(Icons.casino_outlined),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('looperSetBButton'),
                    onPressed: controller.a == null
                        ? null
                        : controller.setBFromCurrent,
                    icon: Icon(controller.b == null
                        ? Icons.looks_two_outlined
                        : Icons.check_circle_rounded),
                    label: Text(l10n.looperSetB),
                  ),
                  IconButton(
                    key: const ValueKey('looperRandomizeBButton'),
                    tooltip: l10n.looperRandomizePoint('B'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: isExporting ||
                            controller.a == null ||
                            !controller.canRandomizePoints
                        ? null
                        : () => _randomize(context, 1),
                    icon: const Icon(Icons.casino_outlined),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (!seamless)
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (var i = 2; i < controller.points.length; i++)
                      InputChip(
                        label: Text(l10n.looperUpdatePoint(
                            LooperController.labelForIndex(i))),
                        // Without this every delete affordance announces
                        // itself as the bare word "Delete", so a screen
                        // reader hears the same name once per keyframe with
                        // nothing to tell them apart.
                        deleteButtonTooltipMessage: l10n.looperRemovePoint(
                            LooperController.labelForIndex(i)),
                        onPressed: () => controller.setPointFromCurrent(i),
                        onDeleted: () => controller.removePoint(i),
                      ),
                    for (var i = 2; i < controller.points.length; i++)
                      IconButton(
                        key: ValueKey('looperRandomizePoint$i'),
                        tooltip: l10n.looperRandomizePoint(
                            LooperController.labelForIndex(i)),
                        constraints:
                            const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: isExporting || !controller.canRandomizePoints
                            ? null
                            : () => _randomize(context, i),
                        icon: const Icon(Icons.casino_outlined),
                      ),
                    if (controller.points.length >= 2)
                      ActionChip(
                        key: const ValueKey('looperAddPointButton'),
                        avatar: const Icon(Icons.add_rounded),
                        label: Text(l10n.looperAddPoint(
                            LooperController.labelForIndex(
                                controller.points.length))),
                        onPressed: controller.addPointFromCurrent,
                      ),
                  ],
                ),
              if (!seamless && controller.canLoop)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('looperAddRandomPointButton'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.casino_outlined),
                    label: Text(l10n.looperAddRandomPoint),
                    onPressed: isExporting || !controller.canRandomizePoints
                        ? null
                        : () => _randomize(context, controller.points.length,
                            append: true),
                  ),
                ),
              if (seamless) ...[
                if (onSuggestMiniCopy != null &&
                    controller.a != null &&
                    controller.supportsSeamlessZoom)
                  OutlinedButton(
                    key: const ValueKey('looperSuggestMiniCopyButton'),
                    onPressed: isExporting ? null : onSuggestMiniCopy,
                    child: Text(l10n.looperSuggestMiniCopy),
                  ),
                ExcludeSemantics(
                    child: Text('${l10n.looperCrossfade} · $crossfadeLabel')),
                MergeSemantics(
                  child: Semantics(
                    label: l10n.looperCrossfade,
                    value: crossfadeLabel,
                    slider: true,
                    child: Slider(
                      key: const ValueKey('looperCrossfadeSlider'),
                      max: LooperPlan.maxCrossfadePercent.toDouble(),
                      divisions: LooperPlan.maxCrossfadePercent,
                      value: controller.crossfadePercent.toDouble(),
                      label: crossfadeLabel,
                      semanticFormatterCallback: (value) =>
                          l10n.looperCrossfadeValue(value.round()),
                      onChanged: !loopReady || isExporting
                          ? null
                          : (value) =>
                              controller.setCrossfadePercent(value.round()),
                    ),
                  ),
                ),
                if (controller.plan case final plan?
                    when measureSimilarity != null && !isExporting)
                  _SimilarityHint(
                    key: ValueKey((plan.points[0], plan.points[1])),
                    measure: () => measureSimilarity!(plan),
                  ),
              ],
              const SizedBox(height: AppSpacing.lg),
              // Both sides bounded. Unbounded, this row overflowed to the
              // right from a 1.3x text scale upward — 31px at 1.3x on a
              // 360-wide screen and 547px at 3.0x on a 320-wide one.
              // Excluded from semantics because the Semantics below
              // carries the same name and value for the slider.
              ExcludeSemantics(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.looperDuration,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        l10n.looperDurationValue(seconds),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
              // Named, or the slider announces only "6s" and never says
              // what the 6 seconds are.
              MergeSemantics(
                child: Semantics(
                  label: l10n.looperDuration,
                  value: secondsLabel,
                  hint: l10n.semanticSliderAdjust('1', '15'),
                  slider: true,
                  child: Slider(
                    key: const ValueKey('looperDurationSlider'),
                    min: 1,
                    max: 15,
                    divisions: 14,
                    value: seconds.toDouble().clamp(1, 15),
                    label: secondsLabel,
                    onChanged: (value) => controller.setDuration(
                      Duration(seconds: value.round()),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  key: const ValueKey('looperPreviewButton'),
                  onPressed: loopReady ? controller.togglePreview : null,
                  icon: Icon(controller.isPlaying
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded),
                  label: Text(controller.isPlaying
                      ? l10n.looperStop
                      : l10n.looperPreview),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('looperExportGifButton'),
                  onPressed: loopReady && !isExporting ? onExportGif : null,
                  icon: const Icon(Icons.gif_box_rounded),
                  label: Text(l10n.looperExportGif),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SimilarityHint extends StatefulWidget {
  const _SimilarityHint({required super.key, required this.measure});

  final Future<double> Function() measure;

  @override
  State<_SimilarityHint> createState() => _SimilarityHintState();
}

class _SimilarityHintState extends State<_SimilarityHint> {
  // Bucket boundaries in 8-bit grey levels (0–255 mean absolute difference).
  static const closeMatchMax = 12.0;
  static const partialMatchMax = 32.0;

  late final Future<double> _difference = widget.measure();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final style =
        AppTypography.bodySmall.copyWith(color: AppColors.textSecondary);
    return FutureBuilder<double>(
      future: _difference,
      builder: (context, snapshot) {
        final difference = snapshot.data;
        if (difference == null) {
          return Text(
              snapshot.hasError
                  ? l10n.looperSimilarityUnavailable
                  : l10n.looperSimilarityPending,
              style: style);
        }
        final match = switch (difference) {
          <= closeMatchMax => l10n.looperCloseMatch,
          <= partialMatchMax => l10n.looperPartialMatch,
          _ => l10n.looperPoorMatch,
        };
        return Text(match,
            style: style,
            semanticsLabel: l10n.looperSimilaritySemantics(match, difference));
      },
    );
  }
}
