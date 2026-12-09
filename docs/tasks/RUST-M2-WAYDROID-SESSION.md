# RUST-M2-WAYDROID-SESSION — Android whole-session fixture

On **2026-12-09, 14:52:59–14:54:30 UTC**, the designated headless Waydroid
instance ran the unchanged Rust whole-session fixture: **one native test, zero
skips, terminal Flutter exit 0**, and supervisor exit 0. Flutter reported
`+1: All tests passed!` after teardown. The fixture exercises physical input,
independent parameter and morph timelines, typed loads and retained checkpoints,
scheduled wall and trajectory work (including cancellation), and exact high-u64
reads after session close.

The tested commit was `f12f43b058c8042b0328738faaa7a3b1bb71493a`, the frozen base
of this receipt-only change. The fixture, launcher and baseline inputs match the
[#388 Linux rerun](RUST-M2-LINUX-SESSION.md#2026-12-06--stage-a-linux-rerun-issue-388)
byte for byte. No fixture repair was needed. This is **Android container/native
FFI proof only**: Rust reported `rendering=false`. It does not enable product
routing or qualify physical hardware, GPU rendering, timing, browser, production,
or full M2.

## Target, command and cleanup

The [standing designation](../engineering/testing/waydroid-headless.md#standing-owner-designation-use-this-waydroid-target)
covered this app-test cycle. No other open Orbi run or active test process was
using the target. `kit-waydroid.service` remained active; the session and
container reported `RUNNING`. `waydroid status` supplied the current IP, and
`waydroid adb connect` connected `192.168.240.112:5555`. Both `ANDROID_DEVICE`
and `ANDROID_DISPOSABLE_DEVICE` matched that serial. ADB returned `device`, native model `WayDroid x86_64 Device`,
and `sys.boot_completed=1`.

The command used pinned Flutter **3.47.9** / Dart **3.13.7**, Rust/Cargo **1.95.0**,
offline locked Pub resolution, mode-`0700` private scratch, and a 1260-second
supervisor. All 100 IPv4 loopback ports in `29400..29499` were bound simultaneously
and released for the run. DDS was set to 29400. The
[private SDK-view forwarding method](RUST-M2-WAYDROID-STATE.md#execution-and-owned-cleanup)
invoked the existing host helper in place and mapped `127.0.0.1:29401` to guest
`tcp:34201`. The receipt records the helper's path relative to the Git common
directory and its SHA-256.

```sh
: "${AUTOWORK_PORT_BASE:?real current allocation required}" "${TMPDIR:?private scratch required}"
RUSTC="$AUTOWORK_CACHE/rustup-1.95.0/toolchains/1.95.0-x86_64-unknown-linux-gnu/bin/rustc" \
  /usr/bin/python3 scripts/migration/run_state_session_smoke.py --session -- \
  timeout --kill-after=10s 1200 flutter test --no-pub --no-uninstall \
  integration_test/migration/rust_state_whole_session_smoke_test.dart \
  -d "$ANDROID_DEVICE" --dart-define=RUST_CORE=true --reporter expanded \
  --dds-port="$AUTOWORK_PORT_BASE"
```

The first private SDK view linked directly to the mode-`0600` helper. Waydroid
status, the normal ADB helper, get-state, model and boot checks passed, but
Flutter exited 1 with `No supported devices found with name or id matching
'192.168.240.112:5555'`. Invoking the private `platform-tools/adb` returned
`Permission denied`. The repair was a task-private SDK entry point that invokes
`/usr/bin/python3` on the existing helper in place. `flutter devices` then listed
the exact Android x64 target before the command was retried. Neither the helper,
shared SDK nor device transport was changed. If ADB readiness itself fails,
stop before installation and repeat only the normal `waydroid adb connect` and
[explicit serial checks](../engineering/testing/waydroid-headless.md#3-rediscover-the-serial-and-verify-actual-readiness).

On the passing run, the first install got `INSTALL_FAILED_VERSION_DOWNGRADE`
(38 versus 1343). Flutter replaced the previous app through its normal
uninstall/reinstall retry on this designated target; no other package was
removed. At exit the fixture completed teardown, the tested app was force-stopped,
no app PID or owned host test processes remained, and both reserved host ports
were clear. Only the recorded `tcp:29401` forward was removed; all eight
pre-existing forwards remained. The tested APK stays installed under
`--no-uninstall`.

## Receipt

- [Terminal output and exit](../qa/rust-m2-session/waydroid/flutter-terminal.txt)
  shows the actual install retry, native test, in-process mapped library digest,
  teardown, and terminal success.
- [Source inventory](../qa/rust-m2-session/waydroid/sources.sha256) records 1,307
  tracked paths matched to the tested Git tree before launch and after exit.
  It includes the generated bridge source and the Android build configuration.
  Run `sha256sum --check docs/qa/rust-m2-session/waydroid/sources.sha256` from
  the checkout root. To catch added or removed files, also compare the inventory
  paths to `git ls-files` for `lib/`, `rust/`, `packages/`, `integration_test/`,
  `migration/baseline/`, `scripts/migration/`, `android/`, `assets/`, `shaders/`,
  `test/shaders/`, `pubspec.yaml`, `pubspec.lock`, `flutter_rust_bridge.yaml`,
  `l10n.yaml`, `fdroid/flutter.version`, and `THIRD_PARTY_NOTICES.md`.
- [Run and artifact readback](../qa/rust-m2-session/waydroid/run.json) binds the
  command and readiness to the same commit. The launcher used **14,224 bytes**;
  the observed Android Gradle `-Pdart-defines` aggregate used **14,649 of 32,768
  bytes**, including Flutter-added defines. All four compressed projections
  decoded byte-for-byte to the launcher inputs. The installed `base.apk` hash
  matched the built APK, and the packaged x86_64 SO matched the file hashed by
  the fixture from its own `/proc/self/maps`. The receipt also records guest
  graphics backend strings and owned cleanup.
- [Private evidence hashes](../qa/rust-m2-session/waydroid/private-logs.sha256)
  are relative to the run's excluded `.orbi/` directory. Full logs, unredacted
  build arguments and binaries are not part of this change.

Launcher pytest: **14 passed**. Focused Flutter analysis: **no issues**.
Session adapter and engine tests: **12 passed**. `pubspec.lock` and
`rust/Cargo.lock` were unchanged.

The full common offline gate passed all eight stages (Flutter: 4,615 passed,
9 existing skips; Python: 804 passed, 1 existing skip, 232 subtests passed;
Bats: 39 passed). Both lockfiles were unchanged. The earlier, interrupted
invocation is not counted: the physical-event oracle rejected ambient `/tmp`
with `Select a private TMPDIR (mode 0700)`. The passing invocation used private
mode-`0700` scratch outside the checkout.
