# Changelog

All notable changes to Flutter Fractal Forge are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Add 41 fractal art and sculpture identities (20 2D motifs on a shared Fractal Art Gallery shader, 21 ray-marched 3D sculptures on a shared Sculpture Gallery shader); catalog 1055 → 1096. See docs/catalog/fractal-art-galleries.md.
- Add Curved Chaos Games: the chaos game played along geodesics of the hyperbolic plane, the sphere (globe view) and a curvature slider from −1 to +1, drawn per pixel by running the game backwards; catalog 1096 → 1099.
- Add 7 Fractal Art Gallery motifs: Hitomezashi stitching, Ford circles (half-plane and Cayley disc), H-tree, fractal spirograph, hyperbolic {p, q} tiling and the modular times table; catalog 1099 → 1106.

### Changed

- Add a source-bound ten-module whole-Session native compile fixture and mutually exclusive --session launcher mode; retain separate official native execution gates. (RUST-M2-SESSION-FIXTURE)
- Add a default-off ordered Rust whole-session diagnostic adapter with detached immutable checkpoints and borrowed-service ticket lifecycle guards. (RUST-M2-SESSION-ADAPTER)
- Add inert typed raw physical-event and explicit-clock StateSession transport with detached generation, snapshot and ordered logical results. (RUST-M2-PHYSICAL-BRIDGE)
- Added inert Session timeline/seeded ordinary-action transport with opaque tokens, atomic start/undo results and detached morph metadata; production ownership remains unchanged. (RUST-M2-TIMELINE-BRIDGE)
- Fix forge doctor to fail closed with actionable diagnostics for malformed registry envelopes and entries without modifying input files. (MAINT-DOCTOR-MALFORMED-REGISTRY-01)
- Verified installed Linux trajectory and exact high-u64 assertions against current integrated sources, retaining fresh official-driver evidence and complete source-drift checks. (RUST-M2-LINUX-TRAJECTORY-U64)
- Add inert generation-owned physical momentum and 200-ms tap timing with explicit elapsed pumps, atomic rollback and parity across all 67 raw oracle scenarios. (RUST-M2-PHYSICAL-TIME)
- Qualified source-bound trajectory and successful exact high-u64 native assertions on the standing Waydroid container; preserved artifact identities and owned cleanup evidence. (RUST-M2-WAYDROID-TRAJECTORY-U64)
- Added inert Rust Session transactions for instantaneous raw physical input with atomic hidden-state rollback and source-oracle parity. (RUST-M2-PHYSICAL-STATE)
- Add inert bounded Rust work admission and a fair single-pump FRB service with detached cached tickets; preserve legacy APIs and default-off app routing. (RUST-M2-WORK-BRIDGE)
- Add a pure eight-job admission policy with atomic replacement, scoped permit reclamation and fair Session/kind chunk selection. (RUST-M2-WORK-QUEUE)
- Add inert source-derived Rust Session module morph generations, detached metadata and 36 cubic logical ticks without changing app animation ownership. (RUST-M2-MORPH-TIMELINE)
- Honor OS and saved reduced-motion preferences, including live changes, in the timed branded splash decoration without changing completion timing. (MAINT-SPLASH-REDUCED-MOTION-01)
- Preflight all store screenshot inputs and destinations before writing, preserving raw captures and existing media on detectable input/path errors. (MAINT-STORE-COMPOSE-PREFLIGHT-01)
- Reject aliased and non-regular icon staging outputs before any output mutation while preserving valid reruns. (MAINT-ICON-STAGING-PREFLIGHT-01)
- Expose offline-gate terminal JSON and complete failed-stage diagnostics while preserving private logs, stage exits and fail-closed checks. (MAIN-CHECK-RESULTS-01)
- Correct shader coloring guidance to match shared Multibrot/Buffalo bindings and distinguish source assertions from numeric-only coverage. (MAINT-SHADER-GUIDE-BINDINGS-01)
- Align development-guide SDK examples with the repository pin and link the authoritative provisioned offline setup. (MAINT-DEVELOPMENT-GUIDE-PIN-01)
- Define quiet dark/OLED colour roles and localize the auto-pilot crosshair announcement in English and Spanish. (ACAD-015)
- Reject incomplete, duplicate, unexpected or ambiguous resumed catalog-audit evidence before merging; preserve raw reports and strict diagnostics. (MAINT-CATALOG-AUDIT-COVERAGE-01)
- Fix tracked-artifact audit to match literal NUL-delimited Git paths, escape offender diagnostics and fail closed on Git enumeration errors. (MAINT-ARTIFACT-AUDIT-01)
- Localized EN/ES accessibility status hints, removed duplicate announcements, and composed their exact localization provenance without changing retained evidence. (MAINT-A11Y-STATUS-COPY-01)
- Added a pure Rust Precision Ladder policy with source-bound Dart differential coverage for decisions, helpers, ceilings and CPU hysteresis; Dart retains renderer authority. (RUST-CORE-PRECISION)
- Adopt the retained two-crate Rust foundation and default-off persistent snapshot bridge with exact FRB2.13 pins, additive Cargo gate and guarded immutable baseline/oracle/capture provenance composition. (RUST-CORE-BOOTSTRAP)
- Added typed bounded trajectory bridge metadata/Future requests, source-bound --trajectory inputs and compile-only native coverage with explicit Lorenz enum mapping; installed qualification remains pending. (RUST-M2-TRAJECTORY-BRIDGE)
- Added fixed debug-only detached high-u64 snapshots through the production generated bridge, explicit release refusal, and a compile-verified BigInt smoke target; installed Linux/Waydroid readback remains pending. (RUST-M2-U64-FIXTURE)
- Add the deterministic physical-input oracle and exact reference-source transition guard, preserving original baseline images and gesture behavior. (RUST-M2-PHYSICAL-ORACLE)
- Share bottom-sheet keyboard/navigation inset policy while preserving shell sizing and draggable scrolling, with expanded viewport-bound regression coverage. (UI-OVERLAY-SHELL-INSETS-02)
- Correct local pinned-SDK setup and authoritative task-queue entry points, preserving historical evidence and adding focused offline regressions. (MAINT-LOCAL-SETUP-DOCS-01)
- Fix history and favorites restoration when a preference slot contains a non-string value, preserving stored data and the healthy collection. (MAINT-HISTORY-TYPED-READ-01)
- Document pending F-Droid submission qualification and separate historical CI, maintainer acceptance and public catalog publication verdicts; no new release or publication is claimed. (FDROID-005-29b7a405)
- Recorded source-bound F-Droid unsigned ABI reproducibility and clean source scans; signed-reference, official-buildserver and final Android qualification remain pending. (FDROID-004-29b7a404)
- Document the unresolved candidate-bound Adreno 610 reviewer retest, historical crash-thread readback and exact resume conditions without claiming crash resolution. (FDROID-003-29b7a403)
- Repair installed KIFS regression gestures, native test input and fixed-variant checks; preserve shared Android logs and record three passing Waydroid KIFS journeys with full Android qualification still pending. (FDROID-002-29b7a402)
- Add KIFS preset and parameter-bound image-health regression coverage plus a native-viewport installed journey; retain the bounded mitigation as an Adreno-unqualified candidate. (FDROID-001-29b7a401)
- No new entry: the approved Monkey catch-all exclusion and five-minute default already landed in 308f7484; this verification-only commit changes no product files. (ACAD-013-4142ef42)
- Added inert Rust Session seeded immediate randomization and certified staged Number Walls randomization with successful-only, current-view-preserving single undo; production ownership is unchanged. (RUST-M2-RANDOM-STATE)
- Added core-owned bounded trajectory requests with detached frames and an explicitly shared three-entry touched LRU sample cache, preserving independent Number Walls requests. (RUST-M2-TRAJECTORY-JOBS)
- Added inert Rust Session parameter timelines with explicit ordered ticks, transactional replacement/cancellation and source-bound interpolation parity. (RUST-M2-PARAM-TIMELINE)
- Added pinned Dart VM seeded draws and pure ordered-schema general/Number Walls randomization targets with exact source-bound oracle parity. (RUST-M2-SEEDED-RANDOM)
- Verified both source-bound Rust effects/grid and awaited-request targets on the standing Waydroid instance, retaining native terminal results, artifact identities and owned cleanup; no full-M2 or physical-hardware qualification implied. (RUST-M2-WAYDROID-EXTENDED)
- Verified Linux native effects/full-grid and awaited request lifecycle transport through both official integration-driver targets, with source-bound private evidence and owned cleanup. (RUST-M2-LINUX-EXTENDED)
- Added bounded normal-mode FRB Number Walls request methods and a source-bound compile-only Future fixture for Linux and Android. (RUST-M2-ASYNC-STEP)
- Add pure Rust parameter-step interpolation verified against immutable, source-bound fake-time Dart oracles without switching runtime ownership. (RUST-M2-INTERPOLATION)
- Rust candidate sessions retain validated optional trajectory metadata with compatible ingress/reset semantics, while public Dart trajectory markers still reject. (RUST-M2-TRAJECTORY-STATE)
- Added a source-bound seeded Dart randomization oracle with exact Number Walls grids, undo/cancellation outcomes and deterministic scratch export. (RUST-M2-RANDOM-ORACLE)
- Add an opt-in seven-module source-bound native effects/Number Walls fixture with compile-only Linux/Android proof, preserving the original four-module fixture. (RUST-M2-EXTENDED-FIXTURE)
- Expose bounded typed Number Walls requests, independently revocable guards, same-lock progress snapshots and immutable exact full-grid frames through generated Rust/Dart transport. (RUST-M2-WALL-BRIDGE)
- Add validated trajectory settings and cancellable bounded RK4 jobs for three attractor systems to the inert Rust core; Session/bridge trajectory admission remains unsupported. (RUST-M2-TRAJECTORY)
- Add inert Rust physical camera transforms and elapsed-time pan/zoom momentum kernels while preserving Dart event and animation ownership. (RUST-M2-PHYSICAL)
- Added inert Number Walls staged session ownership with certified cancellation/rollback and exact parity for all 68 original replay events. (RUST-M2-INGRESS)
- Added pure resumable certified Number Walls frame preparation with exact proof reuse, immutable grid sharing and atomic cancellation-safe publication. (RUST-M2-FRAME)
- Expose eleven inert Rust effect commands and detached snapshot getters through regenerated typed FRB bindings, with public Rust boundary tests and Linux/Android/Web regression build proof. (RUST-M2-EFFECTS-BRIDGE)
- Added exact six-sequence Number Walls arithmetic and immutable resumable modular grids with bounded scalar work and cancellation in the isolated Rust core. (RUST-M2-GRID)
- Verified source-bound native StateSession transport and owned lifecycle cleanup on the designated Waydroid instance, with private input/build/target evidence; no full-session or hardware qualification claimed. (RUST-005-c9f7f34a)
- Verified source-bound four-module Linux StateSession transport through the official reserved-port driver with retained private input/build/library/backend and terminal cleanup evidence; production routing is unchanged. (RUST-004-2dccfb82)
- Add source-bound four-module native StateSession smoke fixture and bounded argv input launcher, with Linux/Android compilation-only checks. (RUST-003-2b8363f4)
- Extend inert Rust sessions with source-matched glow, fluid, rotation-lock and kaleidoscope state, including atomic forced-module restoration; app and bridge routing remain unchanged. (RUST-002-07ee2543)
- Added dependency-free resumable exact Number Walls prime certification in fractal-core, with bounded chunks, cancellation and source-matched status/count tests; no app routing change. (RUST-001-0fdde2b6)
- Added an inert typed Rust StateSession bridge with exact u64 identities/revisions, atomic batches and immutable snapshot handles; app routing remains unchanged. (RUST-M2-BRIDGE)
- Added inert transactional Rust candidate sessions for four ordinary modules with strict M0 events 0–46 replay parity; Dart ownership and Number Walls remain unchanged. (RUST-M2-SESSION)
- Added inert Rust parameter and scalar-view normalization matching Dart defaults, bounds, enum/boolean policies and exact decimal text; live routing remains unchanged. (RUST-M2-NORMALIZATION)
- Add a typed, fallible Rust catalog baseline reader with lossless semantic payload readback and strict domain dependency guards; keep Flutter runtime ownership unchanged. (RUST-M3-CATALOG-PARITY)
- Retain source-bound Waydroid Rust probe lifecycle proof with installed APK/native-library hashes and owned cleanup; keep the Rust probe default-off and rendering unqualified. (RUST-M1-WAYDROID)
- Retain source-bound Linux Rust probe lifecycle evidence from the official reserved-port integration driver; M1 still requires the separate Waydroid result. (RUST-M1-LINUX)
- Add the default-off Rust lifecycle probe with structured diagnostics, reproducible bridge glue and cache-aware dependency-license evidence; preserve legacy rendering. (RUST-M1-BRIDGE)
- Retain source-bound Flutter migration reference PNGs for nine default and two edited states, with real discrete/trajectory paths, backend provenance and measured repeat-capture variance. (RUST-M0-IMAGES)
- Fix Burning Ship's all-black software-rendered default by guarding the undefined complex-origin angle, preserving power controls and refreshing source-bound inventory provenance. (RUST-M0-SHIP-REPAIR)
- Added an isolated, nonpublishable three-crate Rust workspace with version/nonrendering capability APIs and pinned offline CI checks, without changing Flutter behavior. (RUST-M1-WORKSPACE)
- Added source-bound schema-1 Dart camera, parameter, Number Walls and precision replay corpora with deterministic parity checks. (RUST-M0-REPLAY)
- Added deterministic, source-bound Dart catalog, parameter, preset, capability and shader-interface inventories for the Rust migration. (RUST-M0-CONTRACTS)
- Repair labeled viewer toolbar regression coverage, short-landscape palette reachability and the dismissible editing tip's accessibility inventory. (MAIN-VIEWER-LABELED-TOOLS-REPAIR-01)
- Fix exact store catalog-count metadata and replace localized camera-looper claims with animation-loop wording while preserving preview and GIF export. (MAIN-STORE-CLAIMS-REPAIR-01)
- Rewrote the Google Play listing copy for all 15 locales around searchable, verifiable promises (Mandelbrot, Julia, 3D, 4K export, GIF loop, offline, free) with a scannable Explore / Make it yours / Keep and share / Made to be usable structure, and replaced the stale screenshots with seven captioned phone and four captioned tablet captures composed from current release pixels. Added `scripts/sync-store-copy.py`, `scripts/compose-store-screenshots.py` and a capture manifest so the mirrors and delivery images are reproducible and drift-checked. (STORE-LISTING-REFRESH-01)
- No changelog entry required — verification only; the reported main-red failures already resolved at tip 55f9434c and no product code changed. (MAIN-VIEWER-LOOPER-GESTURE-REPAIR-01)
- Fix the reserved-port native driver test fixture to read fdroid/flutter.version instead of hardcoding 3.44.6, so the pinned-toolchain mismatch no longer fails the offline gate and future toolchain updates stay covered. (MAIN-NATIVE-DRIVER-VERSION-REPAIR-01)
- test(root-finding): restore the schroeder render case with a bounded six-attempt retry instead of dropping it from the smoke list (MAIN-ROOT-FINDING-FLAKE-HARDEN-01)
- No user-facing change: verified the fractal view controls toggle test is green on current main and recorded the result in docs/tasks/MAIN-VIEW-CONTROLS-TEST-REPAIR-01.md.
- Harden test/fractal/controls_presentation_test.dart so its SDK Roboto fixture resolves from FLUTTER_ROOT (falling back to the flutter_tester layout) instead of a CWD-relative .dart_tool/package_config.json, preventing the flaky main-check setUpAll abort. (MAIN-CONTROLS-PRESENTATION-HARDEN-01)
- Reconciled the settings accessibility About-dialog assertion with the registry-derived 1029 production fractal count and refreshed the task verification evidence. (MAIN-SETTINGS-COUNT-REPAIR-01)
- Reconciled the compact controls HUD accessibility tests with the shipped toggles and palette picker ownership, and recorded the verification evidence. (MAIN-CONTROLS-HUD-REPAIR-01)
- fix(test): bound the 960x720 Milnor preview case with an explicit 2-minute timeout and dispose its readback image before the 32x24 replay draws, removing a loaded-suite timeout without weakening assertions. (MAIN-MILNOR-REPAIR-01)
- Fixed random-fractal FAB widget coverage to deterministically exercise palette and non-palette modules while retaining atomic palette-publication assertions and exception-safe cleanup. (MAIN-RANDOM-FAB-01)
- Strengthened Quaternion Julia 3D regression coverage for left/right drag and fling direction while preserving legacy 3D camera conventions. (ACAD-014-fbc415fd)
- Remove unreachable shader-local boxDE and sphereDE helpers from Amazing Box without changing emitted shader source or uniform reflection. (ACAD-012-c11ba5df)
- Strengthen deterministic initial-enable missing-scan music regression checks to verify one playback and unchanged scanner phase at each timer step. (MAIN-INITIAL-SCAN-01)
- Remove five duplicate export-option tests while preserving equivalent model assertions and all distinct batch-export checks. (ACAD-011-b15712c1)
- Stabilized the invalid-scan fallback music regression check with controlled-time synchronization and exception-safe fixture cleanup. (MAIN-INVALID-SCAN-01)
- Stabilize rescan-fallback retry coverage and independently audit all seven alternate presets with exception-safe render cleanup and stage diagnostics. (MAIN-RESCAN-PRESET-01)
- Added real Linux/Chromium Fibonacci save/reopen/export coverage and fixed premature CanvasKit offscreen shader disposal that produced diagnostic-magenta PNGs. (FIB-PRIME-03)
- Fix quaternion journey plot-boundary comparison and retain source-bound Linux/Chromium list, walk, rotation and independently decoded PNG evidence. (QUAT-LOCAL-01)
- Added opt-in Gaussian chunk diagnostics, B128 cancellation/budget regressions, and source-bound Linux growth/export evidence with retained PNGs. (GAUSS-LOCAL-01)
- Fix native integration catalog search reconnection after edited exports; retain complete source-bound Mandelbrot/Mandelbulb PNG/state and official-success receipts. (QUAL-EXPORT-REPAIR-01)
- Retain source-bound Linux partial-export/failure evidence and a 23-task qualification-input matrix without releasing qualification holds. (QUAL-EVIDENCE-01)
- Prepared an agent-only six-source/12-identity academic draft packet with current renderer bindings, preserved input hashes and pending human review gates. (ACAD-DRAFT-01)
- Document Number Walls Android target/build/certificate discovery, unavailable driver execution and explicit pending TalkBack/lifecycle/MediaStore qualification without claiming installed-device acceptance. (NUM-WALL-05)
- Add real Number Walls Linux/Chromium journeys and retained same-state PNG/matrix, replay/cancellation and measured software-renderer evidence, with native-driver and visual qualification gaps explicit. (NUM-WALL-04)
- Add a reserved-port Linux integration_test host driver with private evidence, bounded owned cleanup, and a qualified benign native fixture. (NATIVE-PORT-DRIVER-01)
- Strengthened finite Perron-tree verification with decoded shader-PNG geometry comparison and source-bound mathematical/host-render evidence; hardware and live qualification remain pending. (BESICOVITCH-01)
- Separate stateless deep-link parsing/serialization into DeepLinkCodec while preserving DeepLinkService imports, DTO identity and native/browser lifecycle behavior. (ACAD-010-7698d788)
- Separate Fractal Music platform playback and synthesis into Dart parts while preserving the existing service facade and behavior. (ACAD-009-795c5cbf)
- Qualify sine-sphere rendering, saved views and real PNG export; fix fine-preset framing and reduced-motion freezing while disclosing finite convergence limits. (SINEWARP-002-47)
- Add the bounded recursive sine-warped sphere with localized mathematical metadata, independent ray fixtures and synchronized Windows-portable production/diagnostic shader kernels. (SINEWARP-001-aa)
- Number Walls now supports configurable binary/residue colours and grid lines, seeded manual randomization with undo, and immutable exact-grid PNG export at the chosen resolution. (NUM-WALL-03)
- Added exact editable Number Walls catalog views with restorable certified controls, protected newer edits from pending replay, exposed localized startup verification feedback, and stabilized screenshot-fixture completion without changing product export semantics. (NUM-WALL-02)
- Fix TestLogger file-I/O test isolation by awaiting sink disposal before temporary-directory cleanup, including assertion-failure paths. (MAIN-LOGGER-REPAIR-01)
- Stabilize the transient missing-frame music refresh regression with controlled time and failure-safe fixture cleanup. (MAIN-MUSIC-REFRESH-01)
- Added composed app-quality capture fixtures and source/backend-bound browser journey artifacts; documented owned-target MCP inspection while retaining native-driver and device qualification gaps. (APP-005-7f)
- Suspend auto-explore when the app loses visibility, require explicit foreground Resume, and prevent export completion from restoring hidden or revoked playback. (APP-003-f7)
- Prepared the academic pilot decision brief with merge-stable selected-input validation, preserved original evidence and pending human approvals. (ACAD-007-f8)
- Localize EN/ES theme descriptions and export resolution choices, with single selected theme actions and keyboard/persistence regression coverage. (APP-004-cc)
- Added native Fibonacci prime-degree Julia with matching GPU/CPU RGB bands, EN/ES uncertainty legend and frozen PNG export; CPU-only transparent export is explicitly refused. (FIB-PRIME-02)
- Fixed duplicate viewer navigation and restoration races, protected busy export/modal flows from incoming links, and honored OS/in-app reduced motion on viewer entry and return. (APP-002-e0)
- Add bounded complex Fibonacci orbit classification with exact prime-degree metadata through F47 and independent mathematical regressions. (FIB-PRIME-01)
- Reconcile the retained official Dart MCP workspace qualification, refresh affected diagnostics and pin a reproducible pre-implementation UI baseline while retaining runtime/image qualification as pending. (APP-001-47)
- Stage native single-image, batch-item and contact-sheet exports before rename; preserve prior destinations on failure and report committed files truthfully across cancellation. (EXPORT-001-f3)
- Retain source-bound prepare-only stage and saved-session evidence while preserving failed/unknown lane verdicts and existing production version identity. (RELEASE-002-75)
- Add optional bounded camera-only looper dice actions with trajectory/export safeguards and exact preview-to-GIF state regression coverage. (LOOPER-001-58)
- Bind the common offline gate to provisioned Python tooling and document the intentional fatal-fixture marker versus the actual missing-pytest failure. (MAIN-CHECK-01)

- Qualify ordinary production web builds with real legacy-session, favorite and preset restoration checks instead of diagnostic-only startup events. Retain separate browser logs and PNG evidence; make the Linux HD export fixture explicitly landscape and retain its edited-state images without changing production export behavior.

- Prepare the 1.1.110 / 110 multi-platform candidate; publication and live store-code availability remain separate checks. Correct web archive inventory to count regular files, bind GitHub tags to the qualified commit, and keep incomplete Linux visual qualification unknown even after a successful full journey command.

- Keep equally named catalog variants in stable catalog-ID order when new modules are added, preserving the existing phone catalog golden rather than replacing it to hide a reorder.

- Added Milnor — Brieskorn Orbit (Inspired), a finite polynomial-orbit shader with overview/close-up presets, EN/ES mathematical limits and an explicit unsupported-CPU notice. This is inspired dynamics, not exotic-sphere geometry or a smooth-structure detector; browser/device/export qualification remains separate.
- Standardized modal surfaces, desktop sizing and safe areas; improved live controls, Share/Fourier/log panels, keyboard actions, large-text wrapping and palette selection scrolling while retaining explicit choices and cancellation/error behavior.

- Improved Perron-tree luminous readability with bounded overlap coloring and premultiplied edge glow, preserving the geometric construction and saved parameters.

- Added the finite Besicovitch/Perron-tree shader with geometric/luminous presets, bounded construction controls, EN/ES labels and honest mathematical limits. CPU-only rendering reports unsupported rather than substituting another fractal. Host geometry/shader tests are distinct from platform qualification.

Play candidate **1.1.108 (108)** is prepared from the reconciled source. Publication
remains pending all release gates and a verified Play readback. Play-only dispatch
retains the existing gates without deploying the website or publishing other releases.

### Added

- Apply the owner-selected app-derived open-spiral logo to launcher/in-app assets
  and the Play listing icon. Add icon-only publishing that preserves live listing
  text/video and other image groups, with opaque-RGBA icon validation. This does
  not publish an app binary or qualify installed-device appearance.

- Add real-app Julia icon capture, saved-state viewer verification and deterministic
  derivative/mask-proof tooling used to prepare the owner-selected open-spiral
  candidate and isolated Android preview. The approved assets are applied above;
  that preview is not installed-device qualification or binary publication.

- Add seeded, DLAF-inspired Coral Growth fractals in 2D and 3D.

### Fixed

- Invalidate CPU render jobs before worker cancellation during widget disposal,
  preventing a resumed render from updating an already-defunct element.

- Default release publication to Play production/completed and published GitHub
  releases, retaining explicit test/draft overrides and all qualification gates.

- Make catalog Back a compact localized circular control with 48/56px touch
  targets, retaining direct navigation and capture/export behavior. Keep Back
  outside side cutouts and long viewer titles clear of navigation and controls.
  These local fixes do not complete VIEW-UI-01. The verification plan records
  subsequent wrapped-rail and native-font Linux capture evidence separately;
  remaining live visual qualification is not inferred from those focused checks.

- Keep Coral Growth (2D) antialiasing edges ordered at high zoom, including
  zoom 6 and 10, without changing its default-view ramp.

- Preserve an explicitly requested Playwright catalog smoke module when a
  previous viewer session is stored in the browser. The smoke route now owns
  the initial viewer state instead of restoring the prior module first.
- Correct KIFS Menger Sponge folding and early-out on removed cells to avoid
  repeatedly evaluating its full iteration loop; leave Menger Cross's path intact.

### Planned

- Smooth coloring across the remaining escape-time shaders (done in the
  perturbation shader)
- Enhanced preset management (delete, rename, thumbnail generation)
- Bookmark/favorites system for fractal locations

Manual correction acceptance and user-defined palette support are already recorded as completed in TODO.md. Their former planned entries are retained in todo.archive.md; this correction is not a new release or a fresh runtime qualification.

Perturbation for GPU deep zoom beyond float32 has shipped and is no longer
planned work; see the Extended GPU Preview entry in CONTEXT.md.

## [1.1.114] - 2026-10-29

### Fixed

- Require explicit revalidation of Flutter web entrypoints so a proxy's browser-cache minimum cannot keep startup code stale for hours.
- Preserve content-hashed loader URLs in release artifacts and validate each declared shader path rather than an aggregate directory count.
- Verify served bytes and declared response policies at both the immutable deployment URL and the canonical production site, including the root route.
- Harden F-Droid public scan inputs and source-scan result handling; support rootless SDK extraction and the canonical GitHub source repository.

### Tests

- Retain English/Spanish 2D, 3D and inspired-entry preview/export evidence with exact decoded pixel comparisons. Human visual review remains separate.

## [1.1.113] - 2026-10-28

### Changed

- Replace Fractal Music with a silent Play/Pause button that gently animates suitable continuous parameters.
- Keep parameter values bounded and preserve the current shape when paused. Parameter edits, backgrounding and leaving the viewer pause playback.
- Respect reduced motion and disable parameter playback on CPU render paths. Visual Fourier analysis remains available.
- Improve the compact viewer toolbar and keep More actions reachable on short screens.

## [1.1.112] - 2026-10-26

### Changed

- Prepare the independent-platform release candidate with Fibonacci offscreen rendering fixes and Linux/Chromium save/reopen/export coverage.
- Stabilize rescan retry checks and independently audit all seven alternate presets.
- Publication remains subject to each platform's build, signing and qualification gates; this entry records preparation, not a completed release.

## [1.1.107] - 2026-10-07

### Improved

- Explore launches now use each fractal's configured default view. Corrected
  Julia and Nova module selection, Newton z³ relaxation, Nova convergence, and
  Koch Snowflake framing.

## [1.1.106] - 2026-10-04

### Added

- Add batch 29 clean-room fractal visuals to the catalog.
- Sync viewer state to the web address bar with readable deep links.

### Fixed

- Reset first-frame renderer diagnostics after switching fractal modules.

### Added

- Automated full-catalog Linux profile audit with two screenshots per fractal,
  engine frame timings, visual critiques, crash recovery, and a searchable HTML
  fix/review queue. GitLab can run it manually or on a schedule.
- Octahedral Crystal Bloom, Tetrahedral Orbit Lantern, and Cantor Cross Crystal:
  three animated 3D recursive constructions with adjustable scale and depth.
  The production catalog now contains 1,017 fractals after retiring the broken
  standalone DF2 entry.

### Removed

- The incorrectly bound standalone Mandelbrot DF2 entry from the catalog: its split
  coordinate uniforms did not match its generic module binding. The dedicated
  precision module remains available to the normal Mandelbrot deep-zoom path.

### Improved

- Shape Modulus Julia now initializes its shape/seed uniforms and exposes those
  controls. Six blank alternate presets receive corrected framing, depth, or
  lighting while retaining their identities.
- Baker Wandering Domain uses a stable complex tangent and the actual bailout
  radius, restoring detail that previously collapsed into a flat field.
- Tricorn powers handle the zero orbit without an undefined angle. High-power
  catalog entries start wide enough to show the boundary and colored exterior
  instead of an entirely black interior. Multibrot d=5, Multijulia⁹, and
  Tricorn⁷ Julia defaults receive the same framing correction.
- Recursive 3D sculpture colors now follow geometry instead of ray-march step
  counts, reducing speckling and preventing quality changes from recoloring surfaces.
- Missing palette services now use a readable grayscale gradient instead of a
  solid-black sampler, preserving fractal structure during fallback rendering.
- Pinch-zoom inertia uses elapsed time across the fractal viewer, preserving
  consistent travel on high-refresh displays and delayed frames. 2D zoom keeps
  the released pinch midpoint anchored; inertia stops cleanly at zoom limits.

## [1.1.105] - 2026-09-05

- Audit every Linux fractal and repair broken catalog renders
- Add recursive crystal fractals and stabilize shared rendering
- Improve shared fractal zoom inertia and preserve pinch focus
- fix(fdroid): simplify reviewed build metadata
- Automatically prepare and publish the next patch with release.sh
- Pin available CI base and bootstrap the canonical Flutter SDK
- Move all CI and multi-platform releases to GitLab
- Refine catalog cards with compact favorites and accessible captions
- Use Fractal Forge as the store title in every locale
- Refresh localized store campaign and verify atomic image publishing

## [1.1.104] - 2026-09-04

### Improved

- Catalog search combines words across names, dimensions, aliases, and metadata,
  with faster relevance ranking and accent normalization.
- Palette animation textures use a bounded cache and avoid redundant band draws.
- Kaleidoscope sectors cover the full canvas without missing wedges or dark seams.
- Double-tap zoom keeps the tapped detail anchored throughout the animation;
  starting a drag stops an unfinished zoom.
- Pan and 3D rotation momentum use elapsed time for consistent travel across
  display refresh rates and delayed frames.
- Release automation preserves web build identity, makes Linux dry runs inert,
  and adds explicitly unsigned macOS/iOS build artifacts.

## [1.1.103] - 2026-09-02

### Fixed

- Rapid Android catalog scrolling now prioritizes thumbnails currently visible
  on screen instead of letting off-screen sliver-cache tiles occupy every GPU
  render slot indefinitely.

## [1.1.102] - 2026-09-01

### Added

- Official F-Droid catalog pipeline with ABI-specific APK validation,
  byte-for-byte reproducibility checks, signed reference binaries, pinned
  toolchains, tag CI, source-scanner gates, and Fastlane listing metadata.

### Fixed

- Android release minification now removes unused Flutter Play Store deferred-component
  references and omits APK dependency metadata so F-Droid binary scans remain clean.
- Android catalog thumbnails now wait for asynchronous shader startup, use
  release-safe visibility checks, and allow concurrent PNG readbacks to finish.

### Removed

- Bundled FFmpeg and the Camera Looper MP4-with-music export. GIF export remains,
  avoiding FFmpeg's large native footprint and simplifying F-Droid review.

## [1.1.99] - 2026-08-29

### Changed

- Catalog thumbnails now render at a sharper bounded resolution with higher
  iteration and color detail across web, mobile, and desktop targets.
- Runtime thumbnail caches now distinguish square, portrait, and wide layouts
  and keep a bounded least-recently-used in-memory working set.

### Fixed

- Web catalog scrolling no longer stalls after the first four live thumbnails.
- Corrupt cached thumbnails are evicted and regenerated instead of remaining
  broken, while native warm-cache hits avoid unnecessary GPU startup.
- Catalog navigation now preserves the selected fractal instead of restoring a
  stale viewer session, and malformed saved view modes no longer crash startup.

## [1.1.98] - 2026-08-28

### Added

- A redesigned cross-platform launcher icon and refreshed generated platform assets.
- Static catalog and viewer proof in the project README, with clearer platform,
  privacy, architecture, and contributor guidance.

### Fixed

- Distinct canonical registry hashes for the five shared-shader recursive objects,
  restoring the strict catalog deduplication invariant.
- Release ABI filtering and Play listing icon verification now match the current
  Android build pipeline and redesigned launcher icon.

## [1.1.93] - 2026-08-26

### Added

- Five original, sampler-free fractalish-motion visualizations spanning a
  chromatic arachnid lattice, radial sigils, recursive arcana frames, aurora
  tides, and a smoothly keyframed four-motif metamorphosis, bringing the
  working production catalog to 1009 fractals.
- Comprehensive ResearchForge provenance for the Deforum-inspired structural
  study, with an explicit boundary against third-party frames, prompts, LoRAs,
  model code, and media assets.
- Five original ray-marched recursive objects spanning ternary Cayley branching,
  multiscale gyroid membranes, Möbius echoes, Fibonacci cone IFS buds, and
  Chebyshev nodal sheets, bringing the working production catalog to 1014.
- A comprehensive MilkDrop/Carpathian structural study with an observation-only
  boundary: no preset, source shader, feedback texture, frame, music, or media
  asset is imported.

### Fixed

- One-finger panning now includes the movement used to cross touch slop, so
  deep-zoom drags start immediately and pinch-to-pan handoffs neither jump nor
  discard the next movement.

## [1.1.92] - 2026-08-24

### Added

- Thirty-four research-backed production fractals across complex dynamics,
  number theory, dynamical systems, geometric constructions, and stochastic
  fields, bringing the verified production catalog to 1000 fractals.
- Dedicated GPU shaders, formula/render regression tests, and provenance
  packages for the eighth, ninth, and tenth catalog research waves.
- Four static log-polar tessellation fractals with original procedural motifs,
  bringing the verified production catalog to 1004 fractals without bundling
  third-party image tiles.
- A bounded runtime-thumbnail render queue and reusable memory/disk thumbnail
  cache for smoother catalog browsing.

### Changed

- Share, image export, link sharing, and wallpaper actions now use one
  accessible Share & export menu, while Auto Explore uses the shared responsive
  bottom-sheet layout.
- Random fractal selection publishes its chosen module and palette atomically,
  preventing an intermediate default-palette flash.
- The CPU fallback renderer now shares optimized formula, viewport, iteration,
  and raster helpers to reduce duplicate work while retaining deterministic
  output across the supported catalog.

### Fixed

- Android production viewers no longer expose the desktop fractal-report FAB.
- Continuous Fractal Music camera motion tests now wait for the bounded rescan
  deadline instead of depending on an unloaded event loop.
- Physical-device integration gates now run serially with the configured Flutter
  toolchain, and Maestro flows follow the shared Share & export interaction
  without cross-device or stale-APK ambiguity.

## [1.1.90] - 2026-08-20

### Changed

- Viewer tools are now direct, accessible floating actions instead of being
  hidden behind a secondary More menu, with Auto Explore settings available
  from the same action rail.
- Google Play copy across all 15 supported locales now leads with the app’s
  completely free, ad-free, offline experience and documents the current
  export, creative, privacy, and accessibility capabilities.
- Play publication now preserves the optimized localized title and applies all
  localized listing text atomically with the verified production bundle.

### Fixed

- Auto Explore animation-controller initialization now follows the widget
  lifecycle explicitly.

## [1.1.89] - 2026-08-15

### Changed

- Viewer bottom sheets now fit phone viewports more consistently, use one drag
  handle, present a balanced Kaleidoscope grid, and keep all More actions
  reachable with accessible touch targets.
- Report Notes appears as a complete field before symptom choices, and Export
  guidance now matches the visible Save image and Save & share actions.

### Fixed

- The Text Overlay editor and Report sheet remain visible and usable while the
  Android keyboard is open, with one shared keyboard-inset owner.
- Opening the Controls HUD removes the overlapping floating-action rail from
  both painting and accessibility semantics.
- Kaleidoscope choices retain 48 dp targets at narrow 360-pixel phone widths,
  and the Text Overlay subtitle is localized in English and Spanish.

## [1.1.88] - 2026-08-14

### Added

- Live renderer-derived Fourier spectra for the effective visible frame, with
  responsive spatial/spectrum layouts, localized accessibility labels, and
  truthful retained-frame status when a current capture is unavailable.
- A finite-grid uncertainty laboratory with exact Cantor and Sierpiński masks,
  arbitrary-size unitary FFT support, and explicit numerical-experiment limits.
- Optional bounded Fourier Music modulation that preserves deterministic score
  identity and requests replacement handoffs at observed music-bar transitions.

### Changed

- GPU Fourier analysis now renders immutable effective renderer snapshots,
  including precision routing, palette transitions, animation time, fluid state,
  active compare pane, and current module state, in a long-lived latest-wins
  analysis worker.
- English and Spanish Fourier and uncertainty guidance now document the transform
  convention, finite viewport interpretation, and the exact disclaimer:
  “Finite numerical experiment—not a mathematical proof.”

### Fixed

- Generation-scoped activation, capture, compare-pane, lifecycle, and music
  publication ownership prevent stale asynchronous results from replacing newer
  renderer or score state.
- Blank, failed, hidden-app, and shader-transition captures retain the last valid
  displayed spectrum while clearing stale Fourier Music modulation.
- Release integration tests no longer acquire an unused semantics handle across
  multi-file physical-device runs.

## [1.1.87] - 2026-08-10

### Added

- Durable, versioned viewer-session restoration with lifecycle, process-death,
  deep-link, and stale-work safeguards.
- Coordinated, cancellable image, batch, video, and looper exports with
  background processing and partial-output cleanup.
- Measured frame, memory, long-frame, and first-frame diagnostics, plus bounded
  shader-resource caching and Android memory-pressure handling.
- Deterministic Android release evidence: signed AAB and target-specific APK
  validation, checksums, SBOM, third-party notices, provenance, and a
  manifest-bound publication snapshot.

### Changed

- Renderer ticking now follows explicit reviewed module capabilities and active
  runtime effects, so static modules settle while animated effects keep moving.
- Viewer controls, Back behavior, focus traversal, semantics, high-contrast
  presentation, large-text layouts, and touch targets were hardened.
- Catalog metadata, aliases, ranking, taxonomy, stable preset identities, and
  reviewed native Flutter goldens were updated.
- The app, adaptive launcher, and Play Store icons now use a high-detail Julia
  render produced by Fractal Forge itself, zoomed into one infinite spiral,
  rotated 180 degrees, and graded purple/blue with green and red accents.
- Web export now truthfully uses JPEG instead of presenting PNG bytes as WebP.
- CI actions are pinned to immutable revisions and release workflows use
  Flutter 3.44.6.

### Fixed

- Physical image exports now preserve device-pixel dimensions.
- Formula Lab keeps the last valid preview and reports invalid formulas without
  corrupting renderer state.
- Shader loading, cache ownership, export cancellation, offline recovery,
  lifecycle restoration, and publication failure propagation no longer leave
  stale work or silently accept incomplete release evidence.
- Fractal Music now composes off the UI isolate, hands replacement loops over
  without an avoidable stop gap, preserves the rotating scanner phase across
  view changes, rejects stale rescans, reacts to all identity-driving image
  features with a shorter settled-view debounce, uses diatonic chord qualities
  and phrase-anchored lead voice-leading without cumulative register drift,
  preserves tempo in short exports, and performs as a five-part ensemble with
  bass, warm pad/strings, lead, high texture, and a fractal-driven kick, snare,
  and closed-hi-hat section while retaining safe headroom.
- Camera Looper can export synchronized MPEG-4/AAC video with deterministic
  render-derived music, cancellation cleanup, codec-safe dimensions, seamless
  loop sampling, and an explicit GIF fallback; unsupported Web MP4 export is
  hidden rather than failing after selection.

## [1.1.86] - 2026-08-06

### Changed

- App icon now features a real full-set Mandelbrot render (2160×2160, from the
  app's own shader at x=-0.5, zoom 0.35, 600 iterations), blended into the
  brand background #0A0520, across every platform: Android adaptive + legacy
  mipmaps, iOS AppIcon set, web, Windows, macOS, and the in-app logo.

## [1.1.85] - 2026-08-06

### Fixed

- FadeIn animations no longer leak a pending timer when the widget is disposed
  before its delay elapses (a cancellable timer replaces the un-cancellable
  `Future.delayed`), fixing test-framework timer-strict failures and a real
  lifecycle leak on fast navigation.

### Added

- Stable `Key('fractalViewerRoot')` on the viewer root, enabling reliable
  per-fractal viewer assertions.
- Exhaustive viewer walkthrough test that opens every registered module
  (973 escape-time, 3D raymarched, custom, and diagnostics fractals) in the
  real viewer widget tree and asserts no exceptions.

### Changed

- The Playwright catalog smoke now extracts module IDs from the live catalog
  sources (previously stale paths limited coverage to 7 custom modules). The
  web catalog walk now covers all 531 production modules and passes end-to-end
  in a real browser.

## [1.1.84] - 2026-08-03

### Fixed

- Looper GIF exports now encode reliable frames from iteration data, preserve
  successful saves when sharing fails, and report save and sharing failures
  accurately.

## [1.1.83] - 2026-07-31

### Added

- Added Fractint's YinFinite Julia fractal with its source viewport and
  normal-map palette.
- Added a Source code link to Settings → About.

### Changed

- Camera loops now ease smoothly into and out of saved waypoints.
- The camera-path editor now guides the A → B workflow and announces each
  state to assistive technology.

### Fixed

- Looper GIF export now reports directory-selection and sharing failures
  accurately while preserving successful saved files.

## [1.1.82] - 2026-07-30

### Added

- Expanded and re-audited the ray-marched 3D catalog with distinct,
  source-backed identities including Juliabulb, Cantor Dust 3D, Quaternion
  Mandelbrot, Tetrabrot, Arrowheadbrot, Mousebrot, Turtlebrot, and
  Hourglassbrot.
- Added formula-specific CPU oracles and strict GPU image-health evidence for
  the new 3D identities.

### Changed

- Removed parameter-only 3D catalog clones while preserving useful powers,
  scales, and constants as controls or presets on canonical modules.
- Removed the obsolete onboarding flow so the app opens directly into the
  product.
- Completed another accessibility and localization pass across viewer reports,
  Formula Lab, settings, presets, history, controls, and status surfaces.

### Fixed

- Kept export controls, sheets, dialogs, and viewer HUD controls usable on
  compact screens, landscape layouts, and large accessibility text.
- Aligned palette previews with rendered relief colors and randomized the
  palette when choosing a random fractal.
- Stopped valid fractals with black centers from triggering GPU fallback.
- Improved wallpaper error reporting, batch export results, looper controls,
  Shader Lab previews, and deterministic screenshot targeting.

## [1.1.81] - 2026-07-29

### Added

- **Riemann Zeta Newton Basins**, a new fractal: Newton's method applied to the
  Riemann zeta function, so the basins are the zeta zeros themselves. It opens
  framed on the critical line where the first nontrivial zeros sit. The catalog
  is now 978 fractals.

### Fixed

- The Arnold cat map drew as flat noise. It now shows the diagonal shearing the
  map is known for.

## [1.1.80] - 2026-07-28

### Fixed

- Many strange attractors — Lorenz, Halvorsen, Rössler, Chen, Aizawa, the
  Sprott family and others — rendered as flat colour washes with no visible
  shape. Three separate causes: the viewport sampled too small a slice of each
  system to tell one pixel from another, the colouring averaged the whole
  trajectory and so came out the same everywhere, and a dozen fractals were
  framed off-centre and zoomed far past their own detail. They now show their
  actual structure.
- The Cantor set drew as a near-black frame, because the set itself is
  vanishingly thin. It now draws the familiar construction: each row removing
  another middle third.
- Fractal Music sounded thin in its upper register on bright fractals. The
  chords now bridge the gap to the bass instead of sitting far above it, and
  a high melody is reinforced an octave below so the line has body.

## [1.1.79] - 2026-07-26

### Fixed

- The catalog's filter bar clipped its own contents at the largest
  accessibility text size, cutting off the bottom of the category chips. The
  bar now grows with the text instead of staying a fixed height.
- Fractal Music sounded hollow on bright fractals: the chords and melody both
  moved up an extra octave while the bass stayed put, leaving a gap in the
  middle of the sound. The chords now stay closer to the bass and bridge it.

### Added

- The privacy policy is published with the site at
  https://fractal.trebuchetdynamics.com/privacy-policy

## [1.1.78] - 2026-07-26

### Fixed

- Fractal Music added a rhythmic flourish at the end of every bar whenever the
  view moved at all, however slightly, so the music was busier than intended
  while exploring and the quieter phrasing rarely came through. The flourish
  now waits for a substantial change of view, which is what it was meant to
  respond to: hold still or adjust gently and the phrasing stays open, make a
  real jump and the rhythm picks up.

## [1.1.77] - 2026-07-26

### Fixed

- Fractal Music made too many fractals sound alike. The thresholds deciding
  tempo, major or minor, octave, and which chord progression to use were set
  against a sample that turned out not to be representative, so most fractals
  landed on the same choices — roughly half the catalog shared a single chord
  progression. They are now set from a measurement of 85 real renders across
  the catalog, so the full range of each is actually reached and two different
  fractals are far more likely to sound genuinely different.

## [1.1.76] - 2026-07-25

### Changed

- Fractal Music now composes from an explicit score instead of generating audio
  a sample at a time. Notes have their own start, length, and voice, so they
  overlap and ring on rather than being cut off at each beat.
- Fixed four-voice ensemble (bass, pad, lead, texture), each with its own
  envelope and tone. The image chooses how it is played, not what plays.
- Tempo now follows the image: 60-100 BPM from how much fine detail it holds,
  where every fractal previously played at a fixed 40 BPM.
- Brightness sets the register in octave steps, and picks major or minor.
- Harmony draws on eight chord progressions per mode, chosen by colour
  saturation, where there were previously only two progressions in total.
- Melody lands on chord tones on strong beats and passes through the scale on
  weak ones, so the line reads as a melody rather than a broken chord.
- Key, mode, tempo, register, and progression now hold steady until the image
  changes substantially, so panning and zooming re-voice the same piece instead
  of restarting a different one.
- Moving the view fills the end of each bar with a pickup into the next chord;
  a still view keeps the rest, leaving the cadence audible.

### Fixed

- The whole arrangement briefly faded to silence at every beat, because one
  envelope was applied to the entire mix.
- Dark regions of a fractal dropped out completely. A Mandelbrot is mostly
  black, so roughly half its loop was silent; the chord now holds through
  those regions and only the melody rests. A wholly empty view is still silent.
- Small movements no longer restart the music: whether to regenerate is now
  decided from the measured image features rather than a hash of every pixel.
- Desktop screenshot capture produced black fractals, because the runner did
  not force GPU rendering and so captured the test placeholder surface.
- The Fractal Music preview tool checked audio against a stale loop length and
  reported every clip as failing.

## [1.1.75] - 2026-07-24

Consolidated notes for the 1.1.1-56 through 1.1.75 build series (2026-07-01 to
2026-07-24), which shipped without individual entries. Those builds were dense
increments rather than distinct releases, so they are summarised here by theme
instead of reconstructed one by one.

### Added

- Fractal Music: first version of the feature, turning the fractal on screen
  into sound, with a visible scanner and colour-driven harmony.
- Fluid warp mode, with runtime controls and feedback.
- New fractal families: folded fractals, plus IFS, cellular, and root-finding
  shaders.
- Wallpaper export, and a single unified sheet for the export and share actions.
- Render audit metrics for checking catalog-wide rendering health.

### Fixed

- Blank renders and inaccurate catalog entries found by the render audit.
- Wallpaper and high-resolution export falling back incorrectly.
- Export and wallpaper flows, and modal and viewer control state, all
  stabilised.
- Fractal Music playback and refresh hardened, including on Android.
- Catalog thumbnails reused from the manifest while scrolling instead of being
  re-rendered.
- GPU load reduced on mobile, and Rule 150 rendering optimised.
- Edge-to-edge display compatibility preserved.

## [1.1.0+24] - 2026-02-25

### Added

- Improved fractal catalog with comprehensive 196+ entry collection
- Enhanced visual assets for better user experience

### Changed

- Updated store listing descriptions with accurate fractal counts
- Improved onboarding flow with reduced page count and better landscape layout

### Fixed

- Fixed project memory access counts and last accessed timestamps
- Corrected fractal count from 350+ to 196+ across all documentation
- Resolved lint analyzer hints in fractal viewer screen

## [1.0.0+23] - 2026-02-15

### Added

- GPU-accelerated fractal rendering with 196+ fractal types
- Deep zoom with multi-precision rendering (float32 GPU, double-float GPU emulation, CPU fallback)
- 60+ colour schemes with sRGB-correct rendering
- Dual Mandelbrot/Julia viewer with real-time seed parameter adjustment
- Auto-Explore mode with intelligent zoom navigation
- 50+ built-in presets for famous fractal regions
- PNG export with optional transparency and up to 4K resolution
- WCAG AAA accessibility features (high-contrast theme, reduced-motion support, screen reader labels)
- English and Spanish localization
- Privacy-first design with no ads, tracking, or data collection

### Architecture

- Modular fractal system with 196+ GPU-rendered fragment shaders
- Three-tier precision engine for extreme zoom capabilities
- Real-time shader rendering up to 60 FPS
- Adaptive quality rendering for various device capabilities
- In-app diagnostic logging with export functionality
- Persistent history and preset management
