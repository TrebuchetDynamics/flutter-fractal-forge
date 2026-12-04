import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/looper/looper_controller.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_fractals/shared/widgets/app_bottom_sheet.dart'
    show AppSheetScaffold;
import 'package:flutter_fractals/shared/widgets/app_sheet_actions.dart';

/// Camera looper: one row per keyframe, playback actions pinned below.
class LooperSheet extends StatelessWidget {
  final LooperController controller;
  final bool isExporting;
  final VoidCallback onExportGif;

  const LooperSheet({
    super.key,
    required this.controller,
    required this.isExporting,
    required this.onExportGif,
  });

  void _randomize(BuildContext context, int index, {bool append = false}) {
    final l10n = AppLocalizations.of(context)!;
    final label = LooperController.labelForIndex(index);
    final changed = !isExporting &&
        (append
            ? controller.addRandomPoint()
            : controller.randomizePoint(index));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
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
        final points = controller.points;
        final seconds = controller.duration.inSeconds;
        final secondsLabel = l10n.looperSeconds(seconds);
        final canRandomize = !isExporting && controller.canRandomizePoints;
        final statusText = controller.a == null
            ? l10n.looperSetStartHint
            : controller.b == null
                ? l10n.looperSetEndHint
                : l10n.looperReadyStatus(points.length);
        final statusIcon = controller.a == null
            ? Icons.looks_one_outlined
            : controller.b == null
                ? Icons.looks_two_outlined
                : Icons.check_circle_rounded;
        return AppSheetScaffold(
          maxHeightFactor: 0.68,
          icon: Icons.loop_rounded,
          title: l10n.looperTitle,
          subtitle: l10n.looperSubtitle,
          onClose: () => Navigator.of(context).pop(),
          bodyPadding: const EdgeInsets.all(AppSpacing.md),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                key: const ValueKey('looperWorkflowStatus'),
                container: true,
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      statusIcon,
                      size: 20,
                      color: controller.canLoop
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
              if (controller.hasTrajectoryPoints)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    l10n.looperRandomUnavailableTrajectory,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              // A and B always have a row, so the first two steps are visible
              // before anything is captured. Every keyframe keeps its own
              // update, randomize and remove actions on its own row.
              for (var i = 0; i < math.max(2, points.length); i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: i < points.length
                      ? _KeyframeRow(
                          label: LooperController.labelForIndex(i),
                          point: points[i],
                          captureKey: _captureKey(i),
                          randomizeKey: _randomizeKey(i),
                          onCapture: () => controller.setPointFromCurrent(i),
                          onRandomize: canRandomize
                              ? () => _randomize(context, i)
                              : null,
                          onRemove: () => controller.removePoint(i),
                        )
                      : _EmptyKeyframeRow(
                          label: LooperController.labelForIndex(i),
                          setLabel: i == 0 ? l10n.looperSetA : l10n.looperSetB,
                          captureKey: _captureKey(i),
                          randomizeKey: _randomizeKey(i),
                          // B follows A; it cannot be set before A exists.
                          onCapture: i <= points.length
                              ? () => controller.setPointFromCurrent(i)
                              : null,
                          onRandomize: canRandomize && i <= points.length
                              ? () => _randomize(context, i)
                              : null,
                        ),
                ),
              if (controller.canLoop)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('looperAddPointButton'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.add_rounded),
                        label: Text(l10n.looperAddPoint(
                            LooperController.labelForIndex(points.length))),
                        onPressed: controller.addPointFromCurrent,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('looperAddRandomPointButton'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.casino_outlined),
                        label: Text(l10n.looperAddRandomPoint),
                        onPressed: canRandomize
                            ? () =>
                                _randomize(context, points.length, append: true)
                            : null,
                      ),
                    ),
                  ],
                ),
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
                    Expanded(
                      child: Text(
                        secondsLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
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
            ],
          ),
          // Pinned: with several keyframes the body scrolls, and the two
          // actions that use the keyframes must stay reachable.
          actions: AppSheetActions(
            pinned: true,
            stackBelow: MediaQuery.textScalerOf(context).scale(300),
            actions: [
              AppActionButton(
                key: const ValueKey('looperPreviewButton'),
                emphasis: AppActionEmphasis.secondary,
                icon: controller.isPlaying
                    ? Icons.stop_rounded
                    : Icons.play_arrow_rounded,
                label:
                    controller.isPlaying ? l10n.looperStop : l10n.looperPreview,
                onPressed: controller.canLoop ? controller.togglePreview : null,
              ),
              AppActionButton(
                key: const ValueKey('looperExportGifButton'),
                icon: Icons.gif_box_rounded,
                label: l10n.looperExportGif,
                onPressed: controller.canLoop && !isExporting
                    ? () {
                        Navigator.of(context).pop();
                        onExportGif();
                      }
                    : null,
              ),
            ],
          ),
        );
      },
    );
  }

  static Key _captureKey(int index) => ValueKey(switch (index) {
        0 => 'looperSetAButton',
        1 => 'looperSetBButton',
        _ => 'looperUpdatePoint$index',
      });

  static Key _randomizeKey(int index) => ValueKey(switch (index) {
        0 => 'looperRandomizeAButton',
        1 => 'looperRandomizeBButton',
        _ => 'looperRandomizePoint$index',
      });
}

const _rowRadius = BorderRadius.all(Radius.circular(12));
const _iconTarget = BoxConstraints(minWidth: 48, minHeight: 48);

class _KeyframeRow extends StatelessWidget {
  final String label;
  final LooperPoint point;
  final Key captureKey;
  final Key randomizeKey;
  final VoidCallback onCapture;
  final VoidCallback? onRandomize;
  final VoidCallback onRemove;

  const _KeyframeRow({
    required this.label,
    required this.point,
    required this.captureKey,
    required this.randomizeKey,
    required this.onCapture,
    required this.onRandomize,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pose = point.pose;
    return Container(
      padding: const EdgeInsets.only(left: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant.withValues(alpha: 0.72),
        borderRadius: _rowRadius,
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          // Read as one item: "A, x 0.120 · y -0.400 · 1.80×".
          Expanded(
            child: MergeSemantics(
              child: Row(
                children: [
                  _KeyframeBadge(label: label, filled: true),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      _summary(pose),
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            key: captureKey,
            tooltip: l10n.looperUpdatePoint(label),
            constraints: _iconTarget,
            onPressed: onCapture,
            icon: const Icon(Icons.center_focus_strong_outlined),
          ),
          IconButton(
            key: randomizeKey,
            tooltip: l10n.looperRandomizePoint(label),
            constraints: _iconTarget,
            onPressed: onRandomize,
            icon: const Icon(Icons.casino_outlined),
          ),
          IconButton(
            key: ValueKey('looperRemovePoint$label'),
            tooltip: l10n.looperRemovePoint(label),
            constraints: _iconTarget,
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  /// Symbols and numbers only, so it needs no translation. Non-breaking
  /// spaces keep each label with its value when the text wraps.
  static String _summary(LooperPose pose) =>
      'x\u00a0${_coordinate(pose.x, pose.z)} · '
      'y\u00a0${_coordinate(pose.y, pose.z)} · '
      '${pose.z.toStringAsPrecision(3)}×';

  /// Enough decimals to tell deep-zoom keyframes apart, never more than 12.
  static String _coordinate(double value, double zoom) {
    final decimals =
        zoom > 1 ? ((math.log(zoom) / math.ln10).ceil() + 3).clamp(3, 12) : 3;
    return value.toStringAsFixed(decimals);
  }
}

class _EmptyKeyframeRow extends StatelessWidget {
  final String label;
  final String setLabel;
  final Key captureKey;
  final Key randomizeKey;
  final VoidCallback? onCapture;
  final VoidCallback? onRandomize;

  const _EmptyKeyframeRow({
    required this.label,
    required this.setLabel,
    required this.captureKey,
    required this.randomizeKey,
    required this.onCapture,
    required this.onRandomize,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.sm),
          child: _KeyframeBadge(label: label, filled: false),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: OutlinedButton.icon(
            key: captureKey,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              alignment: AlignmentDirectional.centerStart,
            ),
            onPressed: onCapture,
            // The same capture icon as a set keyframe's Update action.
            icon: const Icon(Icons.center_focus_strong_outlined),
            label: Text(setLabel),
          ),
        ),
        IconButton(
          key: randomizeKey,
          tooltip: l10n.looperRandomizePoint(label),
          constraints: _iconTarget,
          onPressed: onRandomize,
          icon: const Icon(Icons.casino_outlined),
        ),
      ],
    );
  }
}

/// The keyframe letter. An empty slot's letter is decorative: its Set button
/// already names it.
class _KeyframeBadge extends StatelessWidget {
  final String label;
  final bool filled;

  const _KeyframeBadge({required this.label, required this.filled});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        excluding: !filled,
        child: Container(
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? AppColors.primary : Colors.transparent,
            borderRadius: const BorderRadius.all(Radius.circular(8)),
            border: Border.all(
              color: filled ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelLarge.copyWith(
              color: filled ? Colors.white : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
}
