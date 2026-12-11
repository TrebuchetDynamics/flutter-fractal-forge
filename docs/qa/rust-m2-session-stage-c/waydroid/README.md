# Stage C whole-session fixture — Waydroid

[Issue #529](https://github.com/TrebuchetDynamics/fractal-forge/issues/529) · `run_id=7e5a4a4d` · tested commit `f953a093b245bdb99f7bd1f4af8e4c8c4a33df87`.

The [terminal receipt](flutter-terminal.txt) shows **one native test, zero skips,
and Flutter exit 0** on the designated headless Waydroid instance. It records
23 accepted Stage C steps whose module, camera and parameter values match the
[merged Linux run](../linux/README.md) (ignoring parameter map order). The four
families cover selection, raw drag and wheel, seeded randomization and reset;
Gaussian additionally exercises the handled Explore Left key, and Burning Ship
checks alias select and load. The fixture cites the [module semantics oracle](../../../../migration/oracles/module-semantics.json)
for the Session and alias scenarios and the [physical events oracle](../../../../migration/oracles/physical-events.json)
for raw input checkpoints.

## Run and cleanup

`kit-waydroid.service` remained the sole session owner. The existing ADB helper
and readiness checks found `192.168.240.112:5555` in state `device`, with model
`WayDroid x86_64 Device` and `sys.boot_completed=1`. `ANDROID_DEVICE` and
`ANDROID_DISPOSABLE_DEVICE` matched. No competing Waydroid test was found in the
open issue and local process checks. No service, container or key changes were
made. The [designated target procedure](../../../engineering/testing/waydroid-headless.md#working-android-test-sequence)
explains how to revalidate the instance rather than reuse this serial blindly.

With pinned Flutter 3.47.9/Dart 3.13.7, Rust 1.95.0 and offline locked Pub
resolution, the 1260-second supervisor ran the task's unchanged command:

```sh
: "${AUTOWORK_PORT_BASE:?real current allocation required}" "${TMPDIR:?private scratch required}"
RUSTC="$AUTOWORK_CACHE/rustup-1.95.0/toolchains/1.95.0-x86_64-unknown-linux-gnu/bin/rustc" \
  /usr/bin/python3 scripts/migration/run_state_session_smoke.py --session -- \
  timeout --kill-after=10s 1200 flutter test --no-pub --no-uninstall \
  integration_test/migration/rust_state_whole_session_smoke_test.dart \
  -d "$ANDROID_DEVICE" --dart-define=RUST_CORE=true --reporter expanded --dds-port="$AUTOWORK_PORT_BASE"
```

All 100 ports in `30600..30699` were bound together on IPv4 loopback and released
before launch. DDS was configured for the first port; the private SDK view called the
existing, hash-recorded helper in place to constrain the VM-service forward to
`30601`. The [run receipt](run.json) records terminal and supervisor exits, the
helper identity, the actual forward and its removal. All eight unrelated
forwards were preserved, and the owned app process, test process and listeners
were absent after cleanup. As requested by `--no-uninstall`, the verified APK
remains installed but stopped.

An earlier run also reached Flutter exit 0. Its supervisor correctly returned
nonzero when the private cleanup comparison counted a blank ADB output line as
a forward on only one side. The raw inventory showed all eight real forwards
survived. The recorded run repeated the same fixture and command with a fresh
port allocation and consistent blank-line handling in the private collector.

## Source and artifact binding

- [Source SHA-256 inventory](sources.sha256): tracked Android build files and
  shared execution inputs match the tested Git blobs and pre/post-run checkout.
  From the root, run `sha256sum --check docs/qa/rust-m2-session-stage-c/waydroid/sources.sha256`.
  The fixture hash also matches the [Linux receipt](../linux/run.json) and its
  tested Git blob. No fixture, launcher, runtime, oracle or lock was changed.
- The four actual Gradle/Flutter projections match Linux byte for byte. The
  launcher encoded **21,404 bytes**; Gradle and Flutter assemble each saw
  **21,829 bytes**, within the **32,768-byte** limit. The run receipt binds each
  original and projection, all 14 Session modules and the 13 alias records.
- The built and installed APK hashes match. The packaged x86_64 Rust SO hash
  matches the actual mapped file hashed by the native test. Rust reported
  `rendering=false`; the receipt includes Android EGL/Vulkan and GLES strings.
- [Private log hashes](private-logs.sha256) are relative to the excluded `.orbi/`
  directory. The terminal receipt omits the local part of the mapped SO path.

## Verification

Launcher pytest passed all 15 cases, focused analysis was clean, and the 12
adapter/engine tests passed. The common offline gate exited 0 with all eight
stages passing and both lockfiles unchanged. The gate used an external mode-0700
`TMPDIR`, as required by the physical-oracle export test.

This is functional Android container evidence only. It does not qualify a
physical device, GPU or timing, browser execution, production, or full M2.
