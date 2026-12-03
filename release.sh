#!/usr/bin/env bash
# Release the next patch everywhere: ./release.sh [--dry-run] [--version X.Y.Z] [--notes-file F]
#   no arguments  scripts/release_next.py (plan, prep PR, prepare lanes, publish)
#   --best-effort scripts/release_platform_lanes.py (one prepare or publish phase)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
for argument in "$@"; do
  case "$argument" in
    --best-effort) exec python3 scripts/release_platform_lanes.py "$@" ;;
  esac
done
exec python3 scripts/release_next.py "$@"
