import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/services/storage/preset_store.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/core/widgets/animated_widgets.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_fractals/shared/widgets/app_bottom_sheet.dart';

class PresetSheet extends StatefulWidget {
  /// Optional callback when batch export is requested.
  final VoidCallback? onBatchExport;

  const PresetSheet({Key? key, this.onBatchExport}) : super(key: key);

  @override
  State<PresetSheet> createState() => _PresetSheetState();
}

class _PresetSheetState extends State<PresetSheet> {
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _saving = false;
  bool _isInputFocused = false;
  Future<List<FractalPreset>>? _userPresetsFuture;
  String? _userPresetsModuleId;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() {
      if (mounted) setState(() {});
    });
    _focusNode.addListener(() {
      setState(() => _isInputFocused = _focusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<FractalController>();
    final presetStore = context.read<PresetStore>();
    final l10n = AppLocalizations.of(context)!;

    if (_userPresetsModuleId != controller.module.id) {
      _userPresetsModuleId = controller.module.id;
      _userPresetsFuture = presetStore.loadUserPresets(controller.module.id);
    }

    return AppSheetScaffold(
      maxHeightFactor: 0.85,
      icon: Icons.bookmark_rounded,
      iconGradient: LinearGradient(
        colors: [
          AppColors.secondary.withValues(alpha: 0.8),
          AppColors.secondaryDark,
        ],
      ),
      title: l10n.presetsTitle,
      subtitle: controller.module.displayName(l10n),
      onClose: () => Navigator.of(context).pop(),
      actions: widget.onBatchExport == null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                0,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('presetBatchExportButton'),
                  onPressed: widget.onBatchExport,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.collections_rounded),
                  label: Text(l10n.batchExportAllPresets),
                ),
              ),
            ),
      bodyPadding: const EdgeInsets.all(AppSpacing.lg),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Save new preset section
          SectionHeader(title: l10n.savePreset),
          const SizedBox(height: AppSpacing.sm),
          FadeIn(
            child: AnimatedContainer(
              duration: AppAnimations.normal,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                border: Border.all(
                  color: _isInputFocused
                      ? AppColors.primary.withValues(alpha: 0.4)
                      : AppColors.border.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: AppAnimations.normal,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.inputRadius),
                      border: Border.all(
                        color: _isInputFocused
                            ? AppColors.primary.withValues(alpha: 0.6)
                            : AppColors.border.withValues(alpha: 0.4),
                        width: _isInputFocused ? 1.5 : 1,
                      ),
                    ),
                    child: TextField(
                      controller: _nameController,
                      focusNode: _focusNode,
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: l10n.presetNameHint,
                        hintStyle: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textMuted,
                        ),
                        prefixIcon: Icon(
                          Icons.edit_rounded,
                          size: 20,
                          color: _isInputFocused
                              ? AppColors.primary
                              : AppColors.textMuted,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: GradientButton(
                      onPressed:
                          (_saving || _nameController.text.trim().isEmpty)
                              ? null
                              : () => _savePreset(
                                  context, controller, presetStore, l10n),
                      gradient: LinearGradient(
                        colors: [
                          AppColors.secondary.withValues(alpha: 0.9),
                          AppColors.secondaryDark,
                        ],
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Dark on purpose: this gradient is
                                // bright cyan, so the inherited light
                                // text measured 1.54:1 against it. Dark
                                // gives 12.8:1.
                                Icon(
                                  Icons.save_rounded,
                                  size: 20,
                                  color: AppColors.background,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Flexible(
                                  child: Text(
                                    l10n.savePreset,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.background,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Built-in presets
          SectionHeader(title: l10n.builtInPresets),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children:
                controller.module.builtInPresets.asMap().entries.map((entry) {
              return StaggeredItem(
                index: entry.key,
                itemDelay: const Duration(milliseconds: 40),
                child: _PresetChip(
                  label: _presetName(context, entry.value),
                  icon: Icons.auto_awesome_rounded,
                  isBuiltIn: true,
                  onTap: () {
                    controller.applyPreset(entry.value);
                    Navigator.of(context).pop();
                  },
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.xl),

          // User presets
          SectionHeader(title: l10n.userPresets),
          const SizedBox(height: AppSpacing.sm),
          FutureBuilder<List<FractalPreset>>(
            future: _userPresetsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      // This row lives only while the future resolves,
                      // which is why neither the layout nor the contrast
                      // gate saw it: unconstrained it overflowed by 37px
                      // at 1.3x on a 320-wide screen, and textMuted is
                      // 3.70:1 against the surface.
                      Flexible(
                        child: Text(
                          l10n.loadingPresets,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
              if (snapshot.hasError) {
                return FadeIn(
                  child: _ErrorState(
                    message: l10n.presetsLoadFailed,
                    onRetry: () {
                      setState(() {
                        _userPresetsFuture =
                            presetStore.loadUserPresets(controller.module.id);
                      });
                    },
                    l10n: l10n,
                  ),
                );
              }
              final presets = snapshot.data ?? [];
              if (presets.isEmpty) {
                return FadeIn(
                  child: _EmptyUserPresets(l10n: l10n),
                );
              }
              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: presets.asMap().entries.map((entry) {
                  final preset = entry.value;
                  return StaggeredItem(
                    index: entry.key,
                    itemDelay: const Duration(milliseconds: 40),
                    child: _UserPresetChip(
                      presetId: preset.id,
                      label: preset.name,
                      onTap: () {
                        controller.applyPreset(preset);
                        Navigator.of(context).pop();
                      },
                      onDelete: () => _confirmDeletePreset(
                        context,
                        controller,
                        presetStore,
                        preset,
                        l10n,
                      ),
                      onRename: () => _showRenameDialog(
                        context,
                        controller,
                        presetStore,
                        preset,
                        l10n,
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          // Bottom safe-area inset is handled by the shared frame.
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  Future<void> _savePreset(
    BuildContext context,
    FractalController controller,
    PresetStore presetStore,
    AppLocalizations l10n,
  ) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.presetNameRequired)),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final preset = FractalPreset(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        moduleId: controller.module.id,
        name: name,
        params: Map<String, Object>.from(controller.params),
        view: controller.view,
        createdAt: DateTime.now(),
      );
      await presetStore.saveUserPreset(preset);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    color: AppColors.success),
                const SizedBox(width: AppSpacing.sm),
                Text(l10n.presetSaved),
              ],
            ),
          ),
        );
      }
      _nameController.clear();
      setState(() {
        _userPresetsFuture = presetStore.loadUserPresets(controller.module.id);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.presetSaveFailed(e.toString()))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _confirmDeletePreset(
    BuildContext context,
    FractalController controller,
    PresetStore presetStore,
    FractalPreset preset,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        icon: Icons.delete_rounded,
        iconGradient: const LinearGradient(
          colors: [AppColors.error, AppColors.warning],
        ),
        title: l10n.deletePresetTitle,
        content: Text(l10n.deletePresetMessage(preset.name)),
        cancelLabel: l10n.buttonCancel,
        onCancel: () => Navigator.of(ctx).pop(false),
        confirmLabel: l10n.buttonDelete,
        destructiveConfirm: true,
        onConfirm: () => Navigator.of(ctx).pop(true),
      ),
    );
    if (confirmed != true) return;
    try {
      await presetStore.deleteUserPreset(preset.moduleId, preset.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.presetDeleted)),
        );
        setState(() {
          _userPresetsFuture =
              presetStore.loadUserPresets(controller.module.id);
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.presetDeleteFailed)),
        );
      }
    }
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    FractalController controller,
    PresetStore presetStore,
    FractalPreset preset,
    AppLocalizations l10n,
  ) async {
    final renameController = TextEditingController(text: preset.name);
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<String>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      builder: (ctx) => AppDialog(
        icon: Icons.edit_rounded,
        title: l10n.renamePresetTitle,
        content: TextField(
          controller: renameController,
          autofocus: true,
          style:
              AppTypography.bodyMedium.copyWith(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.renamePresetHint,
            hintStyle:
                AppTypography.bodyMedium.copyWith(color: AppColors.textMuted),
          ),
          onSubmitted: (v) {
            final trimmed = v.trim();
            if (trimmed.isNotEmpty) Navigator.of(ctx).pop(trimmed);
          },
        ),
        cancelLabel: l10n.buttonCancel,
        onCancel: () => Navigator.of(ctx).pop(),
        confirmLabel: l10n.buttonSave,
        onConfirm: () {
          final trimmed = renameController.text.trim();
          if (trimmed.isNotEmpty) Navigator.of(ctx).pop(trimmed);
        },
      ),
    );
    final newName = await navigator.push(route);
    // The field still uses its controller during the exit transition.
    await route.completed;
    renameController.dispose();
    if (newName == null || newName.isEmpty) return;
    try {
      await presetStore.updatePreset(preset.moduleId, preset.id, name: newName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.presetRenamed)),
        );
        setState(() {
          _userPresetsFuture =
              presetStore.loadUserPresets(controller.module.id);
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.presetRenameFailed)),
        );
      }
    }
  }

  String _presetName(BuildContext context, FractalPreset preset) {
    final l10n = AppLocalizations.of(context)!;
    if (preset.isBuiltIn) {
      if (preset.id == 'feedback_loop-tunnel') return l10n.feedbackTunnel;
      if (preset.id == 'feedback_loop-bloom') return l10n.feedbackBloom;
    }
    switch (preset.name) {
      case 'Default':
        return l10n.presetDefault;
      case 'Classic':
        return l10n.presetClassic;
      case 'Soft Glow':
        return l10n.presetSoftGlow;
      case 'Psychedelic':
        return l10n.presetPsychedelic;
      case 'Deep Bloom':
        return l10n.presetDeepBloom;
      default:
        return preset.name;
    }
  }
}

/// Keyboard apply stays local so nested rename/delete retain their own actions.
class _PresetApplyButton extends StatefulWidget {
  final VoidCallback onTap;
  final Widget Function(bool highlighted) builder;

  const _PresetApplyButton({
    super.key,
    required this.onTap,
    required this.builder,
  });

  @override
  State<_PresetApplyButton> createState() => _PresetApplyButtonState();
}

class _PresetApplyButtonState extends State<_PresetApplyButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: Semantics(
          button: true,
          child: PressableScale(
            onTap: widget.onTap,
            builder: (pressed) => widget.builder(pressed || _focused),
          ),
        ),
      );
}

class _PresetChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isBuiltIn;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.icon,
    required this.isBuiltIn,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _PresetApplyButton(
      onTap: onTap,
      builder: (isPressed) => AnimatedContainer(
        duration: AppAnimations.normal,
        // The apply surface defers hit testing to its child, so the chip itself
        // has to reach the minimum target — padding out empty space around a
        // 35px pill would not be tappable.
        constraints: const BoxConstraints(
          minHeight: AccessibleSizing.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: isPressed
              ? (isBuiltIn
                  ? AppColors.primary.withValues(alpha: 0.25)
                  : AppColors.secondary.withValues(alpha: 0.25))
              : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
          border: Border.all(
            color: isPressed
                ? (isBuiltIn
                    ? AppColors.primary.withValues(alpha: 0.6)
                    : AppColors.secondary.withValues(alpha: 0.6))
                : AppColors.border.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isPressed
                  ? (isBuiltIn ? AppColors.primary : AppColors.secondary)
                  : AppColors.textMuted,
            ),
            const SizedBox(width: AppSpacing.xs),
            // Flexible: preset names are user-supplied and the built-in ones
            // run long ("Lightning Strike"), so an unconstrained label
            // overflowed the row on a 320-wide screen at normal text scale.
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium.copyWith(
                  color: isPressed
                      ? (isBuiltIn ? AppColors.primary : AppColors.secondary)
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserPresetChip extends StatelessWidget {
  final String presetId;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onRename;

  const _UserPresetChip({
    required this.presetId,
    required this.label,
    required this.onTap,
    required this.onDelete,
    required this.onRename,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _PresetApplyButton(
      key: ValueKey('userPresetChip_$presetId'),
      onTap: onTap,
      builder: (isPressed) => AnimatedContainer(
        duration: AppAnimations.normal,
        constraints: const BoxConstraints(
          minHeight: AccessibleSizing.minTouchTarget,
        ),
        padding: const EdgeInsets.only(
          left: AppSpacing.md,
          top: AppSpacing.sm,
          bottom: AppSpacing.sm,
          right: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: isPressed
              ? AppColors.secondary.withValues(alpha: 0.25)
              : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
          border: Border.all(
            color: isPressed
                ? AppColors.secondary.withValues(alpha: 0.6)
                : AppColors.border.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bookmark_outline_rounded,
              size: 16,
              color: isPressed ? AppColors.secondary : AppColors.textMuted,
            ),
            const SizedBox(width: AppSpacing.xs),
            // Flexible so a long user-supplied name ellipsizes instead of
            // overflowing the row, and so the two icon buttons below keep
            // their full targets on a narrow screen.
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium.copyWith(
                  color:
                      isPressed ? AppColors.secondary : AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            // 48x48 around each 14px glyph: these were 22x22, less than a
            // quarter of the minimum target area, and one of them deletes.
            _ChipIconButton(
              tooltip: l10n.tooltipRenamePreset,
              icon: Icons.edit_outlined,
              onTap: onRename,
            ),
            _ChipIconButton(
              tooltip: l10n.tooltipDeletePreset,
              icon: Icons.close_rounded,
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyUserPresets extends StatelessWidget {
  final AppLocalizations l10n;

  const _EmptyUserPresets({required this.l10n});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.2),
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.bookmark_add_rounded,
            size: 32,
            color: AppColors.textMuted.withValues(alpha: 0.6),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.noUserPresets,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final AppLocalizations l10n;

  const _ErrorState({
    required this.message,
    required this.onRetry,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: AppColors.error, size: 20),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySmall.copyWith(color: AppColors.error),
            ),
          ),
          Flexible(
            child: TextButton(
              onPressed: onRetry,
              child: Text(
                l10n.actionRetry,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A 14px glyph inside a full 48x48 target, for the actions embedded in a
/// user preset chip.
class _ChipIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _ChipIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final targetSize = AccessibleSizing.minTouchTarget +
        Theme.of(context).visualDensity.baseSizeAdjustment.dx.clamp(0, 8);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
        child: SizedBox.square(
          dimension: targetSize,
          child: Center(
            child: Icon(icon, size: 14, color: AppColors.textSecondary),
          ),
        ),
      ),
    );
  }
}
