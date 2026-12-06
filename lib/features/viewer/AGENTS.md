<!-- Parent: ../AGENTS.md -->
<!-- Generated: 2026-02-13 | Updated: 2026-02-13 -->

# viewer

## Purpose

Full fractal viewer screen - the main interactive experience. Integrates the renderer, controls panel, presets, export options, and auto-explore into a cohesive viewing experience.

## Key Files

| File                         | Description                                                                                                                                                 |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `fractal_viewer_screen.dart` | `FractalViewerScreen` - full-screen fractal viewer with the controls HUD overlay, toolbar buttons (presets, export), and overlay widgets (debug, auto-explore) |
| `chrome/viewer_chrome_layout.dart` | `ViewerChromeLayout` - pure placement value for the header, tools and controls regions; the short-viewport rules are tested here as data |

## For AI Agents

### Working In This Directory

- Requires FractalController provided via Provider ancestor
- Known issue: `ProviderNotFoundException` if provider not wrapped around viewer route
- Assembles multiple feature widgets: renderer, controls, presets, export
- Toolbar provides access to presets sheet, export sheet
- A quick press on the toolbar's Edit button randomizes the parameters and a hold opens Controls. This is an owner decision; do not swap the two actions. See [ADR 0007](../../../docs/adr/0007-edit-quick-press-randomizes-parameters.md).
- Route owners can use a `GlobalKey<FractalViewerRouteState>` to read `isNavigationBlocked` before replacing controller state. The narrow handle covers export destination selection, active export flow, looper export selection, and coordinator-owned work; the concrete viewer state remains private.

### Testing Requirements

- `test/fractal/fractal_viewer_screen_widget_test.dart`

## Dependencies

### Internal

- `renderer/` - Fractal rendering
- `controls/` - Parameter controls
- `presets/` - Preset panel
- `export/` - Export dialogs
- `auto_explore/` - Auto-exploration
- `debug/` - Debug overlays

<!-- MANUAL: -->

<!-- karpathy-guidelines:start -->

## Karpathy-Inspired Agent Guardrails

Source: https://github.com/forrestchang/andrej-karpathy-skills at commit `2c60614`.

These guardrails supplement the local instructions above. Local project, safety, and user-specific rules win on conflict.

Tradeoff: they bias toward caution over speed for non-trivial work; use judgment for obvious one-line fixes.

### Think Before Coding

- State assumptions and choose the simplest reversible solution supported by repository evidence. Ask only when a missing decision prevents safe, authorized work; continue independent work meanwhile.
- Briefly record material tradeoffs and select a reasonable default for routine local work.
- Push back when a simpler approach meets the goal.

### Simplicity First

- Build the minimum code that solves the requested problem.
- Avoid speculative features, single-use abstractions, and unnecessary configurability.
- If the solution is growing large, stop and simplify before continuing.

### Surgical Changes

- Touch only files and lines required by the request.
- Preserve existing style, comments, and nearby code unless the task requires changing them.
- Clean up only dead code introduced by your own change; mention unrelated dead code instead of deleting it.

### Goal-Driven Execution

- Convert the request into verifiable success criteria before editing.
- For multi-step work, state a short plan with a verification check for each step.
- Loop until the relevant tests, builds, or manual checks prove the goal is met.

<!-- karpathy-guidelines:end -->

<!-- karpathy-project-adjustment:start -->

## Project-Specific Karpathy Adjustment

This section localizes the Karpathy guardrails for `workspace-sidon/trebuchet-dynamics/flutter-fractal-forge/lib/features/viewer`. Source inspiration: https://github.com/forrestchang/andrej-karpathy-skills at commit `2c60614`.

- Project family: Sidon fractal/rendering and visual-app workspace.
- Local focus: GPU/fractal rendering, Flutter/Electron apps, shaders, accessibility, and measurable visual behavior.
- Stack cues: Flutter/Dart.
- Evidence to prefer: test output, analyzer/linter output, screenshot/pixel checks when relevant, shader compile logs, frame/performance metrics, and exact UI state text.
- Surgical boundary: do not rely on visual vibes; validate rendering numerically and describe results in screen-reader-friendly text.
- For underspecified visual work, derive measurable acceptance criteria from existing patterns and accessibility requirements, implement a reversible improvement, and validate it. Escalate only a material unresolved product decision; continue other work.

<!-- karpathy-project-adjustment:end -->

## Autowork local execution

Follow the repository-root Autowork policy for autonomous local planning,
implementation, verification and scoped commits. Keep this directory’s technical
contracts and live-operation limits; ordinary local work needs no owner reply.
