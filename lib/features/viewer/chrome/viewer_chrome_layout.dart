import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';

/// The phone-landscape breakpoint shared by the catalog and viewer.
bool isShortLandscape(Size viewport) =>
    viewport.width > viewport.height && viewport.height < 500;

/// Where one viewer control surface is drawn, or that it is not drawn.
enum ViewerChromeSlot {
  /// The surface is not drawn.
  hidden,

  /// The surface is drawn at a fixed offset in the viewer stack.
  fixed,

  /// The surface is drawn inside the shared scroll column, below the header.
  ///
  /// Only the tools region uses this slot. When it does, it also draws the
  /// header at the top of its own column, because the header cannot stay fixed
  /// on a viewport that short.
  scrolled,
}

/// One computed layout for the viewer's control surfaces.
///
/// The viewer used to combine five flags inline across thirteen stacked
/// regions. This value type owns that arithmetic, so the short-viewport rules
/// can be asserted as data instead of by pumping a whole viewer at every size.
@immutable
final class ViewerChromeLayout {
  const ViewerChromeLayout({
    required this.header,
    required this.tools,
    required this.hudVisible,
    required this.hudHeight,
    required this.hudFullHeight,
  });

  /// Computes the layout from the viewer's current inputs.
  ///
  /// [usesCoreChrome] is the catalog-family gate. [showsCoreChrome] is the same
  /// gate with fullscreen-unobtrusive removed. [canPop] allows a back header for
  /// other families and for routes that capture instead of navigating.
  factory ViewerChromeLayout.compute({
    required double viewportHeight,
    required double topInset,
    required double bottomInset,
    required double overlayTop,
    required double normalHudHeight,
    required double minimumUsableHudHeight,
    required double compactRowHeight,
    double? railTouchTarget,
    double autoExplorePillHeight = 0,
    required bool usesCoreChrome,
    required bool showsCoreChrome,
    required bool controlsVisible,
    required bool hasTools,
    required bool canPop,
    required bool captureMode,
  }) {
    final hudFullHeight = normalHudHeight < minimumUsableHudHeight;
    final hudHeight = hudFullHeight
        ? math.max(0.0, viewportHeight - topInset)
        : normalHudHeight;

    // A fixed rail needs one target plus its 32px of padding and, when
    // exploring, room for the pill row below it. The horizontal toolbar
    // retains its existing clearance for the status pill.
    final minimumToolsHeight = railTouchTarget == null
        ? compactRowHeight + 40 + autoExplorePillHeight
        : railTouchTarget +
            32 +
            (autoExplorePillHeight == 0
                ? 0
                : autoExplorePillHeight + 2 * ViewerOverlaySlots.statusPadding);
    final toolsScrolled =
        viewportHeight - overlayTop - bottomInset < minimumToolsHeight;

    // A full-height HUD owns the viewport, and a scrolled tools column draws the
    // header itself, so neither may also place a fixed header.
    final headerHidden = (controlsVisible && hudFullHeight) ||
        (toolsScrolled && showsCoreChrome && !controlsVisible);
    final headerShown = showsCoreChrome || (!captureMode && canPop);
    final toolsShown = showsCoreChrome && !controlsVisible && hasTools;

    return ViewerChromeLayout(
      header: !headerShown || headerHidden
          ? ViewerChromeSlot.hidden
          : ViewerChromeSlot.fixed,
      tools: !toolsShown
          ? ViewerChromeSlot.hidden
          : (toolsScrolled
              ? ViewerChromeSlot.scrolled
              : ViewerChromeSlot.fixed),
      hudVisible: usesCoreChrome && controlsVisible,
      hudHeight: hudHeight,
      hudFullHeight: hudFullHeight,
    );
  }

  /// Placement of the viewer header.
  final ViewerChromeSlot header;

  /// Placement of the tools region.
  final ViewerChromeSlot tools;

  /// Whether the controls HUD is drawn.
  final bool hudVisible;

  /// Height of the HUD region, before it builds itself.
  final double hudHeight;

  /// Whether the HUD takes the viewport because it cannot fit its minimum.
  final bool hudFullHeight;

  /// Whether the tools region scrolls with the header.
  bool get toolsScrolled => tools == ViewerChromeSlot.scrolled;
}

/// Named placements for the viewer's overlay layers.
///
/// Each layer used to re-derive its own anchor from the safe insets. This value
/// type owns the anchors, so a new overlay names a slot and the order of the
/// layers stays visible in one place.
@immutable
final class ViewerOverlaySlots {
  const ViewerOverlaySlots({
    required this.insets,
    required this.overlayTop,
    required this.bottomPadding,
  });

  final EdgeInsets insets;

  /// First usable line below the header; banners and status chips start here.
  final double overlayTop;
  final double bottomPadding;

  static const statusPadding = 12.0;

  /// Full-width layer under the system status bar. Used by the header.
  Widget topFullWidth(Widget child) => Positioned(
        top: insets.top + 8,
        left: insets.left + 12,
        right: insets.right + 12,
        child: child,
      );

  /// Narrow top-right layer below the header. Used by banners and chips.
  Widget topTrailing(Widget child, {double? maxWidth = 240}) => Positioned(
        top: overlayTop,
        right: 12,
        child: maxWidth == null
            ? child
            : ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
      );

  /// Status pill on the canvas above the tools rail, away from the exit action.
  Widget bottomLeading(
    Widget child, {
    required double toolsClearance,
    double trailingButtonWidth = 0,
  }) =>
      Positioned(
        bottom: insets.bottom + toolsClearance,
        left: 0,
        // The status row already pads by the right safe inset.
        right: trailingButtonWidth == 0
            ? 0
            : math.max(0.0, AppSpacing.lg + trailingButtonWidth - insets.right),
        child: leadingStatus(child),
      );

  /// A canvas row next to chrome that owns its own vertical space.
  Widget leadingStatus(Widget child) => Padding(
        padding: EdgeInsets.fromLTRB(insets.left + statusPadding, statusPadding,
            insets.right + statusPadding, statusPadding),
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: child,
          ),
        ),
      );

  /// Bottom-right floating action. Used by the fullscreen exit control.
  Widget bottomTrailing(Widget child) => Positioned(
        right: AppSpacing.lg,
        bottom: bottomPadding + AppSpacing.xl,
        child: child,
      );
}
