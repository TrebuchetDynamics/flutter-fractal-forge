#!/usr/bin/env bash
# Build the F-Droid reference APKs exactly the way the fdroiddata recipe does,
# then sign them with the upload key so F-Droid can verify its own build.
#
# F-Droid compares its unsigned build with these references after copying our
# signature onto it. libapp.so embeds the absolute build path, so each ABI is
# built from a fresh clone at the recipe's path, /tmp/fractal-forge-reproducible,
# with the recipe's rm list, the .pub-cache scandelete and FDROID_BUILD=1.
#
# Usage: scripts/build-fdroid-references.sh --version=X.Y.Z --build-number=N \
#          --commit=SHA --output-dir=DIR [--abis=armeabi-v7a,arm64-v8a,x86_64] [--unsigned-only]
# Outputs: DIR/fractal-forge-fdroid-vX-<abi>-unsigned.apk and, unless
#          --unsigned-only, DIR/fractal-forge-android-<abi>-vX.apk (signed reference).
# Needs: the Flutter SDK pinned in fdroid/flutter.version as FLUTTER_ROOT,
#        android/key.properties (or ANDROID_KEY_PROPERTIES_FILE), apksigner,
#        and apksigcopier (APKSIGCOPIER or PATH; `pipx install apksigcopier`).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPRO_ROOT=/tmp/fractal-forge-reproducible   # must equal the recipe's $repo
ABIS="armeabi-v7a,arm64-v8a,x86_64"
SIGN=1
for arg in "$@"; do
  case "$arg" in
    --version=*) VERSION="${arg#*=}" ;;
    --build-number=*) BUILD_NUMBER="${arg#*=}" ;;
    --commit=*) COMMIT="${arg#*=}" ;;
    --output-dir=*) OUTPUT_DIR="${arg#*=}" ;;
    --abis=*) ABIS="${arg#*=}" ;;
    --unsigned-only) SIGN=0 ;;
    *) echo "[fdroid-refs] unknown argument: $arg" >&2; exit 2 ;;
  esac
done
die() { echo "[fdroid-refs] ERROR: $*" >&2; exit 1; }
[[ "${VERSION:-}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "--version=X.Y.Z is required"
[[ "${BUILD_NUMBER:-}" =~ ^[1-9][0-9]*$ ]] || die "--build-number=N is required"
[[ "${COMMIT:-}" =~ ^[0-9a-f]{40}$ ]] || die "--commit must be a full SHA"
[[ -n "${OUTPUT_DIR:-}" ]] || die "--output-dir is required"
mkdir -p "$OUTPUT_DIR"; OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"

FLUTTER="${FLUTTER_ROOT:-}/bin/flutter"
[[ -x "$FLUTTER" ]] || die "set FLUTTER_ROOT to the pinned Flutter SDK"
pinned="$(git -C "$ROOT" show "$COMMIT:fdroid/flutter.version" | tr -d '[:space:]')"
actual="$("$FLUTTER" --version --machine 2>/dev/null | python3 -c 'import json,sys;print(json.load(sys.stdin)["frameworkVersion"])')"
[[ "$pinned" == "$actual" ]] || die "Flutter $actual does not match the pinned $pinned"

target_platform() {
  case "$1" in
    armeabi-v7a) echo android-arm ;; arm64-v8a) echo android-arm64 ;; x86_64) echo android-x64 ;;
    *) die "unknown ABI $1" ;;
  esac
}

# The rm list comes from the template that renders the recipe being submitted
# (this checkout), not from the release commit's copy of it.
recipe="$(sed -n '/^    rm:$/,/^    prebuild:$/p' "$ROOT/scripts/build-fdroid.sh" | sed -n 's/^      - \([^ ]*\)$/\1/p' | sort -u)"
[[ -n "$recipe" ]] || die "could not read the recipe rm list"
mapfile -t RM_PATHS <<<"$recipe"

exec 9>"$REPRO_ROOT.lock"
flock -n 9 || die "another build is using $REPRO_ROOT"

IFS=, read -r -a abi_list <<<"$ABIS"
for abi in "${abi_list[@]}"; do
  platform="$(target_platform "$abi")"
  echo "[fdroid-refs] $abi: fresh clone at $REPRO_ROOT ($COMMIT)"
  rm -rf "$REPRO_ROOT"
  git clone --quiet --no-checkout "$ROOT" "$REPRO_ROOT"
  git -C "$REPRO_ROOT" checkout --quiet --detach "$COMMIT"
  (
    cd "$REPRO_ROOT"
    rm -rf -- "${RM_PATHS[@]}"
    export PUB_CACHE="$REPRO_ROOT/.pub-cache" TAR_OPTIONS=--no-same-owner
    "$FLUTTER" config --no-analytics >/dev/null
    "$FLUTTER" pub get --enforce-lockfile >/dev/null
    rm -rf .pub-cache                       # recipe scandelete, applied before the build step
    FDROID_BUILD=1 "$FLUTTER" build apk --release --split-per-abi --target-platform="$platform" \
      --build-name="$VERSION" --build-number="$BUILD_NUMBER" >/dev/null
  )
  unsigned="$OUTPUT_DIR/fractal-forge-fdroid-v$VERSION-$abi-unsigned.apk"
  cp "$REPRO_ROOT/build/app/outputs/flutter-apk/app-$abi-release.apk" "$unsigned"
  echo "[fdroid-refs] $abi unsigned $(sha256sum "$unsigned" | cut -c1-64)"
done
rm -rf "$REPRO_ROOT"
[[ "$SIGN" == 1 ]] || exit 0

PROPS="${ANDROID_KEY_PROPERTIES_FILE:-$ROOT/android/key.properties}"
[[ -f "$PROPS" ]] || die "signing properties not found: $PROPS"
prop() { sed -n "s/^$1=//p" "$PROPS"; }
store="$(prop storeFile)"; [[ "$store" = /* ]] || store="$(dirname "$PROPS")/app/$store"
[[ -f "$store" ]] || store="$(dirname "$PROPS")/$(prop storeFile)"
[[ -f "$store" ]] || die "keystore not found for $(prop keyAlias)"
# The Debian /usr/bin/apksigner predates --alignment-preserved; prefer the newest build-tools copy.
SIGNER="${APKSIGNER:-$(ls -d "${ANDROID_HOME:-/nonexistent}"/build-tools/*/apksigner \
  "${ANDROID_SDK_ROOT:-/nonexistent}"/build-tools/*/apksigner /usr/lib/android-sdk/build-tools/*/apksigner \
  "$HOME"/Android/Sdk/build-tools/*/apksigner 2>/dev/null | sort -V | tail -1 || true)}"
[[ -x "$SIGNER" ]] || SIGNER="$(command -v apksigner || true)"
"$SIGNER" sign --help 2>&1 | grep -- --alignment-preserved >/dev/null ||
  die "apksigner at ${SIGNER:-?} lacks --alignment-preserved; set APKSIGNER to build-tools 34+"
COPIER="${APKSIGCOPIER:-$(command -v apksigcopier || true)}"
[[ -x "$COPIER" ]] || die "apksigcopier not found (pipx install apksigcopier, or set APKSIGCOPIER)"
expected_cert="$(sed -n 's/^SIGNING_CERT_SHA256="\([0-9a-f]\{64\}\)"$/\1/p' "$ROOT/scripts/build-fdroid.sh")"
[[ -n "$expected_cert" ]] || die "could not read SIGNING_CERT_SHA256 from the recipe template"
export KS_PASS="$(prop storePassword)" KEY_PASS="$(prop keyPassword)"
for abi in "${abi_list[@]}"; do
  unsigned="$OUTPUT_DIR/fractal-forge-fdroid-v$VERSION-$abi-unsigned.apk"
  signed="$OUTPUT_DIR/fractal-forge-android-$abi-v$VERSION.apk"
  "$SIGNER" sign --ks "$store" --ks-key-alias "$(prop keyAlias)" --ks-pass env:KS_PASS --key-pass env:KEY_PASS \
    --v1-signing-enabled false --v2-signing-enabled true --v3-signing-enabled false --v4-signing-enabled false \
    --alignment-preserved true --out "$signed" "$unsigned"
  cert="$("$SIGNER" verify --print-certs "$signed" | sed -n 's/.*certificate SHA-256 digest: //p' | head -1)"
  [[ "$cert" == "$expected_cert" ]] || die "$abi signed with $cert, recipe allows $expected_cert"
  "$COPIER" compare "$signed" --unsigned "$unsigned" || die "$abi: signature does not copy onto the unsigned build"
  echo "[fdroid-refs] $abi reference $(sha256sum "$signed" | cut -c1-64) (signature copies cleanly)"
done
