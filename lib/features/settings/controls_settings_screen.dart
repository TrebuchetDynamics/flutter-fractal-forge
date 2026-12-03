import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/services/storage/renderer_settings_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

class ControlsSettingsScreen extends StatelessWidget {
  const ControlsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<RendererSettingsService>();
    final order = settings.viewerToolOrder;
    final textTheme = Theme.of(context).textTheme;

    void moveTool(int from, int to) {
      final reordered = order.toList();
      reordered.insert(to, reordered.removeAt(from));
      settings.setViewerToolOrder(reordered);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.controlsTitle),
        leading: IconButton(
          icon: const BackButtonIcon(),
          tooltip: l10n.semanticBackButton,
          onPressed: () => Navigator.of(context).pop(),
          style: IconButton.styleFrom(
            minimumSize: const Size.square(48),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.controlsDragSensitivity,
                            style: textTheme.titleMedium),
                        Text(l10n.controlsDragSensitivityValue(
                            settings.dragSensitivity)),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: Slider(
                      value: settings.dragSensitivity,
                      min: RendererSettingsService.minDragSensitivity,
                      max: RendererSettingsService.maxDragSensitivity,
                      divisions: 15,
                      label: l10n.controlsDragSensitivity,
                      showValueIndicator: ShowValueIndicator.never,
                      semanticFormatterCallback:
                          l10n.controlsDragSensitivityValue,
                      onChanged: settings.setDragSensitivity,
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 48,
                    title: Text(l10n.controlsDoubleTapZoom),
                    value: settings.doubleTapZoomEnabled,
                    onChanged: settings.setDoubleTapZoomEnabled,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Semantics(
                    header: true,
                    child: Text(l10n.controlsViewerToolbar,
                        style: textTheme.titleMedium),
                  ),
                  for (final (index, tool) in order.indexed)
                    _ViewerToolSetting(
                      key: ValueKey(tool),
                      tool: tool,
                      visible: !settings.hiddenViewerTools.contains(tool),
                      onVisibilityChanged: (visible) =>
                          settings.setViewerToolVisible(tool, visible),
                      moveUp:
                          index == 0 ? null : () => moveTool(index, index - 1),
                      moveDown: index == order.length - 1
                          ? null
                          : () => moveTool(index, index + 1),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewerToolSetting extends StatelessWidget {
  const _ViewerToolSetting({
    super.key,
    required this.tool,
    required this.visible,
    required this.onVisibilityChanged,
    required this.moveUp,
    required this.moveDown,
  });

  final ViewerTool tool;
  final bool visible;
  final ValueChanged<bool> onVisibilityChanged;
  final VoidCallback? moveUp;
  final VoidCallback? moveDown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = switch (tool) {
      ViewerTool.previous => l10n.viewerBackCompact,
      ViewerTool.play => l10n.viewerPlayCompact,
      ViewerTool.controls => l10n.viewerEditCompact,
      ViewerTool.palette => l10n.viewerColorCompact,
      ViewerTool.randomFractal => l10n.viewerMixCompact,
      ViewerTool.saveShare => l10n.viewerSaveCompact,
      _ => throw ArgumentError.value(tool, 'tool'),
    };
    final moveButtonStyle = IconButton.styleFrom(
      minimumSize: const Size.square(AccessibleSizing.minTouchTarget),
    );
    return Row(
      children: [
        Expanded(
          child: SwitchListTile(
            contentPadding: const EdgeInsetsDirectional.only(end: 4),
            minTileHeight: 48,
            title: Text(label),
            value: visible,
            onChanged: onVisibilityChanged,
          ),
        ),
        IconButton(
          tooltip: l10n.controlsMoveToolUp(label),
          onPressed: moveUp,
          icon: const Icon(Icons.arrow_upward_rounded),
          style: moveButtonStyle,
        ),
        IconButton(
          tooltip: l10n.controlsMoveToolDown(label),
          onPressed: moveDown,
          icon: const Icon(Icons.arrow_downward_rounded),
          style: moveButtonStyle,
        ),
      ],
    );
  }
}
