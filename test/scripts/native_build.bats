#!/usr/bin/env bats

@test "Windows packaging replaces the old archive and provenance" {
  mkdir -p "$BATS_TEST_TMPDIR/project"
  cd "$BATS_TEST_TMPDIR/project"
  mkdir -p scripts/ci fdroid .ci-flutter/bin bin build/windows/x64/runner/Release release-artifacts
  cp "$BATS_TEST_DIRNAME/../../scripts/ci/native-build.sh" scripts/ci/
  printf 'test-version\n' > fdroid/flutter.version
  touch build/windows/x64/runner/Release/fractal_forge.exe

  cat > .ci-flutter/bin/flutter <<'EOF_FLUTTER'
#!/usr/bin/env bash
if [[ "$*" == '--version --machine' ]]; then
  printf '{"frameworkVersion": "test-version"}\n'
fi
exit 0
EOF_FLUTTER

  cat > bin/git <<'EOF_GIT'
#!/usr/bin/env bash
[[ "$*" == 'rev-parse HEAD' ]] || exit 1
printf '%s\n' 0123456789abcdef0123456789abcdef01234567
EOF_GIT

  cat > bin/7z <<'EOF_7Z'
#!/usr/bin/env bash
if [[ -e "$3" ]]; then
  printf 'Refusing to update stale archive: %s\n' "$3" >&2
  exit 42
fi
if [[ -e "$3.provenance" ]]; then
  printf 'Stale provenance was not removed: %s.provenance\n' "$3" >&2
  exit 43
fi
printf 'fresh' > "$3"
EOF_7Z
  chmod +x .ci-flutter/bin/flutter bin/git bin/7z

  export PATH="$PWD/bin:$PATH"
  export RELEASE_LOCAL_STAGE=1 RELEASE_COMMIT=0123456789abcdef0123456789abcdef01234567
  export RELEASE_VERSION=1.2.3 RELEASE_BUILD_NUMBER=3 RELEASE_ARTIFACT_DIR=release-artifacts
  archive="$RELEASE_ARTIFACT_DIR/fractal-forge-windows-x64.zip"
  printf 'stale' > "$archive"
  printf 'stale provenance\n' > "$archive.provenance"

  run timeout 10 bash scripts/ci/native-build.sh windows

  [ "$status" -eq 0 ] || { printf 'Packaging exited %s: %s\n' "$status" "$output"; return 1; }
  [ "$(cat "$archive")" = fresh ]
  checksum="$(sha256sum "$archive")"
  [ "$(cat "$archive.provenance")" = "$(printf 'version=1.2.3\nbuild_number=3\ncommit=%s\nsha256=%s\n' \
    "$RELEASE_COMMIT" "${checksum%% *}")" ]
}
