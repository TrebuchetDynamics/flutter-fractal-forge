# System specification

## Scope and status

This document describes the current Flutter application architecture. Product intent is in [`../../PRD.md`](../../PRD.md); planned work remains identified in [`../../tasks/`](../../tasks/).

## Components and data flow

- `lib/main.dart` launches `DeferredStartupApp`; `lib/app/startup.dart` initializes services, and `FlutterFractalsApp` installs Provider dependencies.
- `ModuleRegistry` assembles `FractalModule` instances from declarative escape-time configs and dedicated builders.
- The catalog opens a selected module in `FractalViewerScreen`. The viewer's `FractalController` owns current module parameters and view state.
- Renderer policy selects a supported GPU path, an extended-precision GPU path, or CPU precision where a native CPU formula is available. GPU shaders are declared as assets in `pubspec.yaml`.
- Viewer features use the same controller state for controls, presets, history, export, wallpaper, and sharing.

## Rendering interface

Each module supplies a stable ID, shader asset, parameter definitions, presets, and a uniform setter. Shader uniform order and types are an interface contract between the module builder and its GLSL shader. Register shader assets under `flutter.shaders` in `pubspec.yaml` and cover module/shader compatibility with tests.

Rendering follows the capability policy in `lib/features/renderer/policy/`. Do not label a synthetic fallback as CPU precision. CPU refinement is available only when a native CPU formula supports the module. The renderer uses asynchronous Flutter shader/GPU operations and tiled CPU rendering; long-running CPU work must remain off the UI thread and support cancellation where the existing renderer contract provides it.

The pure Rust counterpart in [`precision.rs`](../../rust/crates/fractal-core/src/precision.rs)
accepts raw module/dimension/zoom/power operands and caller-supplied native-CPU and
perturbation facts. It does not own a registry or select the live renderer. The
Dart `PrecisionLadderPolicy` remains the oracle and production owner. Both retain
the 3D early return, perturbation-before-double-float precedence, exact Burning
Ship `power == 2` restriction and two-frame, module-scoped CPU hysteresis. Policy
zoom is not clamped through camera ingress. GPU ceilings depend on perturbation
capability, independently of Burning Ship's power restriction; CPU availability
never grants an unsupported module an exactness claim. See the
[precision parity checks](test-plan.md#rust-precision-policy-parity) for evidence
and limits.

## State and persistence

Provider supplies application dependencies. `ChangeNotifier`-based controllers expose mutable view state to widgets. Shared preferences and the project's storage services persist supported user settings and presets. Module IDs remain language-independent; localized display names are presentation values, not persistence keys.

History replay is controller-committed navigation. Sheet Back/Forward, entry and
favorite selection and Viewer Previous use `HistoryProvider.replayBack`,
`replayForward`, `replayEntry` or `replayFavorite` (`Future<bool>`). The existing
replay helper forwards `shouldCommit` and synchronous `onCommitted` to the real
`FractalController.loadState`; incremental replay is only for legacy test doubles.
Cursor-only compatibility methods are not the production replay interface.

A pending request cancels the old recording debounce but does not select or
persist its target. Repeated clicks resolve from the committed cursor; newest
request owns acceptance. Unchanged starting-view status notifications do not arm
a record; a real committed edit remains recordable with the ordinary 500ms
debounce and revokes the pending request. Clear, disposal, cursor changes and
sheet/viewer ownership loss also prevent late commits. Closing a sheet never
retries its request. Rejection or error leaves the committed cursor and forward
entries intact; errors are not converted to success.

At `onCommitted`, before controller observers, existing-entry replay selects the
extant ID without rewriting/reordering its saved payload. The de-duplication
anchor uses the controller's normalized committed snapshot, so clamping or
canonicalization cannot append a duplicate or truncate forward history. Favorite
navigation records that normalized snapshot at most once on acceptance (an
identical current location remains a no-op). An already-published callback is
never undone because reentrant work later makes the returned future false.
Saving current as favorite while replay is pending still saves the committed
entry. Storage schema, limits, exact integer strings and preference-write failure
acknowledgement/retry behavior are unchanged.

### Renderer shader recovery

Every successful shader program installation, whether freshly compiled or taken
from the shared cache, establishes one complete Ready state: selected program and
asset installed, retry count zero, loading false, error and details null, error
type unknown. A previous asset's terminal failure must not mask a valid cached
fractal. Selecting a valid cached or cold shader repairs the visible failure
without manual Retry or a cache flush; a genuinely failing current asset keeps
its error and retry diagnostics. Loading clocks, first-frame logging, epoch and
mounted guards, shared in-flight loads, LRU eviction and fragment release remain
unchanged. Cache storage and mounted-widget error state are separate dimensions.

## Failure behavior

- Shader loading or compilation failures must remain visible through renderer diagnostics or the UI's loading/error state; do not silently report a successful render.
- GPU health and precision policy can route eligible modules to a supported fallback. Unsupported precision must remain explicitly unavailable rather than implying correctness.
- Export, share, wallpaper, and platform integrations depend on the target platform. Their failure must not corrupt the viewer's current fractal state.
- Platform features and browser parity vary. See [`rendering/renderer_backend_matrix.md`](rendering/renderer_backend_matrix.md).
- The opt-in Rust probe reports load/version/snapshot errors through the existing zone crash reporter. It never changes renderer selection or viewer state. The adapter rejects reads after shutdown with `StateError`; generated opaque disposal rejects stale native handles. Shutdown is idempotent per adapter. Legacy capability sessions retain their explicit closed-session errors.

## Security and compatibility

The repository's privacy policy states that fractal processing is local. Do not add analytics, account, cloud-sync, or camera-data collection without approved product scope. Keep signing material and service credentials outside source control. Android, desktop, and web behavior are separately constrained by Flutter plugins and renderer support; consult the backend matrix and platform build configuration before claiming parity.

## Planned Rust engine boundary

The owner requested a staged Flutter-shell/Rust-engine migration. Its accepted
planning scope, engineering decisions, complete milestone map and first task batch
are in [the migration plan](../planning/refactor-plan.md#flutter-shell-and-rust-engine-migration).
The default-off version/create/snapshot probe below is implemented;
mathematical state and rendering migration remain future work. The
current components, shader interface and persistence behavior above remain normative
until each replacement has source-bound parity and platform evidence. Domain/render
crates must not depend on Flutter, Android, GPUI or widgets; the bridge/platform
adapter is the explicit exception. Preserve exact integer parameters, separate
module/catalog IDs, existing saved data and honest precision/export limitations.
The final boundary also includes Fourier/analysis, trajectories and exact/special
mathematical visualizations, not only fractal shaders; see
[ADR 0005](../adr/0005-rust-owns-all-mathematical-domain-logic.md).
Flutter still owns presentation calculations and platform I/O. The native
demonstration targets 60 Hz in a defined hardware/scenario pair and 120 Hz
additionally where supported, not a universal FPS guarantee; see
[ADR 0006](../adr/0006-native-demonstration-performance-is-target-specific.md).
These are future acceptance boundaries, not measured results.

The owner's later [RUST-CORE-01 refinement](../planning/refactor-plan.md#rust-core-01-bootstrap-refinement)
limits this bootstrap to two crates (`fractal-core` and `fractal-bridge`) and a
persistent neutral snapshot probe. RUST-CORE-PRECISION adds the pure policy and
source-bound differential harness described above, without bridge or renderer
routing changes. Defer `fractal-render` until CPU rendering. Core has no
Flutter/Dart, Android, GPUI, bridge or wgpu dependency. The retained three-crate
foundation remains in Git history. Existing StateSession/camera transport is
preserved, but this bootstrap adds no camera commands or viewer state ownership.
Registry migration and GPU work remain outside this task.

### Isolated Rust workspace foundation

The [workspace](../../rust/Cargo.toml) contains two nonpublishable packages:
`fractal-core` (domain) and `fractal-bridge` (depends on core).
The unused render placeholder has been removed. Its false-rendering capability
descriptor now lives in bridge, preserving existing callers. Core provides the read-only
[`CatalogBaseline::from_jsons`](../tasks/RUST-M3-CATALOG-PARITY.md) API for the
four schema-1 catalog envelopes. Its inert `session::Session` candidate owns
ordinary module/parameter/scalar-view state and ordered atomic transactions.
The separate bridge `StateSession` exposes this candidate without app routing;
see [the transport result and remaining proof](../tasks/RUST-M2-BRIDGE.md).
Core uses the locked pure-domain serde/arithmetic graph:
`serde`/`serde_core`/`serde_derive` 1.0.229, `serde_json` 1.0.108 with
`arbitrary_precision`/`raw_value`, `itoa` 1.0.18, `ryu` 1.0.23, and derive dependencies
`proc-macro2` 1.0.107, `quote` 1.0.47, `syn` 3.0.9 and `unicode-ident` 1.0.27.
Exact [Number Walls grid arithmetic](../tasks/RUST-M2-GRID.md) adds only
`num-bigint` 0.4.6 with default std support, `num-integer` 0.1.47,
`num-traits` 0.2.19 and its build dependency `autocfg` 1.5.1.
No rand/serde arithmetic features or platform dependencies are enabled.
Only the bridge depends on the pinned `flutter_rust_bridge = "=2.13.0"` runtime.
The foundation seam still exposes these APIs:

- `engine_version() -> String` returns `0.1.0`, the Rust engine version,
  not the Flutter app version.
- `engine_capabilities() -> EngineCapabilities` returns `rendering = false`.
  Its `to_json() -> String` representation is `{"rendering":false}`.
  This describes Rust support only, not the existing Flutter renderer.

There are no Rust renderers. App state ownership, persistence, shaders and routing
are unchanged; the candidate state transport is inert.
The foundation and opt-in bridge do not qualify M1: actual installed Linux/Waydroid
smoke and lifecycle evidence remain required by the migration plan.

Use Rust `1.95.0` with `rustfmt` and `clippy`, as pinned in
[`rust-toolchain.toml`](../../rust/rust-toolchain.toml).
After provisioning the toolchain and locked dependencies, run
[`scripts/ci/rust-check.sh`](../../scripts/ci/rust-check.sh).
It checks the compiler version, formatting, clippy with denied warnings, and
workspace tests using the locked, offline dependency graph.
Inline tests cover the bridge version, nonrendering capability JSON shape, and
the core dependency boundary across features, targets, build and dev edges.
The guard rejects Flutter/Dart, Android/JNI, GPUI and wgpu families while admitting
ordinary pure-Rust dependencies. No rendering implementation is moved into core.

The path-scoped [GitHub workflow](../../.github/workflows/rust.yml) provisions
the pinned toolchain and fetches locked dependencies in its disposable check job.
It runs the same offline script without publishing or signing.
Existing Flutter, GitLab and release lanes are unchanged.

### Opt-in native engine probe

[`RustEngineAdapter`](../../lib/core/services/engine/rust_engine_adapter.dart)
loads the native bridge only with `--dart-define=RUST_CORE=true`, and never on Web.
The normal startup path wraps the existing UI in a
[`RustEngineProbe`](../../lib/core/services/engine/rust_engine_probe.dart) owner.
It creates one persistent handle and releases it when disposed, including late
initialization after unmount. Safe/diagnostic boot paths remain unchanged.
A successful probe uses the existing `AppLogger.instance.info` API in category
`engine`, with structured `version`, `sessionId` and `revision` strings. It does not bypass the logger sinks
with `debugPrint`. Disabled/Web probes produce no native probe event.
This is diagnostics only, not a controller, renderer or export owner. Default-off
and Web builds require no Rust library; Web excludes the native loader with a
conditional import even when the flag is true.

The bootstrap surface in [`api.rs`](../../rust/crates/fractal-bridge/src/api.rs)
is synchronous `engine_version()`, `create_engine()` and
`engine_snapshot(engine: &EngineHandle)`. Generated opaque disposal releases the
handle. Reads borrow it rather than consuming it. Snapshots carry process-local
session identity, revision `u64` (Dart `BigInt`) and six `f64` view fields:
center_x, center_y, zoom, rotation_x, rotation_y, rotation_z. Center retains Dart
pan semantics. Neutral state has zero center/rotation and zoom 1. Revision starts
at zero; repeated reads are stable. Internal commits reject nonfinite fields and
checked revision overflow before changing state. No mutation endpoint crosses FFI.
The neutral snapshot is never applied to the viewer.
Legacy `Engine::new()`, `capabilities()` and `shutdown()` remain available.
They retain independent closure, false rendering and explicit closed-read errors.
The adapter rejects reads after shutdown and disposes its opaque handle once.
Transport initialization is shared, not the engine. Load/protocol failures propagate.

The separate opaque `StateSession::new()` validates four envelope strings once
through core and assigns a checked process-local `u64` identity. Typed
`StateCommand`/`StateValue` constructors and `StateCamera`/`StateView` payloads feed
`apply_batch(session_id, expected_revision, commands)`. One lock serializes it with
`snapshot()` and idempotent `shutdown()`. Read-only `StateSnapshot` handles retain
copies; their parameter/view getters return detached copies. Generated Dart uses
`BigInt` and unsigned 64-bit codecs for identity/revision, not `double`. Exact
numbers travel as decimal representations, exact text remains text, and raw
floats can carry nonfinite input for core normalization. Opaque typed payloads
avoid a new Freezed dependency. This package seam does not change `Engine`, the
app adapter or startup. [Offline Rust/build evidence](../tasks/RUST-M2-BRIDGE.md)
is not installed state-session transport proof or full M2/M3 qualification.

[`fractal_engine_bridge`](../../packages/fractal_engine_bridge/pubspec.yaml) owns
Linux CMake and Android Gradle/NDK integration. These build rules run Cargo only
when the Dart flag is true, use `--locked --offline`, and bundle
`libfractal_bridge.so`. Android builds the requested armv7, arm64 and/or x86_64
ABIs using NDK `28.2.13676358`; the current build script requires a Linux host.
Missing Cargo, target standard libraries, NDK or locked crates fail explicitly.
No Android app signing/build configuration is replaced.

Rust runtime, Dart runtime and codegen are all pinned exactly to **2.13.0**. The app's
`pubspec.lock` is the Dart lock authority for the local plugin; it has no separate
lockfile. The plugin includes the repository's Apache-2.0 license text in
[`LICENSE`](../../packages/fractal_engine_bridge/LICENSE). Release notices resolve
this local package through checkout-local Pub metadata and hosted dependencies
through `PUB_CACHE`; missing licenses remain a failure, as described in
[the release pipeline](release/PIPELINE.md#multi-lane-campaign).
Generated bindings are committed under the plugin's `lib/src/rust/` and
`rust/crates/fractal-bridge/src/frb_generated.rs`. Web glue is generated for
Web type completeness, but the app never initializes it or loads WASM. Regenerate from
the repository root using [`flutter_rust_bridge.yaml`](../../flutter_rust_bridge.yaml):

```sh
# Provision once in an isolated cache, with the pinned Rust/Flutter tools on PATH.
cargo install flutter_rust_bridge_codegen --version 2.13.0 --locked --root "$AUTOWORK_CACHE/flutter-rust-bridge-2.13.0"
cargo install cargo-expand --version 1.0.127 --locked --root "$AUTOWORK_CACHE/cargo-expand-1.0.127"
scripts/ci/rust-bridge-codegen.sh
```

Use an isolated `CARGO_HOME` and the pinned Rust toolchain, including `rustfmt`.
Put both installed tools on `PATH`. Do not let codegen install a newer cargo-expand
implicitly. For every Flutter check, including the coordinator's merged-tree gate,
select the provisioned SDK and package cache before resolving dependencies.
The executable [root Full check declaration](../../AGENTS.md#common-offline-integration-gate)
embeds this setup and calls `scripts/ci/offline-gate.sh`. If `AUTOWORK_CACHE` is
unset or empty, the declaration locates the existing shared cache under Git's
absolute common directory. This also works in the runner's detached worktrees
without worker environment variables. Explicit cache overrides remain supported;
missing cache inputs fail rather than selecting ambient tools. The runner does
not need to interpret Setup prose. Focused commands use the same environment:

```sh
export FLUTTER_ROOT="$AUTOWORK_CACHE/flutter-3.47.9"
export PUB_CACHE="$AUTOWORK_CACHE/pub-cache"
export PATH="$FLUTTER_ROOT/bin:/usr/bin:$PATH"
flutter --version
flutter pub get --offline --enforce-lockfile
```

Compare the SDK version with `fdroid/flutter.version`. The provisioned cache must
contain `flutter_rust_bridge` 2.13.0 and its locked dependencies. An ambient cache
without that package fails offline resolution, even if another cache contains it.
Keep `pubspec.lock` unchanged during this preflight. Missing packages are setup
failures, not reasons to relax the lock or silently skip the bridge.

Generate twice and compare SHA-256 inventories of
`lib/core/services/engine`, `rust/crates/fractal-bridge` and
`packages/fractal_engine_bridge`, excluding build/target output. Matching hashes
prove deterministic glue only, not platform or installed execution.

The focused [adapter tests](../../test/migration/rust_engine_adapter_test.dart)
cover default-off/Web no-load, visible failures and independent idempotent closure.
Rust workspace tests exercise the real session API. The
[native smoke fixture](../../integration_test/migration/rust_engine_smoke_test.dart)
uses real FRB calls (including a closed native handle), not mocks. Compile it with
`flutter build linux --debug --no-pub --dart-define=RUST_CORE=true -t integration_test/migration/rust_engine_smoke_test.dart`
and the equivalent `flutter build apk` command. Also compile the ordinary Web app
with both flag values. These offline checks do not establish installed execution.
All seven current M0 fixtures and historical receipts remain unchanged.
Exact Git-original bytes from `8345b8e2` are archived under
[`migration/baseline/original/`](../../migration/baseline/original/).
The [transition sidecar](../../migration/baseline/provenance-transitions.json)
separates historical original-to-current custody from the bridge transition.
The comparator pins retained canonical bytes, original/current fixture hashes,
complete before/after maps, exact changed/added sets and source-set digests.
Removals and nonbinding semantic/metadata drift fail, including during export.
The sidecar records the base revision and a complete current-binding fingerprint;
it does not contain its own checksum. Eleven source-map sets cover five
inventories, two replays, three oracles and reference sources for both manifests.

The [scoped comparison repair](../tasks/source-bound-review-gates.md#scoped-reconciliation--2026-11-10)
permits only pubspec bindings plus its eight named harness paths for bootstrap.
An optional accessibility stage has its own localization/harness policy, not a
union allowlist. Complete-map adjacency determines order and must reach freshly
collected sources. Unknown, duplicate, disconnected or ambiguous stages fail.
The historical Burning Ship repair never permits a future shader change.

Reference checks first run the unchanged clock-only validator against its complete
original fixture set and recorded clock-after map. The composition layer then
checks the separate task stages against current sources. It inventories every
baseline file, verifies exactly seven pinned archives plus the named bootstrap
sidecar, and rejects unknown additions or missing/changed originals. The existing
clock sidecar and independent fixture anchor remain unchanged. Both reference
manifests retain all backend, image readback, health, shader and variance checks.
Two identical private scratch exports must verify all twelve retained document
comparisons before transition metadata is finalized; no fixture is promoted. Native viewer
evidence bundles the four unchanged M0 PNGs and manifest. It records exact
same-target/backend before/during/after pixel/state equality and measured,
attributed cross-backend variance through integration `reportData`.
Compilation alone does not qualify that producer or the native bridge.

Pending M1 live qualification must follow
[the owned Linux runtime](runbook.md#owned-linux-runtime-with-reserved-ports) and
[the designated Waydroid contract](testing/waydroid-headless.md#standing-owner-designation-use-this-waydroid-target).
For Linux, with a task-private `TMPDIR`, actual `AUTOWORK_PORT_BASE` lease and pinned SDK, run:

```sh
autowork-run timeout --kill-after=10s 660 bash scripts/run-native-integration.sh integration_test/migration/rust_engine_smoke_test.dart --timeout 600 --dart-define=RUST_CORE=true --dart-define=FORCE_GPU_RENDER=true
```

Both native execution commands require `RUST_CORE=true` and
`FORCE_GPU_RENDER=true`; otherwise the viewer fixture fails rather than accepting
a placeholder. Pass both defines to the Android `flutter drive` command too.
Require `protocol_success: true`, exit 0 and no remaining owned PIDs. Do not use
`flutter test -d linux`. Waydroid installed execution must revalidate transport and
serial, encode standing disposable-target consent, and coordinate target ownership
with `ACAD-013-4142ef42`. Neither live journey is run by this offline task.

## Interfaces not present

The app has no repository-owned HTTP API, database migration interface, or server deployment contract. The web preview is a static Flutter build published through the separately documented deployment procedure. No OpenAPI document applies.

## Gaussian moat walking visualization

Status: Accepted

Source: [Accepted feature outcome](../../PRD.md#gaussian-moat-walking-visualization). The owner requested planning and backlog persistence. No implementation, automatic execution, new dependency or publication is authorized by this section. The bounded implementation choices below are reversible engineering decisions inside that outcome.

### Local execution authority

The owner now explicitly prioritizes `GAUSS-MOAT-001`, authorizes `GAUSS-MOAT-01-MAP` implementation, relevant checks and a scoped local commit, and asks for dependency-ready continuation. Preserve unrelated edits and any live worker. This supersedes the earlier planning-only execution restriction for authorized local slices, not their mathematics or acceptance. The parent coordinates `GAUSS-MOAT-02-WALK` and `GAUSS-MOAT-04-GROWTH` after checked implementation and required review. Keep `GAUSS-MOAT-03-QUALIFY` live/platform qualification distinct and unclaimed until observed. Quaternion scope/IDs remain preserved; do not silently change the focus before the Gaussian milestone's frontier is reconciled. No push, release, deployment or recurring timer is authorized.

### Current evidence and integration boundary

Source-status correction (2026-11-20): [the viewer](../../lib/features/viewer/fractal_viewer_screen.dart) now opens [GaussianMoatMap](../../lib/features/viewer/gaussian_moat_map.dart) from the existing `gaussian_prime_lattice` entry's Walk mode. The exact bounded map, walking/component overlay and radius-growth controls are integrated on main. The original architecture and broader planned limits below remain design history/acceptance targets, not a statement that the feature is absent or every target is qualified. The [current PRD evidence table](../../PRD.md#gaussian-moat-walking-visualization) separates integration, test source, execution and release inclusion.

The existing `gaussian_prime_lattice` entry is defined in `lib/core/modules/builders/escape_time_catalog/research_batches/batch_26_tenth_wave_research.dart:239–267`. Its shader is `shaders/number_theory/gaussian_prime_lattice_gpu.frag`, declared in `pubspec.yaml`. The shader's `primeInt()` tests odd divisors only through 127; its scale clamp does not bound coordinates after pan/zoom. Do not derive authoritative graph vertices from that shader. The old `f0786_gaussian_integer_lattice_fractal` research-ledger path is not a live module, and `gaussian_prime_spiral` is only a planning candidate.

`ModuleRegistry._buildAll()` gives existing catalog IDs precedence over duplicate custom builders. `CatalogRepository.fromRegistry()` already owns discovery. Reuse the current module rather than create a duplicate registration. Reuse `FractalController.selectModule()`, `updateParam()` and reset lifecycle; keep walk history transient, not in shader uniforms or existing persisted preset schemas.

Graph evidence: fresh scoped code-only Graphify graph; `ModuleRegistry` at `lib/core/modules/module_registry.dart:64`, `FractalRenderer` at `lib/features/renderer/widgets/renderer/fractal_renderer.dart:107`, and `FractalCanvas` at `lib/features/renderer/widgets/canvas/fractal_canvas.dart:6`. Extracted `FractalCanvas` inherits `CustomPainter`. Queries: `ModuleRegistry buildEscapeTimeCatalogModules FractalModule`, `FractalViewerScreen FractalRenderer FractalCanvas`, `_wrapWithGestures _onJuliaDualTap FractalCanvas`. Coverage is partial: 272 copied Dart files; shaders, docs, external proofs and controller semantics were read separately. The graph has 20 self-loops and duplicate-label normalization warnings; source corroboration governs behavior claims.

### Smallest complete design

1. Add a module-specific exact Dart lattice model and a small painter/interaction mode. Reuse app components, theme, catalog identity and navigation. Do not add a generic graph framework, server, external prime API or dependency.
2. Engineering defaults: compute the square `[-B, B] × [-B, B]`, initially `B=32`, with a hard cap `B=128`. The viewport can pan/zoom without silently expanding computation. Display the current domain and explicitly uncomputed out-of-domain space in exact walk mode.
3. Off-axis `a+bi` is prime iff the integer `a²+b²` is ordinary prime. On either axis, the absolute nonzero coordinate must be ordinary prime and congruent to `3 mod 4`. Origin and units are excluded. Include all signs, conjugates and axis primes. A bounded ordinary-prime sieve up to `2B²` is sufficient; do not use floating-point primality or approximate shader classification for this mode.
4. Represent the step limit internally as integer squared distance `k`, initially `k=2`, bounded to `1..100`. Present maximum Euclidean distance `sqrt(k)` and its squared value clearly. Connect distinct prime points iff `Δa²+Δb² <= k`; equality is legal. Use bounded integer arithmetic consistently on native and web.
5. Compute neighbors from bounded displacement offsets and point membership, not a stored all-pairs graph. Keep one bounded component search separate from the visited path. Apply the chunk, cancellation and job-count limits below; do not add speculative worker infrastructure.
6. A selected prime starts a self-avoiding path. Preview candidates and commit via Step. Show legal next moves; reject composites, out-of-domain points, repeated points and overlong steps without altering the path. Offer undo and reset. Changing domain or step limit resets the path with explicit feedback so stale steps never appear valid.
7. A component overlay shows the entire reachable cluster from the starting prime, independent of path history. A trapped chosen walk is not a maximum-path result. Any possible allowed displacement from a reached point outside the domain marks the result truncated/unknown beyond bounds. Otherwise say exhausted within the computed domain. Neither state is a certificate of the infinite theorem.
8. Map input and painter coordinates through one tested transform, including pan, zoom, pane dimensions and orientation. Preserve ordinary gestures. Provide a keyboard-accessible list/control alternative and textual coordinate, path-length, component-count and boundary status; do not depend only on color or create one semantics node for every plotted point.
9. Place the exact plot and overlays inside the actual export capture boundary. `FractalRenderer` currently captures at its `RepaintBoundary`; a viewer-level overlay outside it is not automatically exported. Keep compare/Fourier panes, CPU fallback and visual effects explicit: support and test correct alignment, or disable incompatible walk-mode controls with an explanation. Never silently show a different exact graph.

### UI layout and interaction contract

This refinement supplies engineering details for the existing accepted tasks. It does not approve implementation or alter global task priority. Reuse `FractalControlsHud`, existing viewer toolbar/actions and `AppBottomSheet` styling; do not add a second viewer shell. The Gaussian entry exposes **Explore** (existing shader) and **Walk** (exact bounded data) modes. Quaternion access is one **Quaternion slice** action from this experience, not another Gaussian/Julia catalog entry. Returning from the companion restores the Gaussian view; graph histories are transient and are not silently saved as shader presets.

- Narrow layout (available width below 768 logical pixels): keep the plot central. Show a compact, wrapping top status with current point, maximum jump `R=sqrt(k)`, steps and boundary state. Place **Step**, **Undo**, **Reset walk** and **Controls** in a bottom safe-area strip, allowing two rows. Controls expand the existing HUD; advanced domain/slice inputs and **About the math** use an `AppBottomSheet`. Scroll panel contents when height/text scale is constrained, not the primary status off-screen. Keep essential actions reachable at 320px width and 2× text scaling. Plot taps behind an open sheet are blocked.
- Wide layout (768px and above, when content fits): reserve a 280–320 logical-pixel side panel for the same controls and details. The plot uses the remaining pane's actual dimensions. Fall back to the stacked/scrollable layout when enlarged text makes the panel unusable. Do not stretch touch targets or duplicate the controls in both HUD and panel.
- Always visible: mode/title, selected coordinates, current jump bound, path steps (edges, not vertices), component completion state and domain-limit badge. Hide a final component count until the search completes; while computing, say **Computing**, optionally with a clearly labeled visited-so-far count. **Truncated — outside domain unknown** must remain visible, not only in an About sheet.
- Controls: maximum-jump slider/stepper, **Show component** toggle, optional grid toggle, and **Reset view** separate from **Reset walk**. Domain `B` and quaternion slice `d` use validated integer fields with **Apply**; no computation fires for every keystroke. Gaussian growth adds **Play/Pause** and manual radius scrub; quaternion initially uses manual camera rotation. Keep existing export access. Explain unavailable effect/compare/Fourier combinations in place rather than silently misaligning the graph.
- States: initial/computing, ready, candidate-invalid, chosen-walk-trapped, finite-search-complete, truncated, paused and error. A failed or cancelled search never retains an old component overlay as if it were current. Clear stale graph overlays, keep the last valid background plot where its input key still matches, and show retry/reduce-domain feedback on error.

**Selection is not movement.** A short tap/click selects a candidate and previews its coordinates, squared distance and eligibility. **Step** commits exactly one legal, unvisited prime. Invalid candidates produce a reason and leave root/path/history unchanged. Root selection uses **Set start** and clears the old path with feedback. Default Gaussian start is `1+i`; root means one visited vertex and zero steps. No origin vertex is invented. Undo removes one committed edge/vertex, restoring eligibility; at the root it is disabled. Reset walk returns to that valid root without changing camera, domain or radius. Reset view changes only camera.

In Walk mode, drag/pinch/wheel gestures navigate; their pointer sequence cannot also select a point. Reuse the renderer's existing movement/gesture discrimination, not a second conflicting gesture detector. Tap mapping uses the actual plot pane, not the full screen, excluding HUD/safe-area offsets. Changing camera, palette or component visibility preserves the path. Applying a new domain, radius or slice pauses growth, cancels stale work and resets the transient path with a status announcement; preserve the root only if it remains valid, otherwise require a valid start. Merely typing invalid input changes no graph state.

Keyboard/screen-reader path: Tab reaches labeled controls and a bounded, scrollable legal-next-points list; Enter/Space selects through native control behavior, and the separate Step button commits. Do not create thousands of focusable plot dots. List rows expose coordinates, norm/distance and legal/visited state, with a text reason for disabled movement. Preserve focus after selection/undo/reset and restore it when a sheet closes. Status announcements occur on committed changes or completion, not every animation frame. Use shapes/lines/text in addition to color, existing high-contrast tokens, minimum 48 logical-pixel action targets and localized EN/ES text.

### Workload and scheduling limits

These are planned hard workload limits and engineering scheduling budgets, not measured performance results or inherited store-release thresholds. Keep the existing bounds; a request above them is rejected before allocation and explained, never silently clamped or expanded during pan/zoom.

| Limit | Gaussian map | Fixed-d quaternion slice |
|---|---|---|
| Default / maximum domain half-width | `B=32` / `B=128` | `B=6` / `B=12` |
| Candidate lattice positions at maximum | 66,049 (`257²`) | 15,625 (`25³`), not a full 4D cube |
| Ordinary-prime sieve maximum norm | 32,768 (`2B²`) | 576 (`3B²+d²`, with `abs(d)<=12`) |
| Default / maximum squared step | `k=2` / `k=100` | `k=2` / `k=16` |
| Nonzero neighbor offsets at maximum | 316 | 256 |
| Conservative candidate-offset probe bound | 20,871,484 | 4,000,000 |

The counts were calculated from the finite domains and squared-distance predicates during planning. Actual prime vertices and searches can be smaller. Reuse dense membership/index arrays, a bounded queue/visited set and one ordinary-prime sieve per current domain. Do not store all-pairs edges or an all-radius component cache. Keep at most the current model/result, one active computation and one replacement input; superseding input replaces that pending input rather than appending jobs. Path/visited storage cannot exceed the valid point count. Cull painting to the viewport, batch exact points, and draw only local legal-move links plus the chosen path. Avoid a blur operation per dot; glow is styling, not an accuracy requirement. Never drop selected/component vertices silently to satisfy a paint budget.

Implement cooperative chunks for generation and neighbor search: yield after at most 1,024 candidate/neighbor probes or 8ms of elapsed chunk time, whichever arrives first. Check cancellation/input identity before each chunk and before publishing. These budgets bound scheduled work, not an assertion that a browser or OS will wake within 8ms. Native work may reuse the existing isolate pattern when profiling requires it; web cannot call unsupported isolate APIs. No new worker dependency or generic executor is planned. Record chunk timing, total time, peak retained point/result counts and input-to-cancel feedback on named targets. If a cap is slow, keep visible progress and a Reduce domain action; optimize the bounded implementation rather than raise caps or fabricate a timing pass.

Maximum-jump dragging previews the numeric value; compute on release or keyboard commit, not for each pointer update. Automatic growth advances only after the previous result finishes and a minimum 500ms display dwell. It never builds a timer backlog and stops at the maximum radius. Start from the current `k`, then use ascending integer-radius presets within the cap; preserve the selected valid root and reset the path. Pause retains the last completed state; a paused in-flight result is cancelled/discarded. Resume starts from the next eligible radius, not a replay of queued ticks. Navigation, app backgrounding, opening export and reduced-motion activation pause growth. Reduced motion disables automatic play but permits manual scrub/step.

Export freezes a completed input/result snapshot, including `B`, `k`, root, path, component-toggle state and quaternion slice/camera when applicable. Pause growth before capture. While a matching graph is computing, disable export with a reason or wait for it through the existing cancellation path; never combine new radius text with old graph pixels. Controls/status chrome stays outside the image, while plot, path/component overlay and domain outline stay inside the actual capture boundary. Preserve current export dimension/byte guards. No new metadata format or animation/video export is required.

### Research and mathematical limits

- [MathWorld Gaussian Prime](https://mathworld.wolfram.com/GaussianPrime.html) supplies the exact off-axis and axis predicates.
- [Eric Rowland video](https://www.youtube.com/watch?v=Cs12E2R3ZLw) supplies the educational walking metaphor, not a correctness oracle.
- [OpenAI manuscript](https://github.com/openai/math/tree/main/preprints/Bounded-Step-Walks-on-Gaussian-Primes-September-26-2026) claims a finite uniform component bound for every fixed finite step limit; its bound is nonexplicit.
- [OpenAI Lean implementation](https://github.com/openai/math/blob/main/lean/OAI/NumberTheory/GaussianMoat/Main.lean) contains `fullMain`.
- [External verification report](https://erdosproblems.ai/wiki/problems/number_theory/E0952/claims/2026_09_26_openai) reports a successful formal build and axiom check. This planning pass did not rebuild Lean, audit the entire proof, or establish peer review. Explain the attribution to Gordon/Motzkin rather than Gauss.

This bounded visual exploration is not an animation of the full information-theoretic proof. Exclude unlimited search, automated proof certificates, longest-path optimization, autonomous walker/path-finding AI, new persistent walk formats and record-moat claims.

### Ordered delivery and verification

Original delivery order (not current queue eligibility or fresh qualification):

- `GAUSS-MOAT-01-MAP`: exact bounded map through the existing catalog/viewer identity; the [task record](../../tasks/items/GAUSS-MOAT-01-MAP.md) is marked done. That status is not by itself execution evidence.
- `GAUSS-MOAT-02-WALK`: legal walking, component overlay, boundaries and capture inclusion; implementation is present, with scoped execution below.
- `GAUSS-MOAT-04-GROWTH`: bounded radius growth/pause; implementation is present, but the broader scheduling/qualification contract is not wholly demonstrated.
- `GAUSS-MOAT-03-QUALIFY`: cross-target journey, EN/ES, keyboard/semantics, cancellation and exported artifacts. Full qualification remains pending; local results do not close every gate.

Existing test sources are `test/modules/gaussian_moat_model_test.dart`, `test/features/viewer/gaussian_moat_walk_test.dart`, and `integration_test/flows/gaussian_moat_journey_test.dart`. Use the pinned offline setup for focused model/widget checks and the owned runtime recipe in [the verification plan](test-plan.md#gaussian-moat-visualization) for native journeys. Preserve existing registry, gestures, viewer and export tests. Test source is not a pass receipt.

Documented execution: [GAUSS-LOCAL-01](../qa/gaussian-local-20261026/README.md) retains 2026-10-25 Linux/Xvfb software-backend results, 44 focused tests, PNG readback and B=128 telemetry on its named source/SDK. Current Gaussian bounds are B≤128 and k≤16; component search is synchronous. The wider planned k=100/chunked-search contract below is not implemented by that evidence. [Linux/Chromium observations and remaining qualification](test-plan.md#gaussian-moat-visualization) are separate from Android, hardware-GPU, complete accessibility/localization and release inclusion, which are not verified by this documentation update.

Skill application: spec-driven-development records observable boundaries; planning-and-task-breakdown produces dependent outcome slices; documentation-and-adrs records the exact-data versus approximate-shader decision here without another ADR; frontend-ui-engineering supplies coordinate mapping, keyboard/semantics, localization and export acceptance. Original planned checks are not retroactively claimed as executed by the dated local results.

### Bounded radius growth and visual direction

Source: the owner's follow-up `/autoresearch_plan` requests radius growth and a quaternion companion. Keep `B` for the computation half-width and `R=sqrt(k)` for maximum jump length; they are different controls. The origin is not prime. Start components at a selected valid prime (default `1+i`), never at an implicit origin vertex.

Add manual scrub plus play/pause for a bounded increasing schedule of `k`, with integer-radius presets using `k=R²`. Keep the same computation domain throughout a run. The starting-prime component is monotone with increasing `k` in that same finite graph; test this property. Each radius change clears the transient chosen path with feedback, recomputes the full component, and preserves the start if valid. Pause/cancel on navigation or input changes; superseded computations cannot paint. Reduced-motion mode defaults to manual stepping. Do not imply that the theorem makes the displayed component closed: mark boundary-limited growth as truncated.

Use existing dark/surface tokens, small luminous points, a restrained reachable-cluster accent and thin local legal-move/path edges. Optional faint grid/norm guides must not overwhelm points. Dimmed points are unreachable in the computed graph, not globally inaccessible. Limit drawn edges to selected-point legal moves and the chosen path; a dense all-edge glow mesh is not required. Mathematical coordinates remain primary; transformations are display-only. The lattice is not advertised as a proven self-similar fractal. Additional density, component-ID and minimum-connection-radius coloring are deferred alternatives, not prerequisites.

## Prime-norm quaternion companion

Status: Accepted

Source: the owner's follow-up `/autoresearch_plan` asks for Gaussian 2D walking followed by a higher-dimensional Lipschitz-integer analogue. This accepts the bounded prime-norm prototype described below, not a complete classification of quaternion primes or a theorem extending the Gaussian moat result. Implementation and publication remain unrun.

### Definitions and minimal scope

A Lipschitz integer has integer coefficients `q=a+bi+cj+dk`; its norm is `N(q)=a²+b²+c²+d²`. For this companion, keep exactly the integer points whose norm is an ordinary prime. Call it **Prime-norm quaternion slice** and disclose the predicate. Do not claim that any nonzero quaternion is prime, that this classifies all Lipschitz irreducibles, or that it includes the half-integer Hurwitz lattice.

[Oliver Knill's Harvard note](https://people.math.harvard.edu/~knill/primes/goldbachh.html) distinguishes Lipschitz and Hurwitz integer lattices and noncommutative factorization. [Hurwitz quaternion reference](https://en.wikipedia.org/wiki/Hurwitz_quaternion) states the prime-norm/irreducibility criterion for Hurwitz integers. Neither source proves a moat theorem for this prototype. Quaternion Julia/Mandelbrot fractals already exist in the app; their iteration shaders are not quaternion-prime predicates and must keep their current IDs and meaning.

Engineering defaults: begin with the fixed slice `d=0` and display `(a,b,c)` in a rotatable 3D projection. Compute `a,b,c` in `[-B,B]`, initially `B=6`, capped at `B=12`. The integer slice selector is limited to `d=-12..12`. Sieve ordinary primes up to `3B²+d²`. Restrict squared jump distance to `k=1..16`, initially `k=2`. Origin and norm-one units are excluded. Validate bounds before allocations and reject noninteger/overflowing inputs.

The graph is the **induced fixed-d slice graph**. Adjacency is inclusive `Δa²+Δb²+Δc²+Δd² <= k`, with `Δd=0` because all displayed vertices share one slice. Do not imply a walk can cross hidden slices or that a disconnected slice proves disconnectedness in 4D. Camera projection affects display only, never neighbor distances. Projection overlap requires depth-aware selection or an explicit coordinate-list alternative; a screen-space near pair is not automatically an edge. Changing `d`, domain or step clears invalid path/component state.

Reuse the ordinary-prime sieve only when the provider boundary is already justified by the Gaussian slice. Keep dimension-specific predicates and transforms explicit; avoid a generic n-dimensional graph engine. Use bounded neighbor offsets, not all-pairs edges or a full `[-B,B]^4` enumeration. Reuse existing app navigation, themes, rotation controls and capture patterns for a companion view reached from the Gaussian-prime experience. No third-party 3D engine, new backend, fake shader placeholder, duplicate Julia module or extra persistence format is required. Norm-based color with a textual legend is the default; optional slow rotation must respect pause and reduced motion. Reuse bounded radius-growth mechanics only where behavior matches.

### Quaternion layout and picking details

Reuse the narrow/wide control placement and state model above. The companion title is **Prime-norm quaternion slice**, with `d`, domain and the **fixed-d slice only** qualification visible. Put the slice selector and norm-color legend in Controls. Default is a manually rotatable orthographic 3D projection with axis triad and Reset view; full 4D projection and auto-rotation are deferred. Prime coordinates/norms remain exact independent of camera.

Picking uses projected distance inside the normal touch hit region, then frontmost camera depth, then lexicographic original coordinates for deterministic ties. Show the selected original `(a,b,c,d)` before a Step can commit. Overlapping points also remain selectable through the coordinate-list alternative; camera rotation cannot change graph membership or silently add an edge. No hidden-slice bridge is inferred from overlap. Drag rotates, two-finger/right-button pan and zoom follow existing 3D conventions; drag end never commits a step. **Reset walk** preserves the camera. Applying a slice change resets graph/path and pauses any work; a projected dot with norm no longer prime is not a valid retained root.

### Source and graph evidence

The scoped Graphify graph contains `quaternion_julia_3d_module.dart` and `FractalViewState` (`lib/core/models/fractal_view_state.dart:22`), with existing vector-math/module dependencies. Query `quaternion_julia_3d FractalViewState FractalCanvas` returned a truncated neighborhood, so it is not complete quaternion integration evidence. Source inspection of `lib/core/modules/fractals/quaternion_julia_3d_module.dart:37–42` confirms a 3D Julia module and its shader, not a prime-cloud implementation. Graph scope remains code-only with self-loop/duplicate-label warnings; no inferred edge certifies new UI behavior.

### Ordered scope and checks

- `QUAT-NORM-01-SLICE`: open the bounded, correctly labeled fixed-d prime-norm slice; independent norm/predicate and projection fixtures. Depends on `GAUSS-MOAT-01-MAP` for the checked ordinary-prime provider and existing entry's companion seam, not on unrelated Gaussian live qualification.
- `QUAT-NORM-02-WALK`: legal nonrepeating slice walking, reachable component, norm coloring, explicit 3D/4D limits and PNG capture. Depends on the slice and `GAUSS-MOAT-02-WALK` for the checked interaction/capture behavior to reuse without a generic framework.
- `QUAT-NORM-03-QUALIFY`: native/browser journey, rotation/picking/depth fixtures, accessibility/localization, capped computation and decoded exports. Depends on quaternion walking.

Planned tests: `test/modules/prime_norm_quaternion_test.dart`, `test/features/viewer/prime_norm_quaternion_walk_test.dart`, and `integration_test/flows/prime_norm_quaternion_journey_test.dart`. They do not yet exist. Exclude full 4D graph/projection, half-integer Hurwitz walking, factorization certificates, unrestricted cubes, and a generalized quaternion moat claim. These remain explicitly deferred, not silently executable follow-ups.

### Autoresearch execution configuration (not started)

This config is a bounded implementation/verification handoff, not permission to run an optimization loop during planning. Scope follows the named tasks; preserve existing provider, renderer and export boundaries. Use the repository-pinned Flutter 3.47.9 toolchain. Do not increase a metric by replacing independent fixtures with implementation-derived expectations or weakening any boundary check.

```text
Goal: Deliver accurate bounded Gaussian-prime walking, radius growth and a prime-norm quaternion slice through the existing app experience.
Scope: lib/core/modules/**, lib/features/viewer/**, lib/features/renderer/**, lib/l10n/**, test/modules/*gaussian_moat*, test/modules/*prime_norm_quaternion*, test/features/viewer/*gaussian_moat*, test/features/viewer/*prime_norm_quaternion*, integration_test/flows/*gaussian_moat*, integration_test/flows/*prime_norm_quaternion*, test/playwright/**; only task-required integration seams.
Metric: required_prime_walking_test_targets_passing (0..4; passing complete targeted suites, not raw case count)
Direction: higher_is_better
Verify: python3 -c 'import pathlib,subprocess,sys; ts=["test/modules/gaussian_moat_model_test.dart","test/features/viewer/gaussian_moat_walk_test.dart","test/modules/prime_norm_quaternion_test.dart","test/features/viewer/prime_norm_quaternion_walk_test.dart"]; rs=[subprocess.run(["flutter","test","--no-pub",t,"--reporter","expanded"],capture_output=True,text=True) for t in ts if pathlib.Path(t).is_file()]; [print(r.stdout+r.stderr,file=sys.stderr) for r in rs]; print(sum(r.returncode==0 for r in rs))'
Guard: flutter analyze --no-pub && flutter test --no-pub
Iterations: 10 per authorized slice, checkpoint before proceeding to dependent work
```

Observed planning baseline: `0` of these four required targets pass because none of their files exists. The numeric Verify command was dry-run against the current checkout and returned `0`; it did not execute missing tests. Target: `4`, plus separately recorded browser/native journey, accessibility, measured capped-computation and decoded-PNG acceptance. A metric of `4` alone does not close either product goal. The future Flutter Guard and all feature behavior tests are unrun. The executed planning guard is canonical `goals.py validate`, not application qualification.

### Refinement evidence and task binding

The 272 indexed Dart inputs still match the earlier scoped Graphify copy byte-for-byte. Query `FractalControlsHud ExportOptionsSheet AppBottomSheet` returned an untruncated HUD/viewer/renderer neighborhood, including the extracted `FractalControlsHud` definition at `lib/features/viewer/chrome/fractal_controls_hud.dart:25`. AppBottomSheet is outside that graph; direct source at `lib/shared/widgets/app_bottom_sheet.dart:10–47` confirms the existing themed, landscape/safe-area-aware container. Graph topology does not prove the proposed layouts or budgets. Shader/doc semantics, self-loop/duplicate-label warnings and quaternion-query limits remain explicit.

The seven existing tasks own these contracts: MAP/SLICE own bounded generation, layout and transforms; WALK owns selection/commit, complete components, cancellation and capture; GROWTH owns the single-result playback schedule; QUALIFY owns rendered accessibility, instrumented limits and real exports. No task IDs, priorities, statuses, dependencies or active ownership change in this refinement. Exact per-task acceptance examples are in [the verification matrix](test-plan.md#prime-walking-refined-acceptance-matrix). All application checks remain planned/unrun; no task closes from this documentation pass.


## Viewer chrome footprint and action consistency

Status: Accepted

Source: the owner's `/autoresearch plan` request: back button is too intrusive and the three-dot menu needs a circle. The supplied Android screenshot shows a wide dark Back to catalog pill, a separate title pill, a tall action rail and unbacked overflow dots. Screenshot evidence establishes appearance only, not logical target dimensions, overlap hit testing or device behavior. This section authorizes planning/backlog changes, not implementation or timed scheduling.

### Bounded correction

- VIEW-UI-01: replace the persistent text-heavy Back to catalog pill with a compact circular arrow control. Keep the localized full label as tooltip and semantics; retain its stable key, direct catalog-pop behavior, absence when no route can pop, capture-mode suppression and export-disabled behavior. System Back must still dismiss overlays/cancel export according to existing tests. Do not make the hit target smaller to reduce visual obstruction: at least 48 logical pixels, and preserve 56px large-target mode. Keep the existing theme/high-contrast focus treatment. Place the title without colliding with the compact back control, safe-area insets or right rail. Exact title relocation beyond collision correction remains Proposed.
- VIEW-UI-02: put the existing three-dot PopupMenuButton in a circular dark surface consistent with the adjacent actions, including disabled, pressed, hover and keyboard-focus states. Reuse the current popup and callbacks; no new menu framework or dependency. Preserve export/share-link/share-image and supported wallpaper entries, keys, semantic/focus ordering, platform availability and exporting disablement. Verify menu dismissal restores focus and invokes no action.
- Additional screenshot findings: the rail is dense and visual weights are similar. Grouping/reducing visible actions is Proposed, not part of these two corrections. Preserve looper, Fourier and report direct-access guarantees and the existing secondary-only overflow decision in BLOCKERS.md. The referenced historical card t_4fdf9ad0 is not present on the current board; do not fabricate its status or recreate it. No renderer, gesture, mathematical label, persistence or export-pixel changes.

### Verification and success criteria

Use real viewer/widget RED/GREEN checks, plus before/after application screenshots at the same viewport and fractal state. Assert compact back and overflow circular surfaces, at least 48px hit areas (56px in large-target mode), unchanged callbacks/route behavior, EN/ES labels, keyboard activation and visible focus. Test logical widths 320/768/1024/1440, portrait/landscape, text scales 1/2, long module titles, high contrast, safe-area insets, open HUD, fullscreen, export-busy and capture modes. The title and controls must not overlap or overflow. Reduced motion must remain honored; no button animation is required by this task.

Metric: corrected screenshot defects with passing interaction/layout coverage, target 2/2. Baseline: two owner-reported visual defects; no current executed corrective tests. A source-only proxy is currently 0/2: back uses TextButton.icon at fractal_viewer_screen.dart:1930 and the overflow at fractal_view_controls.dart:671 has an unstyled icon. These facts explain the screenshot but are not fresh runtime qualification. The actual quality Verify is the new focused regression set added to `test/fractal/fractal_viewer_screen_widget_test.dart` and `test/fractal/fractal_view_controls_test.dart`; it is planned, NOT_RUN. Guard: `flutter test test/fractal/fractal_viewer_screen_widget_test.dart test/fractal/fractal_view_controls_test.dart --reporter expanded` and `flutter analyze`; both are NOT_RUN in this planning pass. Suggested bound: two implementation/check iterations per correction, four total, stop after acceptance; no optimization loop is started.

Reuse the existing P2-2 Overflow menu TODO entry by binding it to VIEW-UI-02, rather than creating a parallel migration of non-critical actions. Append these two bounded tasks to Next; preserve all existing task objects/order/focus and active workers. VIEW-UI-01 and VIEW-UI-02 are independent corrections, not artificially sequential. Real Android/browser/Linux UI and native screen-reader behavior stay unqualified until separately exercised.

Graph evidence: fresh seven-file code-only Graphify graph under `/home/xel/.hermes/profiles/fractal/cache/scratch/viewer-ui-plan-8b970285/graphify-out/graph.json`. Query `_ViewerOverflowMenu FloatingActionButtonWidget FractalViewerScreen` found source-correlated nodes at fractal_view_controls.dart:642,716 and fractal_viewer_screen.dart:130. The query truncates; renderer/export internals, full theme/service dependencies and semantic docs are unindexed. Source corroboration: back control at viewer_screen:1922-1958; popup at view_controls:657-713; adjacent controls retain focus/keyboard/hit-area paths at view_controls:810-891. Graph relationships do not prove rendered appearance or behavior.

Skill application: frontend-ui-engineering separates screenshot observations from source behavior and defines compact appearance without shrinking accessible targets. Planning-and-task-breakdown binds two independently testable corrections and reuses the legacy overflow entry. Documentation-and-adrs records the scope and Proposed action-hierarchy change in the existing spec instead of inventing an ADR. Existing repo-docs concurrency and STE-inspired rules preserve unrelated edits and uncertainty.


## Local MAP completion and canonical adoption boundary

The existing MAP ledger record is done for the locally committed and independently reviewed slice at `6e671957a30ea7b44a80f8cfc4a8d5d31c73dd73` (original card t_a925ef4e, review run 96). Merging this record onto main brings the model/plot files onto canonical HEAD; that local integration is not milestone completion or platform qualification. Preserve the reviewed branch and require exact reviewed predecessor inputs for WALK/SLICE admission. The current viewer-first planning focus is recorded in PRD.md#quality-first-planning-priority. No acceptance metadata is restored over a changed nested scope: viewer styling is accepted only within its existing two-correction contract, quality discovery remains Proposed, and OpenAI candidates remain Proposed.


## App-derived Zig-Zag Julia icon

Status: Accepted

**User requirement:** replace the app logo/launcher and Google Play icon with a nice Zig-Zag Julia image that comes from the app itself. This accepts the outcome and planning scope, not asset replacement, implementation, commit, upload or a timer. The supplied pink/cyan twin-rosette screenshot is a visual reference, not a production bitmap or a reproducible parameter receipt.

**Planning baseline:** the live shared Julia catalog defines `f0186_zig_zag_julia`, displayed as Zig-Zag Julia, with `cReal=-0.39054` and `cImag=-0.58679` in `lib/core/modules/builders/shared_catalogs/shared_julia_catalog.dart`. Its entry defaults are center `(0,0)`, zoom `1.25`, iterations `280`, color scheme `0`; these are source defaults, not a claim that they reproduce the screenshot. Resolve its actual registered shader through `ModuleRegistry`, not the obsolete research-ledger shader path. At planning time, `assets/fractal-forge-icon-source.json` recorded SVG-based Recursive Ember artwork. It now records the owner-approved app-rendered B source and transformation. Existing launcher inputs are `assets/icon/ic_launcher.png` and `ic_launcher_foreground.png`; `docs/store_listing/assets.json` selects `assets/icon/ic_launcher_512.png`; HomeScreen uses `assets/icon/logo_64.png`.

**Planner's calls (reversible):**
- Use one app-rendered image, not an AI illustration, traced SVG, external fractal implementation or catalog thumbnail. Render through the actual production module/renderer and verify the same saved state in the app viewer. Prefer a clean 2048×2048 lossless app export; the existing GPU capture harness is an acceptable production-renderer capture route if it records the complete state and matches the viewer. A plain screenshot with controls cropped away is reference-only, not the master.
- Keep the reference's connected diagonal pair of spiral rosettes and vivid pink/cyan/lime/lavender character. Tune only existing app palette, view and rendering controls; freeze animation/time. No invented palette index or camera coordinates. Start from source defaults, save the chosen app state, and retain at most three framing variants for comparison. Choose the strongest at small size as the recommended candidate; final owner sign-off remains the existing VIS-003 decision.
- Compose for recognition at 32/48/64 px, with the two dominant spiral centers distinguishable at 48 px. Tiny satellite spirals may disappear naturally on downsampling; do not redraw or selectively erase them. No title, controls, letters, badge, added glow, baked rounded corners or external drop shadow.
- Keep an untouched raw capture. Allowed derivation is documented crop, uniform scale, high-quality downsampling and, solely for Android layering, a deterministic alpha mask from the same pixels. If the fractal/background cannot be separated without halos or destroying geometry, use the intact app image as an opaque foreground over a matching flat background; do not repaint it or treat a square-image cutout as proof of clean foreground extraction. Show seams/parallax in the mask proof and revise within the app if needed.
- For Android, put the primary two-rosette motif inside the centered 66 dp safe circle of a 108 dp adaptive layer; background can bleed. Avoid double-insetting between raster padding, generator settings and XML. Derive the background color from the selected app render, replacing the existing violet value only with documented reason. Circle, squircle and rounded-square mask previews must retain both centers without a visible rectangular seam. Themed/monochrome icon support is not added by this scope.

**Smallest complete delivery:** ICON-ZJ-01 prepares the app capture, staged launcher/store derivatives, provenance, proof sheet and a disposable Android preview build; VIS-003 reviews those staged assets and their installed preview rather than approving the old SVG logo by implication; ICON-ZJ-02 integrates the approved files and regenerates existing configured platform icons. Keep the original VIS-003 owner-controlled acceptance, ID, status and history. The earlier limitation against an unapproved redesign is prospectively replaced only for this explicitly requested Zig-Zag Julia branding work; it does not authorize publication or unrelated redesign. Preserve the current queue order and primary milestone.

**Local execution authority:** the subsequent explicit `/autowork` invocation authorizes ICON-ZJ-01 capture, tooling/tests, isolated preview generation and a scoped local commit. This supersedes the earlier planning-only restriction for that slice, not owner artwork sign-off or ICON-ZJ-02/publication gates. The first palette-10 image was rejected; revised A is unapproved.

**Source/proof contract:** retain a repository-relative immutable raw PNG and saved app state under `assets/icon/zig_zag_julia/` when integration occurs. Update the existing `assets/fractal-forge-icon-source.json`, rather than add a second provenance authority: module ID, actual shader asset and source revision/hashes (including dirty source identities), complete view/parameters, palette values/ID, fixed time, backend/device, capture command or export procedure, raw image hash, exact crop/scale/mask/resize recipe and output hashes. Capture failure, placeholder pixels or an unavailable real GPU is not permission to synthesize a replacement; keep the capture task open with the exact missing environment. Software-GL smoke does not qualify final launch artwork under `scripts/capture-launch-media.sh`.

**Outputs and reach:** 1024×1024 launcher source, 1024×1024 adaptive foreground, 512×512 Play icon and 64×64 in-app mark at the existing paths above; update the existing `assets/icon/fractal-forge-icon.png` alternate raster so no active raster alias retains the old identity. Use the installed `flutter_launcher_icons` configuration for Android, iOS, web, Windows and macOS outputs, including `web/favicon.png`, web icons and `windows/runner/resources/app_icon.ico`. Inventory actual references before regenerating; do not add Linux packaging or new platform support. Keep old vector artwork only as explicitly historical, not as the new source. No package/app-name changes, catalog defaults, shader/formula changes, dependency additions, screenshots, feature graphic or listing-copy refresh.

**Owner revision after first capture:** the owner rejected the first palette-10 appearance and explicitly requested changed parameters and rotation. This permits custom Julia seed/view parameters through existing app controls and a recorded geometric rotation/crop of the genuine app image, while keeping module defaults, shaders and the Julia formula unchanged. Retain the untouched app capture and the complete transform recipe; label the result a custom saved app state, not the untouched Zig-Zag default. `gesture_handler.dart:_screenMappingRotationZFor2d` explicitly returns zero because 2D shaders do not apply stored rotZ, so do not falsely claim the app viewer itself performed that rotation. No black/transparent corners, invented geometry or acceptance waiver; new candidates still require VIS-003 approval.

**Selected composition:** owner chose **B — open spiral** from the revised comparison. Use its custom saved Julia seed `-0.8+0.156i`, zoom `0.35`, palette `0`, time `0`, and 45-degree clockwise post-capture rotation. B replaces A and the earlier twin-rosette aesthetic requirement; retain recognizable open-spiral structure at 48px, adaptive safety, genuine source lineage and every technical/device gate. Composition selection is not proof of installed-device appearance, a release waiver or permission to publish.

**Application/publication authority:** after selecting B, the owner explicitly instructed “Good . Change the new app icon in app and playstore”. Apply B assets and publish only the Play icon now; do not infer permission to change listing text/video, screenshots, feature graphic, release tracks, binaries or remote Git. This direct authority is independent of the still-unexecuted Android device observation; preserve that qualification gap under VIS-003/ICON-ZJ-02 rather than marking it passed. Existing isolated widget/asset/analyzer checks qualify the asset change, not installed-device appearance.

**Encoding compatibility:** Google Play specifies 512×512, 32-bit PNG, sRGB, at most 1024 KB, full square without an added outer shadow or rounded mask. Current campaign documentation and `scripts/play_store_listing.py:validate` require RGB for every image, so a new fully opaque RGBA icon would currently fail locally. ICON-ZJ-02 must narrowly allow fully opaque RGBA for the icon group while retaining legacy RGB acceptance and unchanged RGB requirements for screenshots/feature graphics; reject any transparent icon pixel. The new delivered icon must actually be 32-bit opaque RGBA, not a change to documentation alone. See [Google Play specification](https://developer.android.com/distribute/google-play/resources/icon-design-specifications) and [Android adaptive icons](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive).

**Quality and verification (planned, not executed):** inspect the proof at native sizes on light/dark surfaces and representative masks, without zooming only at 1024 px; report the visible two-rosette composition in text. Machine checks must verify dimensions, encoding, opacity, size, source/output hashes, deterministic derivation and resource coverage, plus negative fixtures for a transparent/wrong-size/oversize Play icon. Run the existing listing validator locally only, home widget tests and analyzer after integration. Actual installed Android launcher review remains required for VIS-003; a proof sheet or asset test alone is not device acceptance. No public listing or launcher has changed in this planning pass.

## Number walls and modular windows

Status: Accepted

Accepted scope: the owner requested research and a saved plan for a Number Walls catalog category, multiple sequences, user-selected prime moduli beyond a fixed 2/3 list, parameters, optional randomization and shader-style foreground/background colouring. This accepts the feature outcome, not implementation, publication or scheduling. The optional manual randomizer is the planner's interpretation of the dictated request; it is not autoplay. Existing viewer/pilot priorities and paused cron jobs are unchanged.

### Product and mathematical contract

A number wall is a two-dimensional array of Toeplitz determinants, not Pascal's triangle, Ulam's spiral, a cellular automaton or an arbitrary noise shader. A window is a square zero block with the appropriate nonzero frame in a nondegenerate wall. A cropped window can look rectangular; recurrent sequences can have entire zero rows. A zero modulo prime p means the corresponding integer determinant is divisible by p, not necessarily literally zero. Label the family Number walls / finite-field determinant visualization. Self-similarity is sequence/modulus-dependent; no blanket fractal-dimension or all-primes theorem is claimed.

Use row m >= 0, integer column n, W[m,n] = det(s[n+j-i]) for 0 <= i,j <= m; W[-1,n]=1 and W[m,n]=0 for m<=-2. Thus W[0,n]=s[n] and W[1,n]=s[n]^2-s[n-1]s[n+1]. The cross identity is W[m,n]^2 = W[m+1,n]W[m-1,n] + W[m,n-1]W[m,n+1]. Division by W[m-2,n] is valid only when nonzero in the selected field. A zero denominator requires direct determinant fallback, NEVER a guessed zero or epsilon. Reversing Toeplitz rows to use a Hankel matrix introduces (-1)^(m(m+1)/2); this matters to odd-prime residue colours.

Sources: [Mathologer, Secrets of the lost number walls](https://www.youtube.com/watch?v=NO1_-qptr6c), especially the divisibility tour around 16:30–17:00; [Lunnon 2001, The number-wall algorithm: an LFSR cookbook](https://www.maths.tcd.ie/EMIS/journals/JIS/VOL4/LUNNON/numbwall10.pdf), square-window/frame theorems; [Lunnon 2009](https://arxiv.org/pdf/0906.3286), sections 2–4 and Appendix A; [Adiceam–Nesharim–Lunnon](https://arxiv.org/pdf/1806.04478), sections 3 and 7.1. The identified video is a strong match to the owner's description, not a supplied exact link. Use formulas and attribution, not copied video artwork/code. The old 83-window report and later all-4k-1 Pagoda conjecture have unreconciled conventions; omit that claim from product text rather than present conjecture or conflicting reports as fact.

### Planner-selected first release

- One stable module `number_wall` / catalog identity `core.number_wall`, within a dedicated localized **Number Walls** category. Six source choices and curated presets are variants of this same construction, not six independently proven fractal formulas. No new top-level application tab or catalog replacement.
- Initial six sources: signed Pagoda, Rook, binary Thue–Morse, binary Rudin–Shapiro, Fibonacci (F0=0,F1=1), and squares (s[n]=n*n). Pagoda is the artwork-first default; Fibonacci/squares demonstrate linear recurrence and degenerate zero regions, not guaranteed intricate art. Do not add custom expression evaluation or sequence downloads in this slice.
- Rook: R0=0; for n>0 strip factors of two to odd u, then R[n]=floor(u/2) mod 2; R[-n]=1-R[n]. Signed Pagoda: A[n]=R[n+1]-R[n-1], reduced modulo the selected p only AFTER taking this signed difference. Do not replace -1 by 2 before changing p. At n=0..15 the Rook prefix is `0 0 0 1 0 0 1 1 0 0 0 1 1 0 1 1`; signed Pagoda is `-1 0 1 0 -1 1 1 -1 -1 0 1 1 -1 0 1 -1`. The 2009 substitution prefix starts at a different origin; preserve these explicit coordinates.
- Thue–Morse is binary digit-sum parity. Rudin–Shapiro is parity of the number of overlapping `11` pairs in binary n. Fibonacci residues use exact modular fast doubling; squares use exact modular multiplication. Visible first-release columns are nonnegative and must satisfy nStart >= rows-1; negative-column Thue–Morse/Rudin–Shapiro/Fibonacci extensions are not invented.
- Presets: Pagoda mod 2, Pagoda mod 3, Rook mod 2, Thue–Morse mod 2, plus Fibonacci and squares educational views. Default 96 columns by 32 computed rows, nStart=64, p=2, binary windows, static display. Bounds: 16..256 columns, 4..64 rows, nStart up to 1,000,000 with the support inequality above. These are planner resource limits, not measured performance or restrictions on the mathematical definition. Show them in the UI.
- Controls: sequence, prime quick picks 2/3/5/7/11/13, decimal custom-prime editor and Apply, column origin, row/column count, pan/zoom, binary-window versus residue colouring, existing palette choice, distinct zero/nonzero/background colours, optional grid lines and cell inspector. Inspector gives m,n,p,residue and divisibility status; it never invents a huge exact integer value.
- Custom primes are not a dropdown-only promise: use exact BigInt decimal parsing, field arithmetic and canonical string persistence on all platforms. Planner input guard: at most 256 decimal digits, explicit rejection above it, no rounding/clamping/substituting p. Reject negatives, 0,1 and composites; 2 is valid. Cancellable exact trial division with small-prime screening is the correctness baseline; it can classify a value as prime only on completion. An uncompleted/time-budgeted check is **unverified**, not prime or composite; retain the last committed wall and offer Cancel/Continue. No probable-prime result may be called verified. Fast certified validation may replace this baseline only with source-backed proof and regression tests. Arbitrary input is not a promise that enormous primes validate quickly.
- Randomize is manual and undoable. Planner default: choose a source and a verified prime from the quick-pick pool plus palette/background, within the current grid budget; store materialized settings and a reproducible seed. Preserve the user's typed custom prime unless they explicitly enable randomizing the modulus. Do not route this through continuous auto-explore, fuzz arbitrary decimal input or randomize expensive resolution/origin bounds. Colour-only changes never recompute determinants.

### Decided implementation route and alternatives

Compute the wall exactly in Dart, then display the resulting discrete field with a real sampler-based shader; supply an exact Canvas fallback using the same immutable grid. Do not compute determinants/primality in GLSL floats. Prime magnitudes and exact residues stay in Dart: the GPU receives a display-index/colour texture, not a float approximation to p. For many residues, use bounded palette bins by exact BigInt scaling, with a separate zero mask so nonzero bins cannot masquerade as divisibility zeros; inspector retains the exact residue.

Use pivoted modular Gaussian determinants as the baseline and fallback, handling row-swap sign and singular matrices. The nonzero-denominator cross recurrence is an optional local acceleration only when differential tests agree. A viewport [a,b], rows 0..M, requires sequence support [a-M,b+M]; Pagoda needs Rook one position farther. Never pad missing support with zero or periodically wrap a finite prefix. Use cooperatively yielding, cancellable batches on web and native, with one active request plus one replaceable latest request; generation tokens discard stale validation/grid/image completions. On Apply, commit the complete validated settings/grid together. Pause, disposal, navigation and export cancel/invalidate ownership; a late job must not overwrite another view. Profile worst-case zero windows and large moduli before increasing grid limits. No fabricated latency/FPS claim and no frame-theorem implementation unless measured fallback costs justify a later task.

Repository seams: `FractalModule` currently requires a shader asset; `CatalogEntry` requires a real module; `FractalMathematics` determines the displayed family. Keep that contract by registering a genuine `shaders/number_theory/number_wall_gpu.frag` display shader in pubspec, a custom module builder and explicit number-wall renderer routing. Do not use a dummy Mandelbrot/gradient asset, pretend an escape-time formula is a wall, or create a separate disconnected gallery. Route the exact field before escape-time precision/module substitution, in both runtime thumbnails and viewer. Reuse shader loading, palette adapters and the existing bounded thumbnail gate/cache; include sequence/modulus/grid/origin and display state in applicable cache keys. Explicitly identify the exact discrete computation backend and preserve auto/cpuOnly/gpuOnly failure semantics rather than silently claim GPU number arithmetic or substitute unrelated imagery.

Prime state cannot use a floating-point slider: existing `FractalParamType` supports only float/int/bool/enumeration. Add a decimal-integer parameter path (canonical string) only to the schema/editor/normalizer/randomizer/preset consumers that need it, with backward-compatible defaults for existing modules. Keep arithmetic in the number-wall model. Saved presets, history/import/deep links and export state must round-trip p without JSON-number precision loss. Malformed import leaves prior state intact. Reuse existing stores/controllers and preserve all existing IDs and data; no separate persistence framework.

Export one immutable, completed grid plus viewport/style state through the existing export UI/session and platform save service. PNG at another pixel resolution rerasterizes the SAME cells; it does not silently change rows, source halo, prime or zero mask. Freeze settings while the sheet/export owns the frame, invalidate late jobs, and test cancellation/navigation. Reuse the offscreen renderer seam for exact display rather than allow the generic escape-time export path to substitute another formula. Unsupported auxiliary transforms/animation tools must be explicitly disabled for this module, not silently change its mathematical identity; retain ordinary modules' existing behavior.

Alternatives rejected: pure GLSL recurrence (inexact arithmetic and zero denominators); thumbnail-only artwork (no editable true wall); six copied modules (duplicate identity and maintenance); a full tiling/frame-theorem engine initially (more complex than the bounded correctness baseline). New UI, algorithms and fixtures named here are PLANNED, not implemented.

Graph evidence: fresh local, code-only Graphify scan of 14 catalog files: 538 nodes/756 edges. BFS query `CatalogRepository CatalogEntry FractalModule FractalCatalogScreen category filtering thumbnail` confirms source nodes at catalog_repository.dart:15, catalog_entry.dart:12/30, fractal_catalog_screen.dart:105 and _RuntimePreviewThumbnailState in catalog_widgets.dart:1346. The 1,000-token query was truncated; external FractalModule nodes have no source location, and renderer/export/state/math semantics are outside this graph. Direct source inspection supplies those boundaries. Private graph evidence: `number-wall-plan-6f03162e/catalog-graph/graphify-out/graph.json`; no graph output is an implementation or mathematical proof.

### Done conditions, exclusions and delivery

A user finds Number Walls, opens an attractive Pagoda preset, switches among six defined sources, applies a custom proven prime, inspects zero/nonzero cells, optionally randomizes valid settings, restores the same state and exports a PNG matching the edited view. Native and web grids must agree with independent integer-determinant reductions on small fixtures, including zeros and odd-prime signs. Measured responsive UI, reproducible defaults, correct thumbnails, EN/ES, keyboard/semantics, >=48px targets, high contrast and static/reduced-motion behavior are mandatory.

Anti-goals: pretty fake walls, treating failed division/uncomputed data as zero, universal fractality claims, treating a huge unverified modulus as prime, stale jobs replacing user edits, or export resolving a different grid. No 3D extrusion, audio, theorem proving, imported third-party artwork, custom code execution, unlimited grids, release/deployment or scheduler changes. Save implementation/offline proof separately from installed Android/browser/Linux qualification. New work is appended after the existing Next tasks; viewer/pilot focus and previous task order remain intact.

### Number Walls math-browser recovery

Status: Accepted

NUM-WALL-01 is pure-Dart exact arithmetic. Repeated Flutter/Chrome harness startup timeouts do not require reimplementation or removal of browser precision/cancellation checks. Its scoped recovery may extract the existing independent cases into a small pure-Dart fixture helper, execute them natively and compile the same entry point to JavaScript for actual Chromium execution through the already provisioned Playwright library. Explicit failures must throw under optimized compilation; compare executed fixture identities and exact results, not merely successful browser startup. Keep the original Flutter-harness failure as failed/NOT_RUN history. This method substitution applies only to NUM-WALL-01's math parity; later Flutter widget/UI and Number Walls Linux/browser journeys remain mandatory.

Preserve candidate hashes, native regressions, short private scratch, verified sandboxing, existing reserved-port/loopback limits and the task-only exception. A local script can be loaded into Chromium without a new server. Do not disable browser security, install new dependencies, mutate a shared SDK, kill unknown browser owners or call absent test execution a pass. New harness commands are planned, not executed by the blocker questionnaire.

### Number Walls replay validation boundary

Status: Accepted

Every Number Walls state ingress (editor Apply, imported preset, history/session restoration and deep link) must cross the same exact module-owned validation/commit boundary from NUM-WALL-01. Canonical decimal serialization and generic parameter normalization are not prime certification. Replayed verification flags are untrusted; no restored/imported/link payload may self-certify a modulus. Stage invalid, oversized, composite or unfinished candidates without replacing the prior committed Number Walls settings/grid. On startup without a committed grid, expose pending/error honestly. A newer request or module/navigation ownership loss invalidates late validation results. Keep exact integer strings and do not move prime validation into generic controller or shader-float arithmetic.

NUM-WALL-02 owns this ingress integration, not a duplicate validator project. Extend its existing state harness for actual import/link/restoration entry paths with composite/Carmichael, oversized and deliberately unfinished candidates, a valid outside-quick-pick fixture and forged status if serialized. NUM-WALL-04 adds one composed replay case in Linux/browser journeys; ordinary modules and prior saved schemas remain compatible.

## Academic source-to-renderer evidence

Status: Accepted

The owner requested a shared academic research library and tool-assisted planning. [research/academic/README.md](../../research/academic/README.md) owns the decided folder/schema/workflow, tool comparison, source states, rights gates, bounded rollout and acceptance. Planned implementation uses plain versioned JSONL/JSON/Markdown plus existing ResearchForge outputs, not a new service, hosted/vector database, rival production registry or direct paper-to-shader generator. No app code is implemented by saving this contract.

Existing sources: `scripts/research/schemas/common.schema.json` citation/quality definitions, `registry_entry.schema.json` and `metadata.schema.json`; `scripts/research/doctor/check_registry.py` verifies schema/IDs/hash/tier; `scripts/research/admit/promote_candidate.py` and `admit/emit_dart.py` own app admission/emission. `FractalMathematics` owns source-reviewed browse qualification. A successful strict doctor result does not inspect cited equations or prove renderer fidelity. Keep these tools separate from the external `rforge` literature CLI. Preserve old schemas/readers by adding source-binding checks through the academic adapter; registry references remain compatibility data derived from reviewed bindings, not a second manually curated paper store.

A reviewed claim must trace stable source/version -> page/section/equation -> effective mathematical definition -> Dart default/clamp/uniform mapping -> GPU/CPU implementation hashes -> independent numerical result -> separately qualified rendering/export artifacts. Changes to a consumed equation, parameter binding or implementation invalidate the applicable review, not unrelated literature. Metadata-only, inspired/approximate, access-pending, contradictory and unverified states remain distinct and honest. Group inheritance requires reviewed recurrence/parameter relationships, never shader reuse or display-name matching. Do not promote confidence fields from pixel/compile results.

Coverage is a generated namespace-aware union of current app/catalog export, source registry, the reference-definition manifest and accepted planned entries, not a hand-entered fixed total. All identities are accounted for; research-only, diagnostic and planned rows do not inflate implemented academic fidelity. Bounded backfill continues under ACAD-04. Sources/notes outside approved legal acquisition stay metadata-only. The owner-gated ACAD-03 pilot is independent of initial offline schema/import/admission fixtures.

Graph evidence: fresh code-only `scripts/research/` Graphify extraction produced 360 nodes; BFS query `references citation schema_lint check_registry admit promote_candidate emit_dart` reached check_registry:46, Registry:24, schema lint:42 and emitter:202. Query output was truncated (51 of 139 nodes); source reads corroborate admission and schema semantics. Renderer/math code, external rforge, article content and human approvals are outside this graph. Private evidence: `academic-library-plan-3b370a26/pipeline-graph/graphify-out/graph.json`. Graph edges establish neither mathematical correctness nor scholarly review.

### Decision-ready academic review package

Status: Accepted

The existing metadata-only preparation authority is executable without ACAD-03 acquisition/claim approval. ACAD-03 must wait on a separate bounded preparation task and then the actual human decisions; do not unlock it merely because a package exists. Reuse the ACAD-02 pilot and any existing reviewed identity aliases. Owner decision (2026-10-18): preparation may propose clearly unreviewed identity mappings when the reviewed alias source is empty or incomplete. Derive candidates from retained pilot records and current registry/source evidence; preserve the raw labels, proposed current IDs, evidence and unresolved ambiguity. An empty reviewed-alias file is not a prerequisite blocker for this preparation. Do not modify or populate the reviewed-alias source or imply human review. Prepare a concise proposed shortlist covering at most 12 actual pilot identities, with at most 12 proposed papers; reuse one paper across identities where justified. Number Walls can be labeled accepted-planned, never implemented merely to fill coverage. Prefer the existing diverse CAT-QUALITY pilot across the agreed families.

Verify authors, identifiers, year, exact publication/preprint version/source link, implemented-equation relevance and rights evidence from existing material and public bibliographic/landing-page metadata. Metadata lookup is not full-text acquisition: no new PDF/HTML article download, OCR, credentials, provider install or remote synthesis run. Preserve the original 20260603 run and its raw queues/hashes. Do not invent missing fields. Put unresolved families/versions/rights in explicit gaps, not proposed approved rows. Produce a brief and machine-readable companion under `research/academic/reviews/`, reconciling selected paper IDs to retained source records and identities to either existing reviewed aliases or explicitly proposed/unreviewed mappings. Distinguish those cases in the brief and machine-readable companion; mapping approval and its actor remain pending for proposals. Preserve distinctions between verified bibliographic facts, proposals and unknowns. A useful package must contain an actually bibliographically verified subset for owner decisions; do not call a renamed raw queue decision-ready. A proposed identity mapping can be presented for review but cannot make a paper approved for that renderer or ready for acquisition. Unresolved mappings stay explicit gaps.

Relevance is a proposed screening rationale grounded in existing notes or abstract metadata, not a source-checked equation claim; do not upgrade claim status to prepare this brief. All actual identity-mapping/screening/acquisition/extraction/final-claim decisions remain blank/pending until the real owner supplies them. Recommendations can suggest include/exclude/hold and a legal acquisition action, never write an approval actor or grant permission. This preparation is not a scientific source review or ACAD-03 completion.

## Independent platform release orchestration

Status: Accepted

Owner request: attempt all release platforms and skip platform-specific errors. Implement the [accepted product policy](../../PRD.md#independent-platform-release-policy) and [lane/evidence contract](release/MULTIPLATFORM.md#independent-platform-release-campaign). Keep common source/integrity/privacy validation mandatory, isolate platform build/qualification/artifact/publication dependencies, and admit only the verified artifact subset to each publisher. Preserve per-platform signing, device, journey, reproducibility and source-scan requirements; no blanket allow-failure, partial-manifest trust upgrade or fake CI identity. GitLab remains deferred for this campaign; add a verified non-GitLab path rather than silently relying on the current GitLab-only dispatcher. A shared policy/data-format implementation with platform-specific adapters is sufficient; no new service, schedule or generic workflow framework.

The campaign record accounts for every requested lane, including failed/unavailable/unknown outcomes, with exact candidate and artifact identities. Publication ambiguity requires remote readback before retry; overall partial delivery is not all-platform qualification. Existing unsigned Apple and F-Droid submission limits remain real. Numerical timeouts are planner defaults, not executed measurements. All implementation and live release checks are NOT_RUN by this planning change; separate publication authority remains necessary.

## MCP-assisted app quality

Status: Accepted

Planning authority: the owner requested Flutter MCPs for whole-app architecture/UI improvement and then delegated the plan. The implementation choices below are planner calls, not claims of user-selected design or already observed application improvements. This is a bounded first batch, not a declaration that all app architecture or visual design has been audited. Product owner: [PRD](../../PRD.md#mcp-assisted-architecture-and-ui-improvement). Operational recipe: [runbook](runbook.md#official-dart-flutter-mcp-workflow). Verification: [test plan](test-plan.md#mcp-assisted-app-quality-verification).

### Evidence and approach

- `lib/main.dart` is an entry facade; `lib/app/flutter_fractals_app.dart` composes providers; `lib/features/home/home_screen.dart` owns the Explore controller. Preserve these boundaries rather than recreate startup extraction or replace Provider.
- Home `_handleDeepLink` loads state then unconditionally `_pushViewer`; the embedded catalog separately opens viewer routes. Multiple routes can therefore share one controller and attach independent viewer listeners/session lifecycles. This is a source-supported risk; repeated-link runtime failure is not yet reproduced.
- Viewer `didChangeAppLifecycleState` cancels Fourier capture and hides live rendering, but does not suspend the auto-explore timer in `lib/features/auto_explore/auto_explore_service.dart`. Export pause/resume already has an ownership plan in `lib/features/viewer/export/viewer_export_session.dart`; preserve and compose it, rather than rewrite export.
- Both Home and catalog viewer transitions use fixed durations despite existing `AccessibilityService.getAnimationDuration`. Theme names/descriptions in `AppThemeMode` and resolution display names are English-only at the actual settings/export UI call sites. Theme selection lacks an explicit selected semantic node. These are source findings, not rendered accessibility verdicts.
- No existing root Graphify graph was present during inspection; source and caller inspection supplied this narrow map, not a new whole-repository graph analysis. Archived VIEW-UI and catalog trajectory work is retained and not reopened.

Choose one official local MCP, not a collection of community servers. When the probe ran, the then-pinned Flutter 3.44.6/Dart 3.12.2 supplied `dart mcp-server`. An ephemeral read-only SDK-client probe completed initialize/list_tools and cleanup with server `dart and flutter tooling` 0.1.4, protocol `2025-11-25`, exposing exactly `roots`, `lsp`, `analyze_files`, `dtd`, `get_runtime_errors`, `widget_inspector` under an explicit allowlist. This proves protocol/tool discovery only: no app, DTD connection, analyzer result or visual baseline was exercised. The active FRACTAL profile had no configured MCP servers; this probe did not install/register one. Initial probe-client failures (redirected stderr without fileno, then camelCase versus snake_case SDK fields) were corrected before the successful bounded probe; they are not Dart server failures. Upstream main describes different default tool enablement than this installed SDK: inspect actual `--help`/list_tools and use explicit allowlisting.

### Decided first batch

1. **Repeatable MCP inspection:** use an existing native MCP client when available, otherwise the already installed Python MCP SDK's ephemeral `stdio_client`/`ClientSession` flow; do not build a bridge, add app dependencies or edit profile configuration. Verify workspace roots and symbol/analysis access on the worker's actual checkout, document the exact command/client and cleanup. If persistent host integration is wanted later, use the host's approved connection flow under separate setup approval; do not mutate another profile or block the known app fixes on that setup.
2. **One viewer route owner and accessible entry:** Home owns the route for its Explore controller. The embedded catalog delegates opening via a narrow optional callback, carrying its catalog-family/launch options; preserve standalone catalog fallback and presets/framing. Home/restoration/deep-link paths reuse this owner. A valid repeated link updates the existing unobstructed viewer rather than pushing another route; clear ownership only when that route completes. Check whether a blocking route is above it before changing state: while an export/modal/settings interaction covers the viewer, reject the new link with localized accessible busy feedback and leave controller, route stack and in-flight export untouched; the user can retry after dismissal. No silent modal dismissal, queued links or new router package. Unknown/invalid links retain existing validation. Respect both persisted reduced motion and OS disableAnimations on forward and reverse transitions using the existing accessibility service; normal motion remains unchanged.
3. **Visibility-safe auto-explore:** on loss of app visibility suspend active motion using existing service cancellation. Planner call: foreground return remains paused until explicit user Resume; do not silently re-arm motion. Export completion while hidden must not resume motion, and foreground alone must not resurrect deferred export-resume intent. An export that starts while auto-explore is yielded to a gesture pauses the service and leaves it paused until the user presses Resume; only export-paused active motion resumes automatically. Preserve manually paused/corrected state, current view, speed/mode, snapshot/export ownership and disposal. Guard resume paths in the existing viewer/export integration, with no general lifecycle bus or framework. Gaussian/quaternion computations and formulas are out of this slice.
4. **Settings/export UI consistency:** put localized theme titles/descriptions and resolution labels at the UI boundary using existing EN/ES ARBs and generated localization workflow. Preserve enum values, preference keys, dimensions, custom validation and serialization. Each theme choice has one actionable semantic/focus node with selected state; avoid duplicate semantic activations. Reuse typography, sheets, chips and focus patterns. No palette redesign or unused VideoExportSheet cleanup.
5. **Composed app-wide check:** use Home, catalog, viewer, settings/theme and actual export sheets as the coverage set. Compare screenshots and widget/semantic state at narrow and desktop fixtures in EN/ES, normal/high-contrast, normal/large text and both reduced-motion sources. Reuse existing tests rather than multiply equivalent full matrices. Capture real runtime errors/widget trees through MCP on a named owned debug target when available, plus actual baseline/candidate screenshots; absence is NOT_RUN, not visual acceptance. Verify repeated link/Back, hidden app/export interactions, saved-session restoration and edited PNG correspondence on supported available targets. Existing Android/device/human-composition follow-ups remain open; no release verdict changes.

### Constraints and done conditions

No code is implemented by this plan. Preserve source IDs/equations, saved state, cancellation, accessibility, export results, B artwork and user data. Use mocked stores/disposable profiles for fixtures. Bind evidence to source, pinned SDK/lockfile, viewport, locale and actual backend. Stop a task from qualifying if its required check cannot execute; keep independent code work runnable with ordinary Flutter CLI tests when a client tool is unavailable. Final runtime qualification remains explicitly pending if no approved target/port setup exists. Do not broaden NUM-WALL-01's loopback exception, mutate the shared SDK, expose listeners, attach other projects' DTD sessions, use remote docs services with project data, install packages, publish or change schedules. Any broader architecture/visual findings go to the existing queue as bounded proposed follow-ups, not opportunistic edits.

The primary acceptance is specific: one owned viewer route, latest valid unobstructed link and correct Back/session behavior; no hidden auto-explore writes or unintended resumes; reduced-motion entry and return; fully localized, single-action selected semantics; unchanged exports/saved-state and independent mathematical/rendering tests. Measure performance only if a changed path requires it; no invented speedup, coverage percentage or whole-app polish score.

Sources: [Flutter AI tooling](https://docs.flutter.dev/ai/tools), [official Dart MCP source](https://github.com/dart-lang/ai/tree/main/pkgs/dart_mcp_server), [Hermes MCP support](https://hermes-agent.nousresearch.com/docs/user-guide/features/mcp), and the inspected source paths above. Upstream documentation and the installed SDK are distinct versioned evidence.

### Deferred preference-save failure handling

Owner decision from the plan-gap review: defer changes to failed favorites/history/viewer-session preference saves; plan the other gaps. Source inspection found that HistoryStore and ViewerSessionStore discard SharedPreferences write acknowledgements and some callers save asynchronously, but failure behavior was not reproduced. Keep this as a deferred finding, not a new executable storage task, and do not roll back or redesign preference behavior in this pass. This deferral does not cancel existing successful-save/session tests, APP navigation/lifecycle work, or separately scoped native export-file integrity work.

## Recursive sine-warped sphere

Status: Accepted

Owner request and scope: [PRD](../../PRD.md#recursive-sine-warped-sphere). The [source study](../../research/recursive-sine-sphere.md) owns the exact cyclic scaled composition, source timestamps, independent fixtures, numerical bounds and planner-selected finite controls. Implement that specified map, not a generic trigonometric escape-time shader or the existing bulbils perturbation.

Use a dedicated `recursive_sine_sphere` module and scalar reference model plus its own GLSL shader under the existing raymarched-volume family. Reuse the shared frame/camera prefix; do not alter unrelated layouts or expose irrelevant power/bailout controls. The level set is `length(q_N)-R=0`, with simultaneous cyclic updates and frequency doubling/amplitude halving each composition. First-release defaults/caps and sphere/zero-strength degeneracies are fixed in the study. Keep animation opt-in, and preserve exact phase/time through viewer, saved settings and export.

The composed field is not an SDF: use the justified global Lipschitz step and finite enclosure, with explicit residual/bracketing refinement, finite normal/ray guards and bounded loops. Non-convergence is a miss/explicit unsupported setting, never proof of an intersection. No derivative-free raw-field marching, forged GPU parity or hidden depth substitution. Validate independent scalar fixtures and actual shader compilation separately from named-backend rendering.

The implementation slice owns module, shader, uniforms, asset registration, localized controls, identity/source/mathematics admission and focused regressions. A dependent qualification slice owns real default/edited images, decoded PNG/restoration correspondence, nonblank/framing checks and named-target timings. Source-derived numerical tests do not waive visual/live qualification. Only this sphere is included; the video's coordinate grid and mushroom are explanatory examples, not additional requested modules.

### Sine-sphere intersection oracle

Status: Accepted

Scalar fixtures, shader compilation and viewer/export agreement can share an intersection mistake. SINEWARP-001-aa must add independent analytic sphere hit/miss fixtures for depth-zero and strength-zero, near-silhouette rays and an interior-origin case when supported. A small fixed warped-ray set must use independently bracketed/refined reference crossings and check the nearest accepted intersection and field residual; unresolved/tangent cases are classified explicitly, not treated as guaranteed hits. Declare float/shader precision and tolerances in the fixtures rather than infer correctness from nonblank pixels.

SINEWARP-002-47 compares selected actual production-renderer hit/silhouette/depth samples with those fixtures. If needed, use one narrowly scoped test-only hit/depth output over the same production intersection kernel; do not rewrite a second marcher, expose a user debug control or build a generic testing framework. A shared `recursive_sine_sphere_kernel.glsl` and local test fixture are permitted only to make the production routine testable. Keep independent reference code separate from the implementation under test. Existing convergence, finite-depth and named-backend qualification requirements remain.

## Native export commit boundary

Status: Accepted

This gap review adds failure-safe native image files to the existing complete image-creation journey, separately from the deferred preference-save finding. Source inspection found direct final-path writes in `ExportService.saveBytes` and batch image/contact-sheet paths; cancellation-only cleanup does not establish protection from partial writes or commit failures. These are source-supported risks, not reproduced failures.

Use unique same-directory staging in the existing export services. Write/flush complete encoded bytes, then commit with a single supported filesystem rename/replace; never delete a previous destination to make commit succeed. If the platform cannot replace safely, fail without changing the old destination rather than silently weakening the contract. Reuse one small existing-service write primitive across single, batch and contact-sheet outputs, not a persistence framework. Preserve filename/path validation, chosen directory, encoded bytes, size limits, metadata and existing success-path APIs.

The successful commit is the cancellation boundary: before commit, cancel/failure removes only this attempt's staging file and publishes no completed item; after commit, an intact completed output may remain and must be reported truthfully. Never delete an unrelated/pre-existing file or show item-success before commit. Failed partial write, commit failure, cancellation, collisions, subsequent successful retry and recreated service with an abandoned stage file need deterministic tests. No startup-wide cleanup sweep; abandoned stages are not valid exports. Do not equate rename with power-loss durability guarantees on every filesystem. Android MediaStore/gallery mirroring remains a separate existing operation/qualification; preserve a successfully committed local file and report any mirror failure honestly rather than claiming all destinations succeeded. Web Blob downloads are outside this native-filesystem slice.

## Optional randomized camera-looper points

Status: Accepted

User request: add a randomizer for optional points to the Camera looper shown in the supplied screenshot. This is one small feature, not a new animation editor. Planner interpretation/defaults (delegated through `/plan_for_me`, not separately owner-selected): provide per-point camera randomization and an explicit **Add random point** action, while keeping manual Set A/Set B and Add point unchanged. Extra points are already implemented in `LooperController`/`LooperSheet`; do not rebuild that capability or invent a new point-count limit. Nothing is randomized until tapped, and preview/export never resamples.

A point means the existing `LooperPoint` camera-plus-parameter snapshot. This first slice randomizes only its camera; retain parameters, palette and transparency. Planner safety boundary: disable all random-point actions when the active view or any stored looper point has non-null trajectory settings, and explain this in localized UI. Recheck eligibility at action time, not only when drawing the button. Manual controls remain unchanged. Replacing A/B/C/etc. uses that point as the anchor; adding a point uses the last stored point, or the current viewer snapshot when empty. A may be created from empty, B remains unavailable until A exists, and random optional points may be appended only after A and B exist. Labels/removal/order follow the existing list behavior. Do not silently regenerate other points or add optional points automatically.

Planner sampler defaults: use injectable `dart:math Random`, no seed UI or new dependency. Generate once per action. Zoom changes log-uniformly by a factor in [0.8, 1.25], then uses the existing module-specific `FractalViewInputBounds`; 2D pan jitter per axis is at most `min(0.15 / anchor.zoom, 0.25)` world units before the existing pan bounds. For declared 3D modules preserve pan and roll and jitter pitch/yaw by at most pi/12 radians; for other modules preserve rotation. Reject a nonfinite/invalid anchor without changing stored points. Clipping may yield no change; report that honestly rather than retrying indefinitely or claiming improved composition. These are unmeasured, reversible planner defaults, not a guarantee of attractive/nonblank output on every formula.

Generate a candidate without calling the mutating viewer `randomizeParams`, `updateView` or `loadState` APIs. On a valid commit, stop active looper preview and replace/append exactly one immutable point; require explicit Preview to start again. Generation must not move the live viewer, alter the active module, change duration or modify other points. A rejected/disabled action leaves state unchanged. Dice actions are disabled while export is busy; an in-flight GIF retains its captured immutable plan and current cancellation/module-switch/save/share protections. Preview and GIF export consume the exact stored randomized points, never fresh RNG calls.

Use localized EN/ES point-specific labels/tooltips and announcements, keyboard/focus support and 48-logical-pixel targets. Keep the sheet scrollable without overflow at 320/360 logical-pixel widths and text scales 1/2/3; preserve manual controls, status guidance, the 1–15 second duration, GIF limits and reduced-motion behavior. Reuse existing bounds and looper/controller/export tests. No fractal-parameter randomization, seed editor, timeline, preset/storage format, global randomizer changes, new renderer, dependency, automatic playback, release inclusion or publication in this planning request. The already frozen release candidate is unchanged.

Owner update (2026-12-02): the owner asked that random keyframes change x, y and zoom and also the fractal parameters, as a quick press on Edit does, and rejected the sheet layout. This replaces the camera-only slice and the sampler defaults above. Zoom changes log-uniformly by a factor in [0.5, 2]. Pan jitter per axis is at most `min(0.5 / anchor.zoom, 0.75)` world units on every module, including 3D. Declared 3D modules also jitter pitch/yaw by at most pi/6 radians and preserve roll. Parameters use the pure `randomFractalParamValue` helper that the Edit randomizer also uses, and `colorScheme` and `colorCycleSpeed` keep their anchor values as on Edit. The looper keeps its own copy of that two-ID rule because `fractal_controller.dart` and its imports are pinned by the migration provenance oracles. A sample is a no-change only when camera and parameters are both unchanged. Generation still does not move the live viewer or call its mutating APIs. The sheet shows one row per keyframe (A and B always), each with its own update, randomize and remove actions, and pins Preview and Export GIF below the scrolling body.

Source evidence: `lib/features/looper/looper_controller.dart` already owns point capture/list interpolation; `looper_sheet.dart` already exposes additional points. `lib/core/controllers/input/fractal_view_input_bounds.dart` owns camera bounds. The global parameter randomizer mutates live state and does not generate camera points, so using it via mutate-and-restore was rejected. Builder review also found that existing `LooperPoint.lerp` reconstructs views through `LooperPose.toView`, dropping trajectory settings during playback/export. This task does not claim to fix or qualify that pre-existing trajectory-aware looper limitation: guard randomization for the entire affected plan instead of discarding settings or silently switching representations. End-to-end trajectory interpolation is outside this slice. Extending only the existing looper is smaller and avoids viewer/history side effects. All feature implementation, UI and export checks are planned, not executed.


## Number Walls widget-test loopback exception

Status: Accepted

On 2026-10-19 the owner explicitly allowed OS-assigned loopback ports for
NUM-WALL-02 required Chrome widget/state verification only, rather than its
fixed AUTOWORK_PORT_BASE..AUTOWORK_PORT_BASE+99 restriction. Use the pinned
Flutter 3.44.6 supported runner without SDK patches. Preserve all actual
widget/state/replay assertions, browser security, no external listeners and
normal cleanup of owned test processes. Pure-Dart parity is not a substitute.
Other tasks retain their existing port rules. Shared-host contention remains
a risk; this decision proves no browser execution, qualification or full pass.
No runner restart/settings change or unrelated implementation is authorized.

## Fibonacci prime-degree Julia

Status: Accepted

Current source status: the [module builder](../../lib/core/modules/builders/fibonacci_complex_module.dart), [orbit model](../../lib/core/models/fibonacci_complex_model.dart) and [export adapter](../../lib/features/viewer/export/fibonacci_complex_export.dart) are integrated. The original planning contract below is retained; its wording is not a claim that the module is absent. [Target qualification](test-plan.md#fibonacci-prime-degree-julia-verification) and release inclusion require their own evidence; source presence alone qualifies neither.

Source: [owner outcome](../../PRD.md#fibonacci-prime-degree-julia-fractal), [research and independent mathematical review](../../research/fibonacci-prime-degree-julia.md). The implementation approach below is a delegated planner choice; this saved plan does not execute it.

### Mathematical and numeric contract

Use H_c(z,w)=(zw+c,z), fixed finite c, initial (p,p); the diagonal is an initial-condition slice, not invariant. With F0=0,F1=1 and P0=P1=p, P(n+1)=P(n)P(n-1)+c, the first coordinate after k updates is P(k+1), monic of degree F(k+2) for every fixed c. Inspect k=0 first, then update both coordinates from OLD values and inspect k=1..N. Exactly checked prime-accent steps through N=45: 1,2,3,5,9,11,15,21,27,41,45. Their degrees are 2,3,5,13,89,233,1597,28657,514229,433494437,2971215073. Index 4 is the exception to prime-index necessity; prime index alone is insufficient (F19=4181=37*113). Prime classification affects color only. No GPU primality computation or extrapolated unknown table entries.

Normalize N to 1..45 and c controls to finite [-2,2] per component at the existing parameter boundary. Low-level invalid/nonfinite input returns numerical-uncertainty status rather than a bogus escape. Set R=max(2+abs(c), normalized user bailout), with the existing default bailout 4; a user radius never weakens the safe lower bound. Both current moduli must be strictly greater than R. In exact arithmetic reverse triangle gives forward growth q=R-abs(c)/R>1; the new first component grows, the second copies old z, and both stay in the region. One large coordinate is insufficient: at c=0, (M,0)->(0,M)->(0,0). Check this region before multiplication. Nonfinite intermediate/palette math must not be mistaken for this proof or silently clamped into a changed recurrence. Use finite magnitude/log arithmetic; represent three outcomes: escaped numerically by the sufficient region, not escaped within N, and numerically unresolved. No formal pixel-certification claim without error bounds.

### Smallest implementation

FIB-PRIME-01 owns a family-specific immutable orbit result/model in `lib/core/models/fibonacci_complex_model.dart` and its independent tests. Carry status and integer update k; keep classification independent from color. Retain a scalar escape/degree helper rather than a generic complex-dynamics framework. Use exact integer Fibonacci/primality metadata through F47 (all values fit existing native/web exact integer ranges). Independent oracle fixtures must not merely call the model or duplicate the same update-order bug. c=0 diagonal has filled unit disk in exact arithmetic; use exact unit points and classify comparisons away from a precision boundary with explicit tolerance. Include the algebraic three-cycle (-1,-1)->(1+c,-1)->(-1,1+c)->(-1,-1).

FIB-PRIME-02 integrates this model as one module, one GPU entry/kernel and the native CPU formula/parameter adapter. Do not use a synthetic seed fallback or register a duplicate family. CPU worker/isolate messages carry existing module ID, c, iteration and bailout data; no new generic renderer state or persistence schema. Prime accents are always enabled in the first release, avoiding a bool that the existing six-argument CpuFormula cannot receive. Return the family colors through its ordinary RGB adapter. Unresolved numeric results use a distinct finite opaque diagnostic tone and textual legend, not an interior black or fake prime color; cap-nonescape remains described as finite-budget uncertainty.

Reuse existing viewport mapping, 2D navigation, locked export snapshot, palette contracts and EN/ES module/math labels. Camera floor must match supported 1e-9, not freeze at 1e-6. Use ordinary discrete iteration bands initially, not an unproved quadratic log-2 Green-function smoother. Keep the module static even though a standard shader prefix contains time. A small family-specific builder or model adapter is acceptable; no 4D scene framework or dependency.

Color is not the only explanation: the existing math-summary/module-description surface must include recurrence, C² slice meaning, finite-cap/numeric legend and representative k/degree/prime examples in EN/ES. A dynamic per-pixel inspector, stage animation and prime toggle are not required. Defaults: N=45, pan zero, zoom 1 initially, c=-0.2+0.25i is the first candidate. Select a materialized default from that, c=-0.3+0.3i, then c=0.1 only as needed by actual render checks; retain c=0 as an analytic reference preset. Record measured framing/contrast/export and rendered inputs; do not call unrendered presets visually qualified.

### Export and compatibility boundary

Opaque same-state RGB/classification parity is mandatory through actual full-frame CPU and GPU paths; PNG dimensions, finite channels and edited c/N/view must match their captured state. GPU transparency follows the existing snapshot/uniform rules and leaves numerical diagnostics opaque. Existing CPU tile output writes alpha=255 (`cpu_render_isolate.dart:315`) and its formula returns RGB only. Do not claim CPU transparent parity: when a transparent export would require CPU for this module, reuse a valid GPU export or reject visibly before writing a completed PNG. Do not silently emit opaque output or redesign global CPU alpha/state. Add the narrow module-owned export eligibility guard and regression in existing export actions/service as needed.

Preserve old IDs, user preset/history values, unrelated export behavior and artwork. Refresh actual catalog counts/inventories from the integrated registry, not old hardcoded totals or an unlanded composed-quadratic candidate. Register shader assets in pubspec and use real draw/readback, not compile-only checks. Shared GLSL edits require evidence that the entry asset was rebuilt rather than stale shader cache output.

### Scope and authority

FIB-PRIME-03 retains native/browser/installed-device qualification separately. Follow existing allowed host/listener policies; the Number Walls-only port exception does not transfer. Missing targets remain explicit; no app/store release, live credential access, publication, new timer, source-metadata approval or queue migration. Historical queue note for that planning occurrence: the user explicitly retained `TODO.md`/`goals.json`; the then-observed Autowork `tasks/` reader mismatch was not permission to overwrite the queue or manufacture runnable status. For current navigation use the applicable [workflow queue](../README.md#queues-and-history), without changing task acceptance, status or ownership.
