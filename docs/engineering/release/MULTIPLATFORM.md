# Multi-platform releases

## Independent platform release campaign

Status: Accepted

The command-level pipeline (stage order, prerequisites, evidence layout, failure
signatures and the Play wrapper) is described in [PIPELINE.md](PIPELINE.md).

### Standing production publication default

The [owner's 2026-10-29 decision](../../../PRD.md#standing-release-defaults) confirms that an explicit release request authorizes production publication of every qualified requested platform. Once preparation and verification pass, publish the qualified subset automatically. Do not request another approval because other platforms failed or are unavailable.

Play defaults to production/completed, GitHub releases to published/non-prerelease, and web to the existing production site. Draft or nonproduction output requires an explicit override. Every technical qualification, frozen-artifact and remote-readback gate remains required. Planning, documentation and prepare-only requests do not authorize publication. Owner update (2026-11-29): the GitLab mirror and GitLab releases are release destinations again (pushed locally by `./release.sh`); GitLab CI dispatch stays deferred. New destinations, paid capacity, credential changes and destructive actions outside existing consent are not implied.

Owner update (2026-12-02): GitLab is no longer a release destination or a CI executor. `./release.sh` does not push the GitLab mirror and does not create a GitLab release; `.gitlab-ci.yml`, `scripts/gitlab_release.py` and the `--gitlab-ci` option are removed. The only GitLab contact that remains is F-Droid's own `fdroiddata` merge request (!46920), which F-Droid hosts on GitLab. This supersedes the GitLab part of the 2026-11-29 update.

The 2026-10-17 owner request supersedes the all-or-nothing publication policy below: attempt every platform, skip a platform-specific error, and continue qualified independent lanes. See [the accepted policy](../../../PRD.md#independent-platform-release-policy). For Play-only publication use `scripts/release-play.sh --device "$ANDROID_DEVICE" --disposable-device "$ANDROID_DISPOSABLE_DEVICE"`, not the root dispatcher. The independent-lane route is `./release.sh --best-effort --prepare=X.Y.Z --build-number=N`; it bypasses GitLab and writes `release-artifacts/campaign.json` without publishing. For an explicit release request, proceed after campaign verification without another owner prompt. `./release.sh --best-effort --publish=X.Y.Z --build-number=N` revalidates the frozen identity, exact mapped qualification receipts, evidence manifest, and artifact provenance before lane-scoped publication. Missing or unknown qualification remains a lane skip, never an implicit pass. Keep the same frozen version/build, artifact directory and campaign file on both invocations; `X.Y.Z` and `N` are placeholders, not a selected identity. The no-argument release command now runs `scripts/release_next.py`, which chains these two phases and the release-wide steps. The deferred GitLab CI dispatcher `scripts/gitlab_release.py` is reachable only with an explicit `--gitlab-ci`.

Owner update (2026-11-29): GitLab login, mirror pushes and GitLab release publication are resumed through `./release.sh`; GitLab CI dispatch stays deferred. The historical section below still describes the CI route only. The best-effort launcher uses local/native builders and evidence tools; it removes `GITLAB_CI` from child environments and never fabricates CI/device evidence. Owner update (2026-11-29): Linux qualifies when the official native journey and export validation pass with a protocol receipt bound to the frozen revision; the tarball is then published to the GitHub and GitLab releases. Windows, macOS and iOS remain unknown until platform-specific journey/export receipts are available, and therefore cannot be published.

| Lane | Candidate and destination | Required lane-local proof |
| --- | --- | --- |
| Android/Play | Signed AAB and configured ABI APKs; Play production/completed | Existing device/journey/gallery checks; certificate/version/hash validation; live upload readback |
| F-Droid | Reproducible unsigned APKs plus metadata | Existing reproducibility, official lint/source scans and relevant Android qualification; maintainer acceptance is external, not automatic production publication |
| Web | Verified web bundle; existing Cloudflare Pages production project | Real 2D/3D edited-state PNG journey, browser/saved-data checks, asset validation and deployed-site readback |
| Linux | Verified native tarball; published GitHub release | Native launch/journey/export checks, packaging/provenance/checksums and download readback |
| Windows | Verified native ZIP; published GitHub release | Actual supported Windows host, native journey/export/packaging checks and download readback |
| macOS | Distribution-ready native app/package; configured production distribution | Actual macOS host, native journey/export, required signing/notarization and artifact readback; unsigned archive alone is insufficient |
| iOS | Signed/provisioned production submission | Actual macOS/Xcode host, iOS journey/export and store prerequisites; current unsigned archive path is insufficient |

Planner's orchestration contract:
- Snapshot candidate identity once. Per-lane records bind exact artifacts, sizes/hashes, source/version/SDK/lock identity, checks, error stage, skipped reason and observed publication identifiers. No stale prior-version substitution, missing-row success, empty-artifact publication or cross-lane credential prerequisite.
- Keep the common source/integrity/privacy/compatibility validation barrier. Build each independent lane with isolated output; gate its evidence and publisher on that lane's required checks, not the existence of unrelated artifacts. Generate checksums/SBOM/notices for the admitted subset only while retaining explicit records for every omitted lane.
- A stage dependency prevents only its own lane/dependents. Do not implement this as global `allow_failure`, `|| true`, disabled validation, or marking missing artifacts verified. A shared defect stops all affected lanes and is not relabeled platform-local merely to publish.
- Use existing build/test timeouts; planner's initial queue-availability deadline is 15 minutes per unavailable native host, explicitly configurable before the run. Retain timing/timeout/error logs. Missing hosts/signing/credentials are skipped-unavailable, not fake build attempts; no installation or paid capacity is implied by this plan.
- Reuse the same immutable artifacts on retry. Read remote tag/release/deployment/store state before repeating an uncertain write. No force-tag, destructive rollback or repeat Play upload based only on a timeout. Keep unknown publication separate from skipped-failed.
- The final machine/human report says complete or partial with per-lane proof; all-skipped/common-gate failure is nonzero and publishes nothing. A partial success must not claim all-platform readiness. Apple store/F-Droid acceptance still require their real external outcomes.

**Historical identity note (2026-10-23):** the retained RELEASE-002-75 check used `1.1.108`/108 and observed `fdroid/version.properties` at 1.1.110/110. Neither selects a new production identity. Read the committed [`fdroid/version.properties`](../../../fdroid/version.properties) (1.1.125/125 at this revision); metadata is not lane qualification. Do not downgrade it or reuse a consumed version code. A later authorized production continuation must reconcile live consumed versions and the existing deployment first, as specified in the [continuation plan](../../../PRD.md#release-continuation-plan--2026-10-23). Preparing the historical fixture does not qualify a replacement for that deployment.

Preparation retains complete shared/build/journey stage output under the artifact directory's `stage-logs/<commit>-<invocation>/` directory. The campaign references that invocation's logs; stale synthetic failures from script tests are not current-run evidence. Web inventory compares regular tar members with the file/hash manifest, excluding directory entries. Browser receipts retain stdout/stderr, JSON/HTML reports and result artifacts under the execution environment's temporary directory (`TMPDIR`); preserve those referenced paths with the campaign before cleaning temporary output. The lane uses `production-saved-session.spec.mjs`; the separate task-owned `smoke-session-conflict.spec.mjs` verifies restoration without a smoke-module override. Linux records the full automated command verdict separately from its still-unknown qualification and pending retained-image human review.

Native and browser qualification require a real current `AUTOWORK_PORT_BASE` allocation: 100 ports starting within 1024–65436. No default browser range is authorized. Select a free block using the [runbook's port allocation](../runbook.md#owned-linux-runtime-with-reserved-ports) rather than borrowing an earlier receipt's range. Linux uses `scripts/run-native-integration.sh` with pinned `FLUTTER_ROOT` and private `TMPDIR`; an exit-zero wrapper is insufficient without matching source/SDK/loopback/cleanup receipts and the official callback. The automated result still leaves retained-image, EN/ES/inspired-entry and human-review requirements unknown. Web serves the exact verified archive on an owned allocated loopback endpoint, checks the served bundle hash, and requires a nonempty passing Playwright JSON report; missing/all-skipped/flaky/error reports do not qualify a lane. Hardware-browser deployment smoke remains a separate actual prerequisite, not something a JSON test fixture or headless run supplies.

The existing Waydroid instance is **already the owner-designated Android test target**; its selection is not an unresolved release input. Use the [standing Waydroid contract](../testing/waydroid-headless.md#standing-owner-designation-use-this-waydroid-target), verify its current serial and coordinate access with active workers. A release-signed test build in that container does not revoke its designation. Explicitly encode the existing consent: the campaign forwards `ANDROID_DEVICE` as `--device` and `ANDROID_DISPOSABLE_DEVICE` as `--disposable-device`. Matching IDs remain required, but do not re-ask the settled target question. This scope covers the documented test-app replacement cycle, not container resets, other devices/data or publication. Run Android qualification on that Waydroid target; do not require a physical phone as its replacement. Follow the [working Android test sequence](../testing/waydroid-headless.md#working-android-test-sequence), which puts the established routing recovery, conditional key enrollment, readiness checks and test invocation in execution order. Any separately required physical-device/hardware claims remain distinct from those Waydroid results. If transport fails, follow the [Waydroid preflight and exact-blocker contract](../testing/waydroid-headless.md#release-preflight-and-exact-blocker-reporting) before skipping the lane: record current serial/session state, helper and `get-state` results, host/guest diagnostics, and the precise missing access or failing command. Never collapse a running-but-ADB-unreachable container into an unexplained “device unavailable,” confuse helper exit zero with connectivity, or ask again for the already-settled target designation.

Preparation and publication remain separate invocations, not separate approval requests for an explicitly requested release. The CLI above is the supported local route; publication still requires the lane's configured credentials and cannot make missing qualification pass. Apple signing/store submission is not implemented by the current scripts: if no existing approved production route, signing or native host is available, record skipped-unavailable; this campaign does not authorize building a new store-submission system or buying access. Existing `REL-JOURNEY-*` and their live follow-ups retain their IDs, proof and access gates; reuse them rather than creating duplicate product qualification tasks. Existing user task order/focus and paused schedules are unchanged.

### Local campaign execution environment

The campaign reads credentials and host details from the process environment,
and a missing variable is reported as a lane skip. The canonical prerequisite
table, the exact exports, the per-lane failure signatures and the single-command
Play wrapper are maintained in [PIPELINE.md](PIPELINE.md#prerequisites); the
history of the first observed failures is in the
[1.1.119 execution record](ALL_PLATFORMS_1.1.119.md#local-campaign-execution-environment).

Prerequisites for a fresh release worktree:

- Select the SDK in [`fdroid/flutter.version`](../../../fdroid/flutter.version) (3.47.9 at this revision) and the provisioned Flutter/pub/Rust caches via the [common offline setup](../../../AGENTS.md#common-offline-integration-gate); do not use an ambient SDK. The full offline gate includes Cargo fmt/clippy/locked offline tests, analyzer, Flutter/Python/Bats and unchanged `pubspec.lock` and `rust/Cargo.lock`. It does not replace any lane-local device/browser qualification.
- Run `flutter pub get --offline --enforce-lockfile` inside the worktree before
  the campaign. Without its own `.dart_tool/package_config.json`,
  `flutter analyze --no-pub` falls back to the enclosing checkout's config and
  reports false duplicate-type errors ("element type … can't be assigned").
- Link or copy the authorized `android/key.properties` into the worktree; the
  `android-build` stage dies with `Missing android/key.properties` otherwise.
- Set both `ANDROID_DEVICE` and `ANDROID_DISPOSABLE_DEVICE` to the same ID. The
  device gate refuses to run (exit 2) when only one is set.
- Long campaigns outlive an interactive tool call; run them under `tmux` and
  poll the campaign file instead of blocking.

The builder's availability check reports only the *first* missing requirement per
lane, so `skipped-unavailable` means "the invocation did not supply this
prerequisite", not "the repository has no tool for this lane":

- `Android signing credentials unavailable`: export the keystore pair from
  [PIPELINE.md](PIPELINE.md#prerequisites).
- `F-Droid CLI unavailable …`: set `FDROID_BIN` to the container adapter; the
  Podman image is cached locally.
- `required native host unavailable: darwin|windows`: the lane genuinely needs
  that host; do not substitute a Linux build.

For Waydroid transport, use the helper `waydroid adb connect`; a raw
`adb connect <ip>:5555` can fail with *No route to host* while the helper
succeeds. Guest-routing recovery after a real failure needs root for
`sudo systemctl restart waydroid-container`; unavailable sudo blocks that repair,
not the settled target choice. See [the Waydroid contract](../testing/waydroid-headless.md#working-android-test-sequence).

## Current release status

For the most recent Play-only outcome see [PLAY_1.1.126.md](PLAY_1.1.126.md): production/completed code 126 from `acdcbfdd` and exact AAB hash readback are confirmed. Full offline and Waydroid gates passed, including the 300-second soak (2% jank). At 2026-11-23T00:56:32Z, all 12 probed storefronts still showed 1.1.125; propagation was pending. Direct Google review and end-user availability are unconfirmed. Other lanes were not requalified or republished. Do not reupload to address pending propagation. This is the latest cited receipt, not a fresh live probe. The note below is retained operating history.

**Historical Play observation (2026-11-03):** production was **1.1.120 (120)**, status completed, published from `main`
(application code `7a6daf28`) — see [PLAY_1.1.120.md](PLAY_1.1.120.md). That was
a Play-only operation: the other lanes keep their 1.1.119 record and were not
revalidated or republished.

## Historical GitLab route — deferred, not current instructions

All commands, runner setup and CI variable instructions below describe the legacy GitLab workflow only. They do not authorize login, mirroring, dispatch, runner provisioning or publication under the current exclusion. Current routes and partial-lane policy are above.

Historical operating note (2026-10-16; conflicts with the current PRD deferral
and superseded by the best-effort route above): this document recorded resumed
GitLab release scope. GitLab remains the only CI executor for the legacy route,
and every existing build, Android-device, cross-platform journey and evidence
gate still applies; this is not a qualification waiver. GitLab `main` is
mirrored at the release commit and publication is dispatched through
`scripts/gitlab_release.py` (`release.sh`). Even `--target play` still depends on
GitLab CI; there is no verified non-GitLab release route.

Readiness as of 2026-10-16: the GitLab project's `main` pipelines fail with zero
jobs because no runners are available for the required tags
(`saas-linux-medium-amd64`, `saas-windows-medium-amd64`, `saas-macos-medium-m1`,
`fractal-android-device`). Before a full release can finish, verify the GitLab
account identity, register/enable runners for those tags (including a protected
tagged Android device runner with a connected device), and configure the
protected CI/CD variables below. Publication is therefore not yet dispatched; do
not bypass guards or pretend that this documentation changes script behavior.

The following commands describe the **legacy GitLab route**, retained for reference only. Do not run them while the current GitLab deferral applies. Current preparation is the explicit best-effort route above; its existence does not waive any lane's evidence or authorize publication.

Historical complete-release commands from the repository root:

```bash
./release.sh                       # detect next patch, prepare, push, release, wait
./release.sh --dry-run             # preview next patch using cached tags; no changes/network
./release.sh --prepare             # automatically prepare/build/verify without publication
./release.sh --publish=1.1.105      # dispatch an explicitly prepared version
PLAY_TRACK=production PLAY_RELEASE_STATUS=completed ./release.sh --target play --publish=1.1.108
```

No arguments means the full publishing pipeline. The script requires committed
app changes. `--target play` limits publication to Play: it does not deploy the
website or publish GitLab/GitHub releases, and keeps every existing validation,
platform-build, Android-device, F-Droid-scan and evidence gate. Play defaults to
production/completed. Explicitly set `PLAY_TRACK=internal PLAY_RELEASE_STATUS=draft`
only when a nonproduction release is requested. Play-only preflight does not need
GitHub/Cloudflare credentials.

For automatic version preparation, the script requires committed
app changes, fetches tags from `origin` and `gitlab`, then increments the highest
numeric `vMAJOR.MINOR.PATCH` tag. An already prepared version newer than the tags
is reused after a failed preparation/dispatch. The patch is the Android build
number. The script updates `fdroid/version.properties`, generates missing
Fastlane and changelog notes from commit subjects, commits only those metadata
files, and pushes both remotes before dispatching CI. Existing authored release
notes are preserved. `pubspec.yaml` remains the development version.

Both remotes must exist and the GitLab branch must be protected. A dirty tree,
divergent/behind branch, failed push, or mismatched pipeline commit stops the
release; the script never force-pushes. If a release tag already exists and a
publication job fails, retry that job in GitLab using its verified artifacts.
The no-argument command starts the next patch after a tagged release.

GitLab project: <https://gitlab.com/TrebuchetDynamics/flutter-fractal-forge>.
Configure `glab auth login --hostname gitlab.com`; `GLAB_BIN` can select an
installation outside PATH. `GITLAB_RELEASE_PROJECT` or `--project` selects another
GitLab project. The CLI checks authentication and submits one pipeline; it never
builds locally or dispatches GitHub Actions. `--no-wait` returns the pipeline URL
immediately; Ctrl-C stops watching without canceling the remote build. The default
wait is four hours, adjustable with `--timeout=SECONDS`.

For the first mirror setup:

```bash
git remote add gitlab https://gitlab.com/TrebuchetDynamics/flutter-fractal-forge.git
git push gitlab main --tags
```

The automatic release command pushes both remotes. For ordinary development CI,
push the branch to GitLab. GitHub is the upstream source and published
release mirror; GitLab is the **only CI executor**. `.gitlab-ci.yml` runs analyzer,
full Flutter host tests, shell/Python regression tests, research tests, and the
emitted Dart integration check for branches and merge requests. The protected
default branch also runs the five Android integration suites on the device runner.

Update of 2026-12-02: GitLab has no runners, so that pipeline does not run for
ordinary development. The check for a pull request is the GitHub workflow
[`flutter.yml`](../../../.github/workflows/flutter.yml): the analyzer and the
full `flutter test` suite on the pinned Flutter SDK. It reads no secret and
publishes nothing. The path-scoped `rust.yml` is the only other GitHub workflow.
`.gitlab-ci.yml` and the GitLab dispatcher were removed on the same day; the GitLab passages in this document are historical.

### Legacy release jobs and gates

| Job | Result |
| --- | --- |
| android | Verified signed AAB and three ABI APKs |
| device-gate | Existing Android integration, offline, soak and performance checks |
| linux | Linux x64 tarball |
| windows | Native Windows x64 ZIP |
| apple (macos / ios) | Native unsigned application archives |
| web | Validated web bundle, including landing assets and shaders |
| fdroid | Twice-built reproducible unsigned APKs and fdroiddata metadata |
| fdroid-scan | Official metadata lint and source scan for all three ABIs |
| evidence | Complete artifact set, commit/version/checksum verification, SBOM, notices, device evidence |
| publish | GitLab packages/release plus published GitHub release |
| deploy-web / deploy-play | Deploy the verified web archive and upload the verified AAB |

Release jobs run only for an explicit API/web pipeline on a protected branch.
Ordinary pushes and tags never publish. Every build and the Android device gate
must succeed before evidence can pass. Both evidence and F-Droid scanning must
succeed before publication. The legacy GitLab pipeline described here has no optional platform failures; it is not the implemented independent-lane `--best-effort` route above.

Publication jobs share a resource group. Play defaults to `production` and
`completed`; explicit `PLAY_TRACK` and `PLAY_RELEASE_STATUS` overrides remain
available for owner-requested test releases. Google Play listing metadata is updated
by the existing uploader. GitHub releases are published by default; explicitly set
`GITHUB_RELEASE_DRAFT=true` for a requested draft. GitLab releases are published with
checksummed downloads. Deployment retries reuse the same pipeline's evidence;
retry failed jobs in GitLab instead of rebuilding already-published binaries.
Artifacts expire after seven days; published GitLab packages remain available.

The pipeline does not make Apple archives App Store-ready: certificates,
provisioning, notarization, and Apple store submission are still required.
F-Droid has no APK upload publication API; its maintainers must accept metadata
and its own builders reproduce the APKs. These are explicit limits, not bypassed
checks. This migration preserves the existing unsigned Apple build behavior.

### Legacy runner setup

- Linux jobs: GitLab hosted `saas-linux-medium-amd64`, a digest-pinned
  Android toolchain image; bootstrap installs the Flutter version named by
  `fdroid/flutter.version` (currently **3.47.9**) from the official Git tag.
- Windows: GitLab hosted `saas-windows-medium-amd64`; Git Bash and Visual Studio
  must be available. The job installs the pinned Flutter checkout.
- Apple: GitLab hosted `saas-macos-medium-m1`, `macos-15-xcode-16`. Hosted macOS
  requires a supported GitLab plan or open-source-program access. Alternatively,
  use an owned macOS runner and change its tag/image in `.gitlab-ci.yml`.
- Device gate: register a **protected**, tagged shell runner
  `fractal-android-device`, with the `fdroid/flutter.version` SDK (currently
  3.47.9), Android SDK/JDK, adb, and a usable
  Android device (or the existing Waydroid environment). Disable untagged jobs.
  The device gate is serialized. Do not run untrusted merge-request jobs on it.

GitLab account identity verification is required before CI jobs can run (this is
separate from `glab` login). Runner access and compute quota must be configured
before a full release
can finish. Missing native/device runners leave jobs pending; they are not
silently skipped. `fdroid/flutter.version` is the canonical SDK pin used by
Linux/native bootstrap and F-Droid metadata. The container supplies Android
build tools; its bundled Flutter version is replaced by the canonical pin.

### Legacy protected CI variables

Create these in GitLab **Settings → CI/CD → Variables**, restricted to protected
refs. Use GitLab **File** type where specified. Do not commit their contents.

| Variable | Type | Purpose |
| --- | --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Masked variable | Base64-encoded Android upload keystore (same pinned certificate) |
| `ANDROID_KEY_PROPERTIES_FILE` | File | `storePassword`, `keyPassword`, `keyAlias`; job adds absolute `storeFile` |
| `PLAY_SERVICE_ACCOUNT_JSON` | File | Existing Play service account JSON |
| `GH_TOKEN` | Masked variable | GitHub repo contents write for release and tag |
| `CLOUDFLARE_API_TOKEN` | Masked variable | Scoped Pages deployment token |
| `CLOUDFLARE_ACCOUNT_ID` | Variable | Account containing the Pages project, if account discovery is ambiguous |

Android signing is needed for both prepare and publish. Publication credentials
are checked before a publishing pipeline starts its builds. GitLab package and
release publication uses its job-scoped `CI_JOB_TOKEN`. Keep the default branch
protected and enable GitLab's prevention of outdated deployment jobs. No tokens
are placed in command arguments, artifacts, or repository files by the new
publisher; signing properties are job-local and excluded from artifacts.
