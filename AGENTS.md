<!-- Generated: 2026-02-13 | Updated: 2026-02-13 -->

# Flutter Fractal Forge

## Purpose

Start with the [current product contract](PRD.md) and [workflow queues and history](docs/README.md#queues-and-history): GitHub issues/Orbi delivery, scoped Autowork tasks, and the historical archive have different owners.

Generated directory inventories in nested `AGENTS.md` files and the historical `AI_RULES.md` are snapshots, not current catalog counts, API examples or SDK pins. Keep applicable manual safety instructions; resolve volatile details through the [toolchain pin](fdroid/flutter.version), [manifest](pubspec.yaml), actual source and [documentation roles](docs/README.md#artifact-roles-and-evidence-boundaries).

## Third-party content and attribution

Everything that we did not write ourselves needs a row in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) in the same change: code,
shaders, formulas, palettes, images, fonts, text and data, and also techniques,
papers and visual ideas that were used without copying. Do not copy material
before you have read its licence. The allowed licences, the steps for a
Shadertoy shader and the clean-room steps are in
[docs/engineering/third-party-content.md](docs/engineering/third-party-content.md).
`flutter test test/docs/third_party_notices_test.dart` checks the registry.

## Key Files

| File | Description |
|------|-------------|
| `lib/main.dart` | App entry point, service initialization, root widget with Provider setup |
| `pubspec.yaml` | Dependencies and shader/asset declarations |
| `l10n.yaml` | Localization configuration |
| `analysis_options.yaml` | Dart analyzer rules |
| [PRD.md](PRD.md) | Current product contract |
| [docs/README.md](docs/README.md) | Documentation index and workflow queue owners |
| [tasks/items/](tasks/items/) | Scoped Autowork task records, not the GitHub/Orbi issue queue |
| [todo.archive.md](todo.archive.md) | Historical task bodies and provenance, not current eligibility |
| `docs/engineering/performance/PERFORMANCE.md` | Performance optimization notes |
| `docs/engineering/performance/SHADER_OPTIMIZATIONS.md` | GPU shader optimization strategies |

## Subdirectories

| Directory | Purpose |
|-----------|---------|
| `lib/` | Application source code - models, modules, services, features (see `lib/AGENTS.md`) |
| `shaders/` | 220+ GLSL fragment shaders for GPU fractal rendering (see `shaders/AGENTS.md`) |
| `research/fractals-library/` | 200 fractal definitions organized by mathematical category (see `research/fractals-library/AGENTS.md`) |
| `test/` | Unit and widget tests (see `test/AGENTS.md`) |
| `integration_test/` | Integration and screenshot tests (see `integration_test/AGENTS.md`) |
| `assets/` | App icons and 250+ catalog thumbnail images (see `assets/AGENTS.md`) |
| `scripts/` | Shell scripts for screenshots, emulator automation (see `scripts/AGENTS.md`) |
| `android/` | Android platform configuration |
| `ios/` | iOS platform configuration |
| `macos/` | macOS platform configuration |
| `windows/` | Windows platform configuration |
| `linux/` | Linux platform configuration |
| `web/` | Web platform configuration |

## For AI Agents

### Architecture Overview

```
State Management: Provider + ChangeNotifier (FractalController)
Rendering: GLSL fragment shaders via Flutter's FragmentShader API
Module System: Declarative EscapeTimeConfig catalog + custom builder functions
Navigation: HomeScreen -> Catalog -> Viewer (with FractalController per tab)
```

### Working In This Directory
- Build with: `flutter run -d linux`
- Flutter 3.47.9 stable / Dart 3.13.7, Flutter desktop (Linux primary)
- If local linker tooling is needed, keep it outside the repo and on `PATH`.
- Provider is used for DI; FractalController is the primary state holder
- Most fractals use the escape-time builder pattern (declarative config + shader)

### Key Patterns
- **Module system**: `FractalModule` defines a fractal type (id, shader, params, presets, uniform setter). Registered in `ModuleRegistry`
- **Escape-time catalog**: Standard fractals defined declaratively in `escape_time_catalog.dart`; custom fractals (Julia, Phoenix, Mandelbulb) have dedicated builders
- **Shader uniforms**: Each module's `setUniforms` callback maps Dart params to GLSL uniforms
- **Safe/boot modes**: `SAFE_MODE` and `BOOT_STEP` environment vars for incremental debugging

### Testing Requirements
- Select the SDK pinned by [`fdroid/flutter.version`](fdroid/flutter.version) (3.47.9 at this revision) and the provisioned cache via [Common offline integration gate](#common-offline-integration-gate); do not use an ambient SDK.
- Focused local unit/widget checks: `flutter test --no-pub` after locked offline dependency preparation. Widget tests use `pumpWidget` with mock stores/services.
- Full offline check: use the common gate below, including Cargo fmt/clippy/locked offline tests, analyzer, Flutter/Python/Bats tests and unchanged `pubspec.lock` and `rust/Cargo.lock`. Focused tests are not a full-gate result.
- Local device integration: `flutter test --no-pub integration_test/ -d <device-id>` requires an explicitly selected authorized target; Android uses the [designated Waydroid contract](docs/engineering/testing/waydroid-headless.md). This is not cross-platform or production-artifact qualification.
- Reserved-port Linux host-protocol integration: use [`scripts/run-native-integration.sh`](scripts/run-native-integration.sh) with a real `AUTOWORK_PORT_BASE` allocation, private `TMPDIR` and pinned `FLUTTER_ROOT`, following the [runbook recipe](docs/engineering/runbook.md#owned-linux-runtime-with-reserved-ports). A bare `flutter test integration_test/` is not that wrapper or its protocol/cleanup evidence. Device/browser and release qualification remain separate gates.

### Common Gotchas
- Class fields typed as `Object` do NOT get type-promoted in Dart; assign to local variable first
- `image` package v4.x API changes: `compositeImage` (not `copyInto`), frame list for GIF
- Shader assets must be registered in `pubspec.yaml` under `flutter.shaders`

## Dependencies

### External
- `provider` ^6.1.2 - State management
- `vector_math` ^2.1.4 - Math for 3D transforms
- `image` ^4.0.0 - Image encoding/export
- `shared_preferences` ^2.5.5 - Local persistence
- `path_provider` ^2.1.0 - File system paths
- `share_plus` ^13.2.0 - Share/export
- `url_launcher` ^6.3.2 - External links and deep links
- `package_info_plus` ^10.2.1 - App version metadata
- `fftea` ^1.5.0 - Fourier analysis
- `web` ^1.1.1 - Web target support

<!-- omh:agent-instructions:begin -->
## Common offline integration gate

Full check: ( AUTOWORK_CACHE="${AUTOWORK_CACHE:-$(git rev-parse --path-format=absolute --git-common-dir)/autowork-execution/cache}" && export AUTOWORK_CACHE && export FLUTTER_ROOT="$AUTOWORK_CACHE/flutter-3.47.9" && export PUB_CACHE="$AUTOWORK_CACHE/pub-cache" && export CARGO_HOME="$AUTOWORK_CACHE/cargo-1.95.0" && export RUSTUP_HOME="$AUTOWORK_CACHE/rustup-1.95.0" && test -x "$RUSTUP_HOME/toolchains/1.95.0-x86_64-unknown-linux-gnu/bin/cargo" && test -d "$CARGO_HOME/registry" && test -x "$FLUTTER_ROOT/bin/flutter" && test -d "$PUB_CACHE" && export PATH="$FLUTTER_ROOT/bin:$RUSTUP_HOME/toolchains/1.95.0-x86_64-unknown-linux-gnu/bin:/usr/bin:$PATH" && scripts/ci/offline-gate.sh --python-bin /usr/bin/python3 --json )

Setup: Full check selects the provisioned SDK/cache inside its own subshell. If `AUTOWORK_CACHE` is unset or empty, it uses `autowork-execution/cache` under the checkout's absolute Git common directory. This is the existing shared cache for canonical and detached worktrees, including runner checks without worker environment variables. An explicit `AUTOWORK_CACHE` still overrides that location. The command also selects the existing Rust 1.95.0 toolchain through `RUSTUP_HOME`, and the locked crate cache through `CARGO_HOME`. It requires their provisioned executable/registry plus the pinned Flutter executable and pub-cache directory; it installs nothing and does not fall back to the ambient SDK/cache. For focused commands, export `FLUTTER_ROOT="$AUTOWORK_CACHE/flutter-3.47.9"`, `PUB_CACHE="$AUTOWORK_CACHE/pub-cache"` and `PATH="$FLUTTER_ROOT/bin:/usr/bin:$PATH"` in the same order (set `FLUTTER_ROOT` before expanding it in `PATH`). This selects the pinned Flutter 3.47.9/Dart 3.13.7 and binds child `python3` invocations to the same existing interpreter as the gate's explicit `/usr/bin/python3`. Before running, compare `flutter --version` with `fdroid/flutter.version` and run `/usr/bin/python3 -c 'import sys, pytest, jinja2, markupsafe; print(sys.executable, sys.version, pytest.__version__, jinja2.__version__); assert callable(markupsafe.soft_str)'`. The ambient Python 3.14.7 lacks pytest; do not install packages or change host/profile state to repair this binding. Revalidate the provisioned imports on each host; see [MAIN-CHECK-01](docs/tasks/MAIN-CHECK-01.md) for module paths, the evidence discrepancy and verification limits.

Verification: run from the execution checkout root with the pinned isolated/provisioned Flutter SDK and existing Python/Bats tooling. The offline, lockfile-enforced preflight regenerates checkout-local package metadata, then runs additive Cargo fmt/clippy/test stages before the unchanged Flutter/Python/Bats families; do not copy a producer checkout's project-root binding into an export. Preserve and verify `pubspec.lock` and `rust/Cargo.lock`. Cargo uses `--locked --offline`, and clippy denies warnings. The final JSON line reports the terminal verdict, failed stage and exits for executed stages; absent later stages are NOT_RUN, not passed. Failed-stage diagnostics are printed in full, while complete private stage logs remain in the reported log directory. Setup refusal exits 2 with an explicit error before a stage summary exists. The command declaration is not a passing suite result. Missing tools, failed tests or timeouts must remain failures, not skipped success. Device/browser journeys and production/live qualification remain separate task gates. Do not use the device-changing pre-release gate as this offline command.
<!-- omh:agent-instructions:end -->

<!-- MANUAL: -->

## Standing release defaults

The owner confirmed these defaults on 2026-10-29. An explicit release request authorizes production publication of every qualified platform, including a partial subset when other platforms fail or are unavailable. **Do not ask for another approval just because only some platforms qualify.** Prepare and verify first, then publish the qualified subset automatically.

Production means the existing configured destinations: Play production/completed, published non-prerelease GitHub releases, and the existing production website. Draft or nonproduction output requires an explicit override. Keep every source, artifact, signing, device/browser, privacy, compatibility, evidence and readback gate. Missing proof remains a blocker, not a waived check. Owner update (2026-12-02): GitLab is not a release destination and not a CI executor; `./release.sh` does not push the GitLab mirror or create a GitLab release. The only GitLab contact is F-Droid's own `fdroiddata` merge request. This supersedes the 2026-11-29 GitLab update. Report every omitted platform and its exact reason.

These defaults apply to release requests, not ordinary coding, planning or documentation work. New destinations, paid capacity, credential changes and destructive operations outside existing consent are not implied. See the [canonical release policy](PRD.md#standing-release-defaults).

## Standing Android test target: Waydroid

The owner has already designated the existing headless Waydroid instance for Android testing (reaffirmed 2026-10-26). **Do not ask the owner to choose or authorize that test target again.** The observed ADB serial is `192.168.240.112:5555`, model `WayDroid_x86_64_Device`; revalidate its current serial rather than assuming the IP is permanent or selecting another connected device.

Use the [canonical Waydroid test-target contract](docs/engineering/testing/waydroid-headless.md#standing-owner-designation-use-this-waydroid-target). Its standing designation covers the documented app-testing/install/reinstall/uninstall cycle, including production-mode test builds. Encode the existing consent explicitly with matching `ANDROID_DEVICE` / `ANDROID_DISPOSABLE_DEVICE` or gate flags. An installed release-signed app alone is not a new authorization blocker. Coordinate active workers; do not reset the container, delete unrelated data, change other devices/profiles or infer publication authority. Waydroid results remain emulator/container evidence, not physical-device/hardware-GPU qualification; actual tests and technical gates still must run.

For Android release testing, **use Waydroid; do not demand a physical phone instead** or reopen target approval. Start with the [working Android test sequence](docs/engineering/testing/waydroid-headless.md#working-android-test-sequence): diagnose transport, apply the documented existing-instance routing recovery only when appropriate, reconnect/authorize, verify current serial/model/boot, then test. Separate physical-device/hardware claims remain separate. If ADB fails, follow the [transport diagnosis and reporting contract](docs/engineering/testing/waydroid-headless.md#release-preflight-and-exact-blocker-reporting): inspect the existing instance, try its normal ADB helper, verify the exact serial with `get-state`, and retain the actual error. `RUNNING` or “Established ADB connection” alone is not a working transport. Report a specific Waydroid connectivity/permission/contention failure with the next diagnostic command, not merely “Android device unavailable.” Do not hide an infrastructure failure as a passed gate.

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

This section localizes the Karpathy guardrails for `workspace-sidon/trebuchet-dynamics/flutter-fractal-forge`. Source inspiration: https://github.com/forrestchang/andrej-karpathy-skills at commit `2c60614`.

- Project family: Sidon fractal/rendering and visual-app workspace.
- Local focus: GPU/fractal rendering, Flutter/Electron apps, shaders, accessibility, and measurable visual behavior.
- Stack cues: Flutter/Dart.
- Evidence to prefer: test output, analyzer/linter output, screenshot/pixel checks when relevant, shader compile logs, frame/performance metrics, and exact UI state text.
- Surgical boundary: do not rely on visual vibes; validate rendering numerically and describe results in screen-reader-friendly text.
- For underspecified visual work, derive measurable acceptance criteria from existing patterns and accessibility requirements, implement a reversible improvement, and validate it. Escalate only a material unresolved product decision; continue other work.
<!-- karpathy-project-adjustment:end -->

<!-- autowork-local-authority:start -->
## Autowork: autonomous local progress

An Autowork invocation or recurring Autowork job authorizes routine local
repository improvement: plan, implement, test, document and make scoped local
commits. Choose reasonable reversible implementation details without waiting for
an owner, parent session or another profile to approve them. This section replaces
older owner-acknowledgement and blanket main-only development requirements for
that local work; it does not override product safety or explicit task exclusions.

- Read the current task and repository state. Repair attributable task metadata,
  links and missing backlog structure from source evidence; preserve existing
  decisions and never invent acceptance, ownership release or completed checks.
- If no task is runnable, inspect implementation, tests, docs and UI/accessibility
  for a concrete improvement. Record a bounded task with acceptance criteria and
  dependencies, then execute it. Keep a few independent ready tasks when evidence
  supports them; do not manufacture busywork or count planning as implementation.
- Separate offline implementation and tests from device, production and other
  live qualification. Complete the local task while retaining an explicit pending
  live task; never mark the combined feature qualified from offline evidence.
- Use supported isolated task branches/worktrees when needed. Keep one writer per
  workspace. A historical ACTIVE claim alone is not a permanent veto: check actual
  worker/session activity and candidate changes. Preserve prior work; adopt an
  idle candidate only after verifying it is no longer being written. If activity
  cannot be established, select non-overlapping work instead of guessing.
- The current Autowork coordinator may review and integrate its verified local
  changes into canonical main without a separate parent/owner acknowledgement.
  Serialize canonical writes, inspect fresh status, preserve unrelated dirty
  work, and use the supported integration path. Do not bypass runtime guards,
  repin evidence to hide drift, force-push, reset or discard another writer's work.
- After a repeated blocker, take a different concrete action in the same run:
  repair the local cause, execute independent work, or report one precise external
  input that is genuinely unavailable. Do not repeatedly audit the same hold.
- Run checks proportional to the change. Commit only attributable, verified work.
  Report task ID/title, actual changes, checks, commit, next task and exact remaining
  blocker. Distinguish local commit, integration, push and live acceptance.
- Existing explicit publication authority remains valid; this policy alone does
  not authorize remote publication, deployment, money movement, secret access or
  destructive/live operations. Preserve paused jobs and task-specific exclusions.
<!-- autowork-local-authority:end -->
