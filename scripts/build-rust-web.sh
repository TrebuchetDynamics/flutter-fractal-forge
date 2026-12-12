#!/usr/bin/env bash
# FRB 2.13.0's threaded build-web pipeline, with a locked offline Cargo build.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root/rust"
version="$(awk -F '"' '/^channel = / {print $2}' rust-toolchain.toml)"
target=wasm32-unknown-unknown
bindgen_version=0.2.130 # Must match wasm-bindgen in Cargo.lock.

die() { echo "[rust-web] $*" >&2; exit 1; }
if [[ $# -gt 1 || ( $# -eq 1 && "${1:-}" != --check ) ]]; then
  die 'Usage: scripts/build-rust-web.sh [--check]'
fi
[[ "$(timeout 10 wasm-bindgen --version 2>/dev/null)" == "wasm-bindgen $bindgen_version" ]] ||
  die "Put wasm-bindgen $bindgen_version on PATH (cargo +$version install wasm-bindgen-cli --version $bindgen_version --locked)."
sysroot="$(timeout 15 rustup run "$version" rustc --print sysroot)" ||
  die "Install Rust $version; see CONTRIBUTING.md#building-the-web-bridge."
[[ -d "$sysroot/lib/rustlib/$target/lib" && -f "$sysroot/lib/rustlib/src/rust/library/Cargo.lock" ]] ||
  die "Install the $target target and rust-src for Rust $version; see CONTRIBUTING.md#building-the-web-bridge."

# These flags match FRB's build-web defaults. Shared memory requires rebuilding
# std with atomics. Scope the unstable Cargo build-std switch to this invocation
# so the web build still uses the exact Rust toolchain pinned by the workspace.
flags=(
  '-Ctarget-feature=+atomics,+bulk-memory,+mutable-globals'
  '-Clink-args=--shared-memory' '-Clink-args=--max-memory=1073741824'
  '-Clink-args=--import-memory' '-Clink-args=--export=__heap_base'
  '-Clink-args=--export=__wasm_init_tls' '-Clink-args=--export=__tls_size'
  '-Clink-args=--export=__tls_align' '-Clink-args=--export=__tls_base'
  "--remap-path-prefix=$root=." "--remap-path-prefix=$sysroot=/rust"
  "--remap-path-prefix=${CARGO_HOME:-$HOME/.cargo}=/cargo"
)
target_dir="$root/build/rust-web"
encoded="$(printf '%s\x1f' "${flags[@]}")"
CARGO_ENCODED_RUSTFLAGS="${encoded%$'\x1f'}" RUSTC_BOOTSTRAP=1 CARGO_PROFILE_RELEASE_PANIC=abort \
  timeout --kill-after=10 600 rustup run "$version" cargo build --locked --offline --release \
    --package fractal-bridge --target "$target" --target-dir "$target_dir" -Z build-std=std,panic_abort ||
  die 'Cargo build failed; for missing crates, run the locked fetches in CONTRIBUTING.md#building-the-web-bridge.'

pkg="$(mktemp -d "$target_dir/pkg.XXXXXX")"
trap 'rm -rf "$pkg"' EXIT
timeout 60 wasm-bindgen "$target_dir/$target/release/fractal_bridge.wasm" \
  --target no-modules --no-typescript --remove-name-section --remove-producers-section --out-dir "$pkg"
{
  echo '// Third-party: wasm-bindgen-cli, see THIRD_PARTY_NOTICES.md.'
  cat "$pkg/fractal_bridge.js"
} > "$pkg/bundled.js"
if [[ "${1:-}" == --check ]]; then
  if ! cmp -s "$pkg/bundled.js" "$root/web/pkg/fractal_bridge.js" ||
     ! cmp -s "$pkg/fractal_bridge_bg.wasm" "$root/web/pkg/fractal_bridge_bg.wasm"; then
    die 'Checked-in bridge differs from the build. Run scripts/build-rust-web.sh and commit the refreshed JS and WASM.'
  fi
else
  mkdir -p "$root/web/pkg"
  cp "$pkg/bundled.js" "$root/web/pkg/fractal_bridge.js"
  cp "$pkg/fractal_bridge_bg.wasm" "$root/web/pkg/"
fi
