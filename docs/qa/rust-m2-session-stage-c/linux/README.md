# Stage C whole-session fixture — Linux

[Issue #528](https://github.com/TrebuchetDynamics/fractal-forge/issues/528) · `run_id=b15c2afb` · tested commit `a2625e167d423b594412442de014a5868d903671`.

The [official wrapper receipt](run.json) records exit 0, protocol success, and
no remaining owned PIDs. The independent [terminal response](protocol-success.json)
is `{"allTestsPassed":true}`. The driver logged **one test body plus teardown
(`+2`), zero skips**, including 23 accepted Stage C steps through the native
bridge and `RustStateSessionAdapter`.

The pinned tools were Flutter **3.47.9**, Dart **3.13.7**, and Rust **1.95.0**.
The run bound all 100 IPv4 loopback ports in **`42000..42099`** simultaneously,
then released them for the wrapper's own check. Its only observed listener was
`127.0.0.1:42000`; `TMPDIR` was private, mode **`0700`**. The wrapper used
Xvfb with `LIBGL_ALWAYS_SOFTWARE=1`.

```sh
: "${AUTOWORK_PORT_BASE:?real current allocation required}" "${TMPDIR:?private scratch required}"
/usr/bin/python3 scripts/migration/run_state_session_smoke.py --session -- \
  timeout --kill-after=10s 660 bash scripts/run-native-integration.sh \
  integration_test/migration/rust_state_whole_session_smoke_test.dart \
  --timeout 600 --dart-define=RUST_CORE=true
```

Omitting `AUTOWORK_PORT_BASE` from the launcher/wrapper call (without the shell
precondition) returned exit 2: `AUTOWORK_PORT_BASE must reserve 100 non-privileged
ports within 1024..65535`. Follow the [reserved-port runbook](../../../engineering/runbook.md#owned-linux-runtime-with-reserved-ports)
to allocate a fresh range and export its first port; do not reuse the recorded
range as a reservation.

## Observed values

The [module oracle](../../../../migration/oracles/module-semantics.json) supplies
selection, randomization, reset and alias values. The [physical oracle](../../../../migration/oracles/physical-events.json)
supplies the raw drag, wheel and shared Explore key checkpoints; the module
oracle records orbit direction but does not contain raw events.

| Scenario | Selected observations from the smoke log |
| --- | --- |
| `mandelbulb/session` | Raw drag `rotY=-1.413716694115407`; seed 1 kept `fractalType=1` with `power=7.8`, `iterations=100`. Reset restored `zoom=1`, `rotX=0.3`, `rotY=-0.4`. |
| `quaternion_julia_3d/session` | Same drag gave `rotY=+1.413716694115407`; seed 1 gave `variant=2`, `power=2.4`. Reset restored `zoom=1`, zero rotation. |
| `gaussian_prime_lattice/session` | Explore (`mode=0`) handled Left, giving `panY=0.08`. Seed 1 gave `mode=0`, `scale=29`; reset restored `zoom=1`, `scale=30`. No Walk route was exercised. |
| `burning_ship/session` | Seed 1 gave `power=5.5`, `iterations=438`; reset restored `zoom=0.35`, `pan=(-0.5, 0)`. |
| `burning_ship/alias/burning_ship_power4` | Both select and load resolved to `burning_ship`, `power=4`. Select gave `panY=-0.06666666666666665`; load negated input `panY=0.375` to `-0.375`. |

The raw wheel in all four families gave `zoom=12.214027581601698` from `zoom=10`.

## Bindings and limits

- [Source SHA-256 inventory](sources.sha256): 1,205 tracked execution paths
  matched Git blobs at the tested commit and checkout bytes before and after
  launch. Check bytes with `sha256sum --check docs/qa/rust-m2-session-stage-c/linux/sources.sha256`
  from the root. For the path set, compare to `git ls-files` for `lib/`, `rust/`,
  `packages/`, `integration_test/migration/`, `migration/baseline/`, both oracles
  above, `scripts/migration/`, `linux/`, `test_driver/`, `assets/`, `shaders/`,
  `test/shaders/`, `pubspec.yaml`, `pubspec.lock`, `flutter_rust_bridge.yaml`,
  `l10n.yaml`, `scripts/run-native-integration.sh`, `fdroid/flutter.version`, and
  `THIRD_PARTY_NOTICES.md`. Execution-source drift requires a fresh run.
- [Decoded defines](defines.json): 14 Session modules and 13 alias records from
  the unchanged originals. Launcher aggregate **21,404/32,768 bytes**; actual
  CMake aggregate **21,829/32,768 bytes**, including driver/Flutter defines.
  All four actual projections decompressed byte-for-byte to the launcher inputs.
- [Mapped library and backend](backend.json): the mapped `libfractal_bridge.so`
  matched the bundle and Rust build output, SHA-256
  `da03fefd185cc14035cf3d23eedd8022db180bf79e8e3bf56d1c534c8f0d990c`.
  Same-display GLX reported Mesa 25.2.8, `llvmpipe (LLVM 20.1.2, 256 bits)`,
  `Accelerated: no`. Rust reported `rendering=false`.
- [Private log hashes](private-logs.sha256) are relative to the run's excluded
  `.orbi/` directory. The committed wrapper receipt normalizes the SDK path and
  replaces the long fixture define values with references to the decoded summary.

The launcher pytest passed all 15 cases, including the merged module-oracle
SHA-256 check. Focused analysis was clean and all 12 adapter/engine tests passed.
Linux and Android-x64 debug fixture builds and both Web debug flag builds passed.
The Web results are JavaScript compilation only; the existing FRB WASM dry-run
warning remains.

This qualifies diagnostic Linux Session transport only. It does not enable app
routing or qualify rendering, hardware, performance, browser/WASM, Android
execution, or full M2. No device operation was performed.
