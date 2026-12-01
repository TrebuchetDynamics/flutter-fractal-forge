#!/usr/bin/env bash
# Release the next patch everywhere: ./release.sh [--dry-run] [--version X.Y.Z] [--notes-file F]
#   no arguments  scripts/release_next.py (plan, prep PR, prepare lanes, publish)
#   --best-effort scripts/release_platform_lanes.py (one prepare or publish phase)
#   --gitlab-ci   scripts/gitlab_release.py (GitLab CI dispatch; needs CI runners)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
for argument in "$@"; do
  case "$argument" in
    --best-effort) exec python3 scripts/release_platform_lanes.py "$@" ;;
    --gitlab-ci)
      args=()
      for a in "$@"; do [[ "$a" == --gitlab-ci ]] || args+=("$a"); done
      exec python3 scripts/gitlab_release.py "${args[@]}" ;;
  esac
done
exec python3 scripts/release_next.py "$@"
