# A quick press on Edit randomizes the parameters; hold opens Controls

Accepted (owner decision, 2026-12-06): in the viewer toolbar, a quick press on the button with the caption Edit (`ViewerTool.controls`, key `viewerControlsButton`) randomizes the parameters of the current fractal. A hold (long press, Shift+Enter, or the screen-reader long-press action) opens the Controls panel. The Color button follows the same pattern: a quick press randomizes the palette and a hold opens the palette settings. The tooltip and the screen-reader label of Edit are "Randomize parameters" (`hudRandomizeTooltip`), because they must name the primary action.

The owner wants one press to give a new shape. The viewer is for exploration first, and the exact values are the secondary need.

This behaviour was added in commit `8e5d7cd6` (2026-11-11). Issue #197 (a playtest finding: "a tap on Edit opened nothing") swapped the two actions in commit `a29009cc` (2026-12-02), and this record restores them. A report that a tap on Edit does not open Controls describes the intended behaviour. It is not a defect, and it is not a reason to swap the actions again.

## Considered Options

- A tap opens Controls and a hold randomizes (issue #197). Rejected by the owner: it makes the frequent action the slow one.
- A tap opens a menu with both actions. Rejected: two presses for the frequent action.
- A tap randomizes and a hold opens Controls (this decision).

## Consequences

Controls stay reachable without a hold: Tools, then the Controls row (`viewerEditParametersAction`). Randomize parameters also stays in the Tools random options and in the Controls panel.

A person who expects Edit to open a panel sees the fractal change. If this needs a remedy, improve how the hold is taught (a hint, a tooltip text, the first-run tips). Do not change which action the quick press does.

`test/fractal/fractal_viewer_screen_widget_test.dart` (`Edit tap randomizes and Edit hold opens Controls`), `test/fractal/fractal_view_controls_test.dart` and `test/fractal/viewer_mobile_toolbar_test.dart` pin the two actions and the label. A change that makes them fail needs a new decision record from the owner that replaces this one, not an edit of the tests.

Tests and journeys that need the Controls panel hold Edit (`openViewerControlsHud` in `integration_test/helpers/ui_test_helpers.dart`) or use the Controls row in Tools.

## Amendment 2026-12-12

Accepted in [issue #602](https://github.com/TrebuchetDynamics/fractal-forge/issues/602): Randomize parameters now keeps `iterations` and `bailout` as well as the current palette. If no parameter can be randomized, it applies a randomly chosen built-in preset (including its view), excluding any preset that would leave the state unchanged after preserving those settings. With fewer than two built-in presets, the state stays unchanged. This applies to Edit, Tools and the Controls panel; Number Wall keeps its own randomization. Tap and hold actions and the Edit label remain unchanged.
