#!/usr/bin/env bats

setup() {
  REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  OUTPUT_DIR="$BATS_TEST_TMPDIR/fdroid-output"
  COMMIT="$(git -C "$REPO_ROOT" rev-parse HEAD)"
  RELEASE_VERSION="$(sed -n 's/^versionName=//p' "$REPO_ROOT/fdroid/version.properties")"
  RELEASE_BUILD_NUMBER="$(sed -n 's/^versionCode=//p' "$REPO_ROOT/fdroid/version.properties")"
  BUILT_APK="$REPO_ROOT/build/app/outputs/flutter-apk/app-release.apk"
  if [[ -f "$BUILT_APK" ]]; then
    cp "$BUILT_APK" "$BATS_TEST_TMPDIR/original-app-release.apk"
  fi
  for abi in armeabi-v7a arm64-v8a x86_64; do
    split_apk="$REPO_ROOT/build/app/outputs/flutter-apk/app-$abi-release.apk"
    if [[ -f "$split_apk" ]]; then
      cp "$split_apk" "$BATS_TEST_TMPDIR/original-app-$abi-release.apk"
    fi
  done
}

teardown() {
  if [[ -f "$BATS_TEST_TMPDIR/original-app-release.apk" ]]; then
    mkdir -p "$(dirname "$BUILT_APK")"
    cp "$BATS_TEST_TMPDIR/original-app-release.apk" "$BUILT_APK"
  else
    rm -f "$BUILT_APK"
  fi
  for abi in armeabi-v7a arm64-v8a x86_64; do
    split_apk="$REPO_ROOT/build/app/outputs/flutter-apk/app-$abi-release.apk"
    original="$BATS_TEST_TMPDIR/original-app-$abi-release.apk"
    if [[ -f "$original" ]]; then
      mkdir -p "$(dirname "$split_apk")"
      cp "$original" "$split_apk"
    else
      rm -f "$split_apk"
    fi
  done
}

@test "metadata-only mode produces an official fdroiddata recipe bound to the release commit" {
  run "$REPO_ROOT/scripts/build-fdroid.sh" \
    --metadata-only \
    --version="$RELEASE_VERSION" \
    --build-number="$RELEASE_BUILD_NUMBER" \
    --commit="$COMMIT" \
    --output-dir="$OUTPUT_DIR"

  [ "$status" -eq 0 ]
  metadata="$OUTPUT_DIR/fdroiddata/metadata/com.trebuchetdynamics.fractal.forge.yml"
  [ -f "$metadata" ]
  grep -Fq 'RepoType: git' "$metadata"
  grep -Fxq 'Repo: https://github.com/TrebuchetDynamics/fractal-forge.git' "$metadata"
  grep -Fxq 'SourceCode: https://github.com/TrebuchetDynamics/fractal-forge' "$metadata"
  grep -Fxq 'IssueTracker: https://github.com/TrebuchetDynamics/fractal-forge/issues' "$metadata"
  grep -Fq 'https://github.com/TrebuchetDynamics/fractal-forge/blob/HEAD/CHANGELOG.md' "$metadata"
  # fdroiddata CI's rewritemeta (ruamel.yaml 0.18.10) keeps a trailing space
  # before a wrapped long value; without it the rewritemeta job fails.
  grep -Fxq 'Changelog: ' "$metadata"
  [ "$(grep -Fxc '    binary: ' "$metadata")" -eq 3 ]
  ! grep -Exq '(Changelog|    binary):' "$metadata"
  ! grep -Fq 'gitlab.com/TrebuchetDynamics/flutter-fractal-forge' "$metadata"
  [ "$(grep -Fc "versionName: $RELEASE_VERSION" "$metadata")" -eq 3 ]
  grep -Fq "versionCode: ${RELEASE_BUILD_NUMBER}1" "$metadata"
  grep -Fq "versionCode: ${RELEASE_BUILD_NUMBER}2" "$metadata"
  grep -Fq "versionCode: ${RELEASE_BUILD_NUMBER}3" "$metadata"
  grep -Fq "commit: $COMMIT" "$metadata"
  grep -Fq 'flutter@stable' "$metadata"
  grep -Fq 'flutterVersion=$(cat fdroid/flutter.version)' "$metadata"
  grep -Fq 'git -C $$flutter$$ checkout -f $flutterVersion' "$metadata"
  grep -Fq 'ndk: r28c' "$metadata"
  timeout 15 python3 - "$metadata" "$REPO_ROOT/rust/rust-toolchain.toml" <<'PY'
import sys
import tomllib
from pathlib import Path

from ruamel.yaml import YAML

recipe = YAML(typ='safe').load(Path(sys.argv[1]).read_text())
version = tomllib.loads(Path(sys.argv[2]).read_text())["toolchain"]["channel"]
for build in recipe['Builds']:
    assert 'timeout 600 apt-get install -y rustup' in build['sudo']
    install = next(line for line in build['prebuild'] if 'rustup toolchain install ' in line)
    assert f'install {version} ' in install
    assert all(target in install for target in (
        'armv7-linux-androideabi', 'aarch64-linux-android', 'x86_64-linux-android',
    ))
    assert '(cd rust && timeout 600 cargo fetch --locked)' in build['prebuild']
    cache = 'export CARGO_HOME="$(pwd)/.cargo-cache"'
    assert cache in build['prebuild'] and cache in build['build']
    assert '.cargo-cache' in build['scandelete']
PY
  grep -Fq 'AllowedAPKSigningKeys: 8d5f69b91dd44476ceaad141f1fa9f6abeccdfa20cd3f7bcdfe709df623878fd' "$metadata"
  grep -Fq 'fractal-forge-android-armeabi-v7a-v%v.apk' "$metadata"
  grep -Fq 'fractal-forge-android-arm64-v8a-v%v.apk' "$metadata"
  grep -Fq 'fractal-forge-android-x86_64-v%v.apk' "$metadata"
  grep -Fq "CurrentVersionCode: ${RELEASE_BUILD_NUMBER}3" "$metadata"
  grep -Fq -- "- '%c * 10 + 3'" "$metadata"
  grep -Fq 'UpdateCheckMode: Tags' "$metadata"
  grep -Fq -- '--build-name=$$VERSION$$' "$metadata"
  grep -Fq -- '--build-number=$(( $$VERCODE$$ / 10 ))' "$metadata"
  ! grep -Fq 'SOURCE_DATE_EPOCH' "$metadata"
  ! grep -Fq 'timeout: 3600' "$metadata"
  ! grep -Fq 'version_name=' "$metadata"
  ! grep -Fq 'version_code=' "$metadata"
  grep -Fq 'export PUB_CACHE="$(pwd)/.pub-cache"' "$metadata"
  tar_option_line="$(grep -F 'export TAR_OPTIONS=' "$metadata" | head -n1)"
  [ -n "$tar_option_line" ]
  run env -u TAR_OPTIONS bash -c "${tar_option_line#*- }; printf '%s' \"\$TAR_OPTIONS\""
  [ "$status" -eq 0 ]
  [ "$output" = '--no-same-owner' ]
  source_fixture="$BATS_TEST_TMPDIR/source-fixture"
  mkdir -p "$source_fixture/docs/qa/export-journey/evidence" "$source_fixture/lib"
  printf 'retained upstream diagnostic archive' > "$source_fixture/docs/qa/export-journey/evidence/driver.log.gz"
  printf 'runtime source' > "$source_fixture/lib/main.dart"
  printf 'Apache-2.0' > "$source_fixture/LICENSE"
  rm_paths="$(awk '/^    rm:$/ { active=1; next } active && /^      - / { sub(/^      - /, ""); print; next } active { exit }' "$metadata")"
  while IFS= read -r relative; do
    case "$relative" in /*|*..*) return 1 ;; esac
    rm -rf -- "$source_fixture/$relative"
  done <<< "$rm_paths"
  [ ! -e "$source_fixture/docs/qa/export-journey/evidence/driver.log.gz" ]
  [ -f "$source_fixture/lib/main.dart" ]
  [ -f "$source_fixture/LICENSE" ]
  ! grep -Fq 'PUB_CACHE=\"' "$metadata"
  ! grep -Fq -- "--build-name=$RELEASE_VERSION" "$metadata"
  ! grep -Fq -- '- node_modules' "$metadata"
  ! grep -Fq -- '- opensource' "$metadata"
  archive="$OUTPUT_DIR/fractal-forge-fdroiddata-v$RELEASE_VERSION.tar.gz"
  [ -f "$archive" ]
  ! grep -Fq "$OUTPUT_DIR/" "$archive.sha256"
}

@test "release changelog has identical copies for each F-Droid ABI version code" {
  changelogs="$REPO_ROOT/fastlane/metadata/android/en-US/changelogs"
  for abi_code in 1 2 3; do
    cmp "$changelogs/$RELEASE_BUILD_NUMBER.txt" "$changelogs/$RELEASE_BUILD_NUMBER$abi_code.txt"
  done
}

@test "pipeline rejects a release identity absent from the tracked F-Droid marker" {
  run "$REPO_ROOT/scripts/build-fdroid.sh" \
    --metadata-only \
    --version=1.1.99 \
    --build-number=96 \
    --commit="$COMMIT" \
    --output-dir="$OUTPUT_DIR"

  [ "$status" -ne 0 ]
  [[ "$output" == *"fdroid/version.properties does not match 1.1.99+96"* ]]
}

@test "F-Droid APK verifier rejects an upstream-signed package" {
  tools="$BATS_TEST_TMPDIR/tools"
  mkdir -p "$tools"
  cat >"$tools/aapt" <<'SH'
#!/usr/bin/env bash
echo "package: name='com.trebuchetdynamics.fractal.forge' versionCode='93' versionName='1.1.93'"
SH
  cat >"$tools/apksigner" <<'SH'
#!/usr/bin/env bash
exit 0
SH
  cat >"$tools/unzip" <<'SH'
#!/usr/bin/env bash
printf '%s\n' lib/armeabi-v7a/libapp.so
SH
  chmod +x "$tools/aapt" "$tools/apksigner" "$tools/unzip"
  touch "$BATS_TEST_TMPDIR/app-release.apk"

  run env PATH="$tools:$PATH" "$REPO_ROOT/scripts/verify-fdroid-apk.sh" \
    "$BATS_TEST_TMPDIR/app-release.apk" 1.1.93 93 armeabi-v7a

  [ "$status" -ne 0 ]
  [[ "$output" == *"F-Droid APK must be unsigned"* ]]
}

@test "pipeline rejects a wrong Flutter version even when a later line mentions the pin" {
  flutter="$BATS_TEST_TMPDIR/flutter"
  export FDROID_FLUTTER_VERSION="$(cat "$REPO_ROOT/fdroid/flutter.version")"
  cat >"$flutter" <<'SH'
#!/usr/bin/env bash
[[ "$*" == "--version" ]] || exit 64
printf 'Flutter 0.0.0 • channel stable\nPinned SDK: Flutter %s\n' "$FDROID_FLUTTER_VERSION"
SH
  chmod +x "$flutter"

  run "$REPO_ROOT/scripts/build-fdroid.sh" \
    --flutter-bin="$flutter" \
    --version="$RELEASE_VERSION" \
    --build-number="$RELEASE_BUILD_NUMBER" \
    --commit="$COMMIT" \
    --output-dir="$OUTPUT_DIR"

  [ "$status" -eq 1 ]
  [[ "$output" == *"[fdroid] ERROR: official recipe requires Flutter $FDROID_FLUTTER_VERSION"* ]]
}

@test "full pipeline accepts verbose pinned Flutter and stages unsigned artifacts with provenance" {
  tools="$BATS_TEST_TMPDIR/build-tools"
  mkdir -p "$tools"
  # The build script enforces fdroid/flutter.version, so the fake tool must
  # report that same version. Pass it through the environment: `run env` drops
  # unexported bats locals.
  export FDROID_FLUTTER_VERSION="$(cat "$REPO_ROOT/fdroid/flutter.version")"
  cat >"$tools/flutter" <<'SH'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
  echo "Flutter $FDROID_FLUTTER_VERSION • channel stable"
  # Write 2,000 lines total and more than a pipe buffer can hold.
  printf 'Additional Flutter SDK version output: details about the framework, engine and tools (line %04d)\n' {2..2000}
  exit 0
fi
if [[ "${1:-}" == "pub" && "${2:-}" == "get" ]]; then
  exit 0
fi
if [[ "${1:-}" == "build" && "${2:-}" == "apk" ]]; then
  mkdir -p build/app/outputs/flutter-apk
  for abi in armeabi-v7a arm64-v8a x86_64; do
    printf 'deterministic unsigned %s apk fixture\n' "$abi" > "build/app/outputs/flutter-apk/app-$abi-release.apk"
  done
  exit 0
fi
exit 64
SH
  cat >"$tools/aapt" <<SH
#!/usr/bin/env bash
case "\$*" in
  *armeabi-v7a*) code="${RELEASE_BUILD_NUMBER}1" ;;
  *arm64-v8a*) code="${RELEASE_BUILD_NUMBER}2" ;;
  *x86_64*) code="${RELEASE_BUILD_NUMBER}3" ;;
  *) exit 64 ;;
esac
echo "package: name='com.trebuchetdynamics.fractal.forge' versionCode='\$code' versionName='$RELEASE_VERSION'"
SH
  cat >"$tools/apksigner" <<'SH'
#!/usr/bin/env bash
exit 1
SH
  cat >"$tools/unzip" <<'SH'
#!/usr/bin/env bash
case "$*" in
  *armeabi-v7a*) abi=armeabi-v7a ;;
  *arm64-v8a*) abi=arm64-v8a ;;
  *x86_64*) abi=x86_64 ;;
  *) exit 64 ;;
esac
printf 'lib/%s/libapp.so\n' "$abi"
SH
  chmod +x "$tools/flutter" "$tools/aapt" "$tools/apksigner" "$tools/unzip"

  run env PATH="$tools:$PATH" "$REPO_ROOT/scripts/build-fdroid.sh" \
    --flutter-bin="$tools/flutter" \
    --version="$RELEASE_VERSION" \
    --build-number="$RELEASE_BUILD_NUMBER" \
    --commit="$COMMIT" \
    --output-dir="$OUTPUT_DIR"

  [ "$status" -eq 0 ]
  for abi in armeabi-v7a arm64-v8a x86_64; do
    apk="$OUTPUT_DIR/fractal-forge-fdroid-v$RELEASE_VERSION-$abi-unsigned.apk"
    [ -f "$apk" ]
    [ -f "$apk.provenance" ]
    ! grep -Fq "$OUTPUT_DIR/" "$apk.sha256"
    grep -Fq 'unsigned=true' "$apk.provenance"
    grep -Fq "abi=$abi" "$apk.provenance"
    grep -Fq "commit=$COMMIT" "$apk.provenance"
  done
}

@test "Gradle assigns monotonic version codes to ABI split outputs" {
  gradle="$REPO_ROOT/android/app/build.gradle.kts"
  grep -Fq 'import com.android.build.gradle.internal.api.ApkVariantOutputImpl' "$gradle"
  grep -Fq '"armeabi-v7a" to 1' "$gradle"
  grep -Fq '"arm64-v8a" to 2' "$gradle"
  grep -Fq '"x86_64" to 3' "$gradle"
  grep -Fq 'versionCodeOverride = variant.versionCode * 10 + abiVersionCode' "$gradle"
}

@test "release APK configuration removes F-Droid binary scanner blockers" {
  gradle="$REPO_ROOT/android/app/build.gradle.kts"
  proguard="$REPO_ROOT/android/app/proguard-rules.pro"
  grep -Fq 'includeInApk = false' "$gradle"
  grep -Fq 'includeInBundle = false' "$gradle"
  ! grep -Fqx -- '-keep class io.flutter.** { *; }' "$proguard"
}

@test "release orchestrator exposes an official F-Droid source-build stage" {
  run "$REPO_ROOT/scripts/release.sh" fdroid --dry-run

  [ "$status" -eq 0 ]
  [[ "$output" == *"fdroid: official catalog source-build readiness"* ]]
  [[ "$output" == *"DRY RUN: build unsigned reproducible ABI APKs"* ]]
  [[ "$output" != *"not implemented"* ]]
  grep -Fq -- '--split-per-abi' "$REPO_ROOT/scripts/release.sh"
  grep -Fq 'repro_root=/tmp/fractal-forge-reproducible' "$REPO_ROOT/scripts/release.sh"
}

@test "release scripts perform reproducible source builds and official scans" {
  [ "$(cat "$REPO_ROOT/fdroid/flutter.version")" = 3.47.9 ]
  grep -Fq 'scripts/build-fdroid.sh' "$REPO_ROOT/scripts/ci/build.sh"
  grep -Fq -- '--reproducible' "$REPO_ROOT/scripts/ci/build.sh"
  grep -Fq 'scanner --exit-code' "$REPO_ROOT/scripts/ci/fdroid-scan.sh"
  grep -Fq 'base_code * 10 + 3' "$REPO_ROOT/scripts/ci/fdroid-scan.sh"
  # Only nonpublishing checks are authorized on GitHub: the pull request
  # check and the isolated Rust check. Neither may read a secret.
  [ "$(ls -A "$REPO_ROOT/.github/workflows" | tr '\n' ' ')" = "flutter.yml rust.yml " ]
  ! grep -q 'secrets\.' "$REPO_ROOT"/.github/workflows/*.yml
  grep -Fq 'contents: read' "$REPO_ROOT/.github/workflows/flutter.yml"
}
