# RUST-CORE-01 aggregate inspection

[#390](https://github.com/TrebuchetDynamics/fractal-forge/issues/390) · `run_id=079f6085` · tested commit `c32849503fd126c9dd89627488b7d1456271299a`.

The Linux and Waydroid smokes passed on the same clean checkout, with
`RUST_CORE=true` and `FORCE_GPU_RENDER=true`. The fixture asserted engine
version `0.1.0`, a stable neutral snapshot at revision `0`, isolated handles,
and disposal. Each viewer case also held a native handle across repeated,
identical revision-`0` snapshots and captured the Flutter viewer before creation,
with the handle live, and after shutdown. The [owner review hold](../../../BLOCKERS.md#rust-core-01-closed--owner-review-required)
remains in force; these receipts authorize no successor stage.

## Linux

On 2026-12-09 21:15:47–21:17:28 UTC, the reserved-port wrapper ran under Xvfb
with pinned Flutter 3.47.9 / Dart 3.13.7 and Rust 1.95.0. All 100 IPv4 loopback ports in
`35100..35199` were bound simultaneously and released to the wrapper; it used a
mode-`0700` private `TMPDIR`. The only observed listener was `127.0.0.1:35100`.
Both test bodies passed, the [wrapper run](linux/run.json) exited 0, the
[terminal protocol](linux/protocol-success.json) returned `{"allTestsPassed":true}`,
and no owned PIDs remained. Built debug executable SHA-256:
`286162c7b0837662dbb1b132c38ef1e1fdde1be1ca65aee9c6bd5c56bdd76902`;
`libfractal_bridge.so` SHA-256:
`69fb5406a185f114f05f094b463cfd878d1198dbd7a4043f4d8f2ce6605bb7b6`.

```sh
timeout --kill-after=10s 660 bash scripts/run-native-integration.sh \
  integration_test/migration/rust_engine_smoke_test.dart --timeout 600 \
  --dart-define=RUST_CORE=true --dart-define=FORCE_GPU_RENDER=true
```

The wrapper also rejected missing `AUTOWORK_PORT_BASE` at exit 2: `AUTOWORK_PORT_BASE must reserve 100 non-privileged ports within 1024..65535`.
The successful run used the checked range above.

## Waydroid

The designated Android 13 x86_64 instance was rediscovered using `waydroid status`,
`waydroid adb connect` and `adb devices -l`. Session and container were `RUNNING`;
the explicit serial `192.168.240.112:5555` returned `device`, model
`WayDroid x86_64 Device` and boot completed `1`. Both `ANDROID_DEVICE` and
`ANDROID_DISPOSABLE_DEVICE` matched it. The app was absent before launch and no
active test worker was using the target. No host recovery or reset was used.

The [Waydroid run](waydroid/run.json) records the exact `flutter drive --debug`
command (21:17:30–21:18:49 UTC), built APK digest and forwarding helper path
(relative to the Git common dir) and SHA-256. `NATIVE_INTEGRATION_RESULT` and
`FLUTTER_TEST_OUTPUTS_DIR` were fresh paths in private scratch. The run used
the existing helper in place through a task-private SDK entry point, with the
same pinned Flutter, Dart and Rust and Android NDK `28.2.13676358`.
`35300..35399` was allocated by binding the full block as on Linux. Flutter used
host `tcp:35300` → guest `tcp:34513`. The saved guest-port option is a discovery
filter, not a bind request: it was omitted so Flutter could discover the guest
port, while the host forward remained reserved. [#519](https://github.com/TrebuchetDynamics/fractal-forge/issues/519)
supplied the retained input subset as an asset, fixing the prior
`PathNotFoundException` without changing the smoke's M0 input assertions.
The built APK's input subset, manifest and four PNGs matched the checked-out
assets byte for byte.

Both test bodies passed; `flutter drive` exited 0 and the
[terminal protocol](waydroid/protocol-success.json) was exactly `{"allTestsPassed":true}`.
Cleanup exited 0: only the observed owned forward was removed, all eight
pre-existing forwards were preserved, no owned host PIDs/listeners or app PIDs
remained, and ADB still returned `device`. The optional installed-APK hash
collector exited 1 at `pm path` because Flutter had uninstalled the test app;
subsequent `pm list packages` exited 0 with no matching package. There is no
post-cleanup installed-APK hash; the receipt records the built APK digest and
keeps the collector's exit separate from the driver and cleanup results.

## M0 comparisons

The [M0 image report](../../../tasks/evidence/RUST-M0-IMAGES.toml) integration
is an ancestor of the tested commit. The PNGs and manifest inputs/hashes match
that integration; the intervening `8d7b547d` changed provenance bindings, not
capture pixels or inputs. The [manifest](../../../migration/baseline/reference-renders/manifest.json)
loaded by both runs has SHA-256
`9e53d5bc7d2e3665be54f075ffa304b9e9b9a3134b2007d8bf0fbe1ee640431c`.

The M0 backend is **Flutter tester / Skia software runtime effects and Canvas**.
Both smoke targets reported the **native Flutter viewer `gpu` / `gpuFloat`** path
(Linux/Xvfb and Waydroid respectively). M0 draws on an offscreen software canvas;
the smoke captures the native viewer's repaint boundary. The M0 deltas describe
those different render and capture paths as a whole; the test does not isolate
individual causes or qualify physical-device GPUs, hardware performance, or
release artifacts. No tolerance was applied and no reference image was rewritten.

All captures are 256×256 at frozen time zero. Pillow independently decoded the
original and captured PNGs as RGBA and verified the hashes and deltas. Within each
row, the decoded pixels **and effective viewer state** were identical across all
three phases. Each of the three hashes for a row is shown by the shared value in
the table; the reportData JSONs retain separate phase fields and full states.

| Target | Case | Session / revision | Before = during = after `rgba_sha256` | M0 pixels compared | Pixels differing | Max channel delta |
| --- | --- | --- | --- | ---: | ---: | ---: |
| Linux | mandelbrot | 4 / 0 | `f9a8485d0c4e4828bfad02238589c46a2477de867250c5c3d7251c1a641bea69` | 65,536 | 8,190 | 254 |
| Linux | mandelbrot-edited | 5 / 0 | `8a90d78aae4d51457f15f5d8d7fdfc49335292433d7329d8fc1f5e0f99a5ee1b` | 65,536 | 123 | 255 |
| Linux | mandelbulb | 6 / 0 | `50b46f668442fee3a41d4148d5e2eed7319ba19570244b6d9028bfc98adc331a` | 65,536 | 5,219 | 156 |
| Linux | mandelbulb-edited | 7 / 0 | `ac83c7a9ce2389def40636d6c365818fbc587f8c175df0eda60c4f955f826e62` | 65,536 | 16,684 | 193 |
| Waydroid | mandelbrot | 4 / 0 | `0bbbd1c4a891d18abce92db5f5f897627200a8ebc9a53412c046d6478ec21f2f` | 65,536 | 11,523 | 255 |
| Waydroid | mandelbrot-edited | 5 / 0 | `05b4517e58adb6da3c65f721d90206303506802bc91d39434b1c604932cd9dc4` | 65,536 | 154 | 255 |
| Waydroid | mandelbulb | 6 / 0 | `1b1cf6c0af48b2b7fa2033f02c306ba8e1464890b212ad69aae10ff410496a5a` | 65,536 | 7,929 | 156 |
| Waydroid | mandelbulb-edited | 7 / 0 | `bad82edf44568db19120605cce22176c9cdc6389d9cd3a137f35d59c27ea516a` | 65,536 | 19,072 | 193 |

Committed reportData omits only `png_base64`. Originals remain under the run's
excluded `.orbi/` directory:

| Target | Retained reportData | Original bytes | Original SHA-256 |
| --- | --- | ---: | --- |
| Linux | [report-data.json](linux/report-data.json) | 447,231 | `38ad45811611b25d2bea708633b46a800f752120973a7dcfcacd48f313e21b96` |
| Waydroid | [report-data.json](waydroid/report-data.json) | 444,881 | `fe1a3a8ac8ef06b786ce4d37276656b742c58f9758e659996b5b69d8dc13d2f6` |

Originals relative to `.orbi/`: `linux/native-integration-03el_xab/outputs/integration_response_data.json`
and `waydroid/outputs/integration_response_data.json`.

## Offline checklist

The [bootstrap](../../../tasks/evidence/RUST-CORE-BOOTSTRAP.toml) and
[precision](../../../tasks/evidence/RUST-CORE-PRECISION.toml) reports record
passing component review. Their integration commits (`c33a368b`, `9ad099f9`)
match the reported trees and are ancestors of the tested commit. These reports
are not substitutes for the current offline or native results.

| Checkbox | Evidence |
| --- | --- |
| Two-crate workspace | Bootstrap report and [workspace manifest](../../../rust/Cargo.toml): `fractal-core` and `fractal-bridge`, no `fractal-render`. |
| Pinning | Bootstrap report; pinned [Flutter version](../../../fdroid/flutter.version) and [Rust toolchain](../../../rust/rust-toolchain.toml), exact FRB `=2.13.0` in [Cargo](../../../rust/crates/fractal-bridge/Cargo.toml) and `2.13.0` in [Dart](../../../packages/fractal_engine_bridge/pubspec.yaml) and both resolved locks; local codegen reported `2.13.0`, the version required by the [generation guard](../../../scripts/ci/rust-bridge-codegen.sh). |
| Pure core | Bootstrap report; current locked offline `cargo tree --package fractal-core --edges normal,build,dev --target all --all-features` showed no Flutter/Dart, Android, GPUI, FRB or wgpu dependencies; `core_rejects_platform_dependencies` passed. |
| Bridge | Bootstrap report and [probe API](../../../rust/crates/fractal-bridge/src/api.rs): opaque persistent create/version/snapshot and explicit disposal; [Dart adapter](../../../lib/core/services/engine/rust_engine_adapter.dart) is default-off and guarded on Web. Both target lifecycle tests exercised the real bridge, including isolation and closed-handle rejection. |
| Snapshot | Bootstrap report and [snapshot source/test](../../../rust/crates/fractal-core/src/snapshot.rs): session identity, `u64` revision and neutral six-field view, carried through the bridge. Neither viewer takes state from the probe. |
| Revision | `snapshots_are_neutral_stable_and_commit_atomically_without_wrap` passed: zero on creation, stable reads, one increment on mutation, no wrap on overflow. Both native receipts cover revision `0` reads. |
| Precision | Precision report, [Rust precision policy](../../../rust/crates/fractal-core/src/precision.rs) and [Dart replay codec](../../../test/migration/support/replay_codec.dart). Policy remains pure; the current Flutter renderer and Dart policy retain routing authority. |
| Parity | Precision report plus fresh [Dart export](../../../test/migration/precision_parity_test.dart) and [locked offline Rust comparison](../../../rust/crates/fractal-core/tests/precision_parity.rs). All 1,140 ordered events and 1,115 GPU ceilings matched exactly; the fresh vectors include 1,024 seeded cases plus named cases, threshold neighbors and hysteresis/reset coverage. |
| Both locks unchanged | `pubspec.lock`: `992e815d559121e411050c05a34dbfcb1eb9a29ba86a70c2088fe14261103306`; `rust/Cargo.lock`: `97ff3cde076b918449b860fd6b9099b3e30372603a9ebc92187d21f24848f559` (before and after). |
| Forbidden changes absent | Bootstrap/precision candidate inventories and this docs-only diff: no new pipeline, shader, module, catalog or UI changes, no Dart policy deletion, no default-flag, baseline or oracle changes, no camera/registry/CPU/wgpu successor work. |
| Full common offline gate | All eight stages exited 0 on the tested commit: locked offline Pub, Cargo fmt/clippy/locked offline tests, Flutter analyze, Flutter tests (4,618 passed, 9 existing skips), Python (804 passed, 1 existing skip, 232 subtests passed) and Bats (39 passed). The gate also verified both lockfiles unchanged. |

Focused `flutter test --no-pub test/migration/` passed all 209 tests,
including the check that the bundled smoke inputs match the retained source
records and reproduce the same four M0 inputs.
