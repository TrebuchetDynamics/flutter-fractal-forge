#!/usr/bin/env bash
# Source this helper from a release script that supplies die.

ensure_bundletool() {
  local version=1.18.3
  local expected_sha256=a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29
  local jar="${BUNDLETOOL_JAR:-$HOME/.cache/fractal-forge/bundletool-all-${version}.jar}"
  local download="${jar}.download"
  if [[ ! -f "$jar" || "$(sha256sum "$jar" | awk '{ print $1 }')" != "$expected_sha256" ]]; then
    mkdir -p "$(dirname "$jar")"
    rm -f "$download"
    curl -fL "https://github.com/google/bundletool/releases/download/${version}/bundletool-all-${version}.jar" \
      -o "$download"
    [[ "$(sha256sum "$download" | awk '{ print $1 }')" == "$expected_sha256" ]] || {
      rm -f "$download"
      die "bundletool checksum verification failed"
    }
    mv "$download" "$jar"
  fi
  printf '%s\n' "$jar"
}
