# BLOCKERS

This file contains only hard blockers that require user action.

## Active

### #526 — Mandelbrot selection checkpoint in the Gaussian replay

`gaussian_prime_lattice/session` step 2 selects Mandelbrot with no overrides.
The retained Rust default is `colorScheme=0`, pan `(-0.5, 0.0)`, zoom `0.35`.
The live Dart oracle reports `colorScheme=1`, pan `(-0.747, 0.1)`, zoom `8.0`.
The Stage C decision on #386 preserves the retained Mandelbrot default, but
#526 acceptance item 1 requires exact replay of the scenario. Neither oracle
has been changed.

**Owner question:** Should this one checkpoint explicitly verify the retained
Mandelbrot default, or should this issue adopt the live Dart Mandelbrot
selection default in Rust?

### RUST-CORE-01 closed — owner review required

The [aggregate inspection](docs/qa/rust-core-01/README.md) records passing
[Linux](docs/qa/rust-core-01/linux/run.json) and
[Waydroid](docs/qa/rust-core-01/waydroid/run.json) smokes and the offline checks.
No successor stage starts before the owner's answer.

**Owner question:** After reviewing the RUST-CORE-01 receipts, should the migration
stay paused or continue under a separately approved successor scope?

### F-Droid external qualification inputs — 2026-11-10

**These are external evidence requirements, not new owner-approval requests.**
The existing deploy-fdroid grant and designated Waydroid consent remain valid.
Internal gate timeouts and premature historical task closure are engineering work
tracked through GitHub Issues and Orbi, not user actions. The [deployment blocker table](docs/engineering/release/FDROID.md#deployment-blockers-and-recovery--2026-11-10)
owns the full evidence, affected task IDs, next actions and success criteria.

- **FDROID-003-29b7a403 — Adreno retest:** The original reviewer or an already-authorized comparable Adreno 610 target must supply a retest bound to the final reviewed APK/source/hash and saved scenarios. Fresh MR discussion readback still contains only the historical v1.1.104 crash. First complete the required Android gate and provide a safe, bound artifact, then post/read back one request in the existing thread. No physical phone is required instead of Waydroid. Release leases while waiting.
- **FDROID-004-29b7a404 — Official verification:** The retained local environment lacks the official buildserver/CLI verification outputs. The restricted adapter supplies lint/source scans only. Resume through the supported official environment or an explicitly unqualified existing-MR maintainer verification request once the source/reference inputs exist. Require the actual three-build reproducibility, metadata and signed-APK scan outputs; old CI cannot substitute.
- **FDROID-005-29b7a405 — Maintainer acceptance/indexing:** After same-candidate Android, signed-reference, official and Adreno qualification, F-Droid maintainers must review/merge and publish/index the app. Fresh MR readback is opened/unmerged on the old head. Public catalog comparison is unrun, not evidence of absence. Resume on actual maintainer response and verify package/version/source/APK hash/signer before claiming publication.

The historical task store labels FDROID-002 through FDROID-005 done/Verified
without complete acceptance evidence. Preserve those records and reconcile
remaining qualification in GitHub Issues; the old receipts do not prove deployment.

### Historical triage of retained runner notices

NUM-WALL-02 had its 2026-10-19 task-only loopback decision. At this handoff, APP-001-47, SINEWARP-001-aa and ACAD-007-f8 still needed technical integration/qualification after the ACAD-008-74 setup repair; EXPORT-001-f3 had a failed-check/report-consistency issue. These were not new scope approvals or requests for owner decisions. See [the handoff limits](docs/engineering/runbook.md#queue-and-retained-check-handoff).

**2026-11-10 source-bound check reconciliation:** The accessibility notice and
`RUST-CORE-BOOTSTRAP` scope hold had a bounded
[comparison-repair contract](docs/tasks/source-bound-review-gates.md#scoped-reconciliation--2026-11-10)
in the retained task records. No new owner answer was required for those named
harness changes. Retained fixtures and the clock-only guard remain immutable;
that reconciliation did not establish implementation, full-gate results, or live
qualification.

### BLK-20261005-003 — Choose which viewer actions remain directly visible

- Status: ACTIVE
- Category: USER_DECISION
- Owner: user
- Task/Card: t_4fdf9ad0
- Blocked scope: Final action hierarchy for the viewer overflow menu
- Why blocked: Run 270 found existing viewer-controls tests treat looper, Fourier, and report as direct-access controls, while the proposed overflow grouping moves them. The worker reverted its incomplete attempt.
- Evidence: `hermes kanban runs t_4fdf9ad0 --json` reports run 270 blocked; existing viewer-control widget tests include keyboard, semantics, and viewport checks; card contract names a conservative default grouping.
- User action required: Choose A) move export/share, looper, Fourier, wallpaper, and report into overflow while keeping core navigation/randomization/color controls direct, or B) keep looper, Fourier, and report directly visible and move only export/share and wallpaper.
- Default if no answer: B, preserve looper/Fourier/report direct-access guarantees and move only export/share and wallpaper into overflow. Run 299 identified explicit compact-size and keyboard/screen-reader guarantees, so this is the smaller evidence-backed interpretation of the original preserve-primary contract.
- Proceeding with: Default B applied, pending answer. After run 299 re-raised the hierarchy question, fleet governor replaced current guidance and resumed the original card using triage_resume.py. The project worker owns the secondary-only menu implementation; existing primary keyboard, semantics, viewport and callback coverage stays intact. No rendering, publication or external action changes.
- Asked: Telegram cron report, 2026-10-05
- Resume condition: Apply the selected grouping when the original viewer-menu card can be resumed without overlapping work.
- Created: 2026-10-05
- Last checked: 2026-10-05

### BLK-20261005-005 — Confirm the two Explore catalog groups

- Status: ACTIVE
- Category: USER_DECISION
- Owner: user
- Task/Card: t_9e78cf82
- Blocked scope: Final exact-coverage denominator for the VIS-005 Explore inventory
- Why blocked: The task contract asks for both Explore groups, but no project document names them. `CatalogRepository` exposes `CatalogFamily.core` and `PerformanceFractalCatalog`; the worker requested confirmation before treating these as the two groups.
- Evidence: `lib/features/catalog/data/catalog_repository.dart:19-50`; `CatalogFamily.core` and performance modules; `hermes kanban show t_9e78cf82` and run 305.
- User action required: Should VIS-005 treat the two groups as A) core plus performance catalog families, or B) different groups you intended?
- Default if no answer: A, core plus performance catalog families.
- Proceeding with: Default A applied, pending answer. Fleet governor resumed original t_9e78cf82 with core plus performance as the explicit inventory denominator; prerequisite count repair t_8f16da6f completed with 14 passing tests. No replacement card, rendering change or product expansion.
- Asked: Telegram cron report, 2026-10-05
- Resume condition: Inventory proceeds now on A; if the owner supplies different group names, reconcile the reversible inventory interpretation without changing rendering.
- Created: 2026-10-05T21:22:47-06:00
- Last checked: 2026-10-05T21:22:47-06:00

## Resolved

### Q-RUST-PLAN-11 — Planning stopped

- Goal: RUST-ENGINE-001 remains unmet. RUST-PLAN-11 reached round 10 of 10; no successor planning task is saved.
- Remaining proof: The [final proof map](docs/tasks/RUST-PLAN-11.md#remaining-proof-and-continuation) retains unsupported module semantics, scheduled wall randomization/non-skipped morph, lossless production consumers, snapshot-only legacy rendering, whole-session quiescence/rollback and M3-M14/auxiliary/final qualification. Existing native compilation does not prove installed assertions or app/browser/hardware qualification. Open RUST-CORE-01 remains unchanged.
- Independent work: RUST-M2-LINUX-SESSION and RUST-M2-WAYDROID-SESSION can execute the existing inert whole-session fixture under their original gates and standing target consent. Neither waits for this continuation decision.
- Question: After those fixture executions, whether/how should RUST-ENGINE-001 continue beyond planning round 10 of 10 for the remaining proof, without waiving any existing gate?
- Resume condition: Record explicit continuation direction in RUST-MIGRATION-CONTINUE (owner-owned, Needs decision). This is the planning-limit stop, not a request to reapprove routine engineering, the designated Waydroid target or technical recovery.
- Answer: 2026-12-06 — Owner authorized continuation for RUST-PLAN-12 through RUST-PLAN-21 as GitHub planning batches under [GitHub epic #386](https://github.com/TrebuchetDynamics/fractal-forge/issues/386); no gate is waived.

### BLK-20261005-004 — Confirm the active product-scope document

- Status: RESOLVED
- Category: USER_DECISION
- Resolved: 2026-10-11
- Resolution: Owner selected B in the repository interview: the current backlog/README governs active product scope. Conflicting older PRD requirements remain historical or deferred. The accepted Android/web/Linux journey and explicit classifications are recorded in `PRD.md#active-release-contract`.
- Owner: user
- Task/Card: DOC-PRD-001
- Blocked scope: Final reconciliation of product requirements shared by root `PRD.md` and `docs/planning/PRD.md`
- Why blocked: The root PRD states MVP requirements that `TODO.md` calls deferred or that current product support no longer treats as MVP (for example short-video export and iOS release). The planning PRD is a dated readiness snapshot, not an explicit superseding decision.
- Evidence: `PRD.md` sections 2, 7 and 13; `TODO.md` OUT OF SCOPE and P2-5; `docs/planning/PRD.md` historical audit header.
- User action required: Which source states active product scope: A) root `PRD.md` remains the approved baseline and `TODO.md` records deferred items, or B) the active backlog/README supersedes conflicting root-PRD items?
- Default if no answer: B, treat the root PRD's conflicting unimplemented items as historical until revalidated; do not add product scope.
- Proceeding with: Explicit owner choice B replaces the provisional default. DOC-PRD-001 reconciles the affected documents. New release qualification remains planned, not verified.
- Asked: Telegram cron report, 2026-10-05
- Resume condition: Record which document owns active scope, then reconcile requirements and goal tasks without changing implementation.
- Created: 2026-10-05T20:35:25-06:00
- Last checked: 2026-10-11

### BLK-20261008-001 — Pin down the incorrect 3D control behavior

- Status: RESOLVED
- Category: USER_INPUT
- Resolved: 2026-10-08
- Resolution: User clarified that 3D rotation and panning felt wrong. Added viewport-relative orbit sensitivity, screen-relative camera-target pan, and pan-target wiring for every registered 3D module.
- Evidence: `test/fractal/fractal_renderer_gesture_test.dart` covers portrait-axis orbit/pan scaling, two-finger pan without tilt/zoom, and rotated-camera pan. `test/modules/mandelbulb_shared_pan_target_test.dart` verifies custom uniform bindings and pan use across registered 3D shaders. Targeted tests passed; full `flutter test --concurrency=2 --reporter compact` passed 2,562 tests with 8 skipped; `flutter analyze` reported no issues.

### BLK-20261007-001 — Confirm the Play production recovery gate

- Status: RESOLVED
- Category: USER_DECISION
- Resolved: 2026-10-07
- Resolution: Owner accepted the proposed recovery gate for Play 1.1.107/code107: monitor Android Vitals crash-free users for the first seven days; if any 24-hour window falls below 99.5%, Juan Tamez publishes tested hotfix 1.1.108/code108 to production/completed using `PLAY_TRACK=production PLAY_RELEASE_STATUS=completed ./scripts/build-upload-playstore.sh --build-name 1.1.108 --build-number 108`.
- Evidence: Telegram clarification response: “Accept the proposed gate.” The signed AAB SHA-256 `41ed401f63380dd4d84b44ca8539a7124daf1fe6e3d201d68ecbbf8aa3083468` was uploaded; receipt `play-console-upload/release-1.1.107-main-7ede1242/play-publication-receipt.json` records edit `18271163851051330565` and `postCommitVerified: true`. Fresh Android Publisher readback confirms production versionCode 107 `completed` and the en-US release note is present; readback evidence is in `play-console-upload/release-1.1.107-main-7ede1242/release-notes-readback.json`.

### BLK-20261005-002 — Approve focused visual verification

- Status: RESOLVED
- Category: USER_DECISION
- Resolved: 2026-10-05T17:55:42-06:00
- Resolution: Owner approved narrow formula-preserving corrections and focused regression/GPU verification, and chose preserving each fractal's established formula while tuning defaults/rendering and fixing implementation bugs.
- Evidence: User answers via native clarification; `test/modules/module_registry_widget_test.dart`; `test/shaders/escape_time_family/families/nova_shader_assets_test.dart`; `integration_test/catalog/generate_gpu_thumbnails_test.dart`; real-GPU captures under `build/test_output/nova-convergence-regression-green/` and `build/test_output/newton-z3-initial-default-after-fix/`.

### BLK-20261005-001 — Admit launcher repair and a new media capture

- Status: RESOLVED
- Category: USER_DECISION
- Resolved: 2026-10-05T14:55Z
- Resolution: Owner authorized the launcher define-forwarding repair and recapture during the 2026-10-05 fleet audit. The restriction was agent-written card scope, which is not a valid user blocker under the updated hard-blockers policy. Work routed to t_8b02fb11.
- Evidence: t_8b02fb11; scripts/capture-launch-media.sh:33 lacks --dart-define=FORCE_GPU_RENDER=true.

> <details><summary>Original entry</summary>
>
> #### Original active record (BLK-20261005-001)
>
> - Former status: ACTIVE
> - Category: USER_DECISION
> - Impact: SCOPE_BLOCKING
> - Owner: user
> - Task/Card: t_b4e2f5ad
> - Blocked scope: MEDIA-001 application-GPU and nine-image qualification
> - Why blocked: Original contract permits one exact capture then read-only diagnosis; it prohibits launcher/source edits and capture reruns. Run141 diagnosed the omitted FORCE_GPU_RENDER define selecting the integration black placeholder. GPU prerequisites do not authorize changing that fixed scope.
> - Evidence: Original t_b4e2f5ad title/body and run141; scripts/capture-launch-media.sh; lib/core/services/platform/runtime_mode_service.dart:47-71; renderer placeholder at FractalRenderer:383-391. Nine black 320x320 captures, not media acceptance.
> - User action required: Authorize a narrowly bounded launcher define-forwarding repair and one fresh MEDIA-001 capture on the original card, retaining the nine-image quality gates and no publication/deployment.
> - Resume condition: Scope is explicitly admitted; the project profile can repair launcher forwarding, verify application GPU use and run the capture without changing or weakening original qualification criteria.
> - Created: 2026-10-05T12:12:31.155457+00:00
> - Last checked: 2026-10-05T13:06:07Z
> - Reconciliation: Current original card still forbids source edits and capture reruns. Read-only diagnosis is complete; its done state is not MEDIA-001 qualification. No accepted later scope admission was found. Exact next dependency is launcher define-forwarding repair plus one fresh 320x320 nine-image qualification attempt; existing GPU prerequisites do not authorize it. Other project slices remain available.
>
> </details>
