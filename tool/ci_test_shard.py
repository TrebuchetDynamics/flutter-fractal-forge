#!/usr/bin/env python3
"""Print the test files for one CI shard, one path per line.

Shards split by whole file: some test files share state between their test
cases (setUpAll, tearDownAll, singletons), so a file must run complete in one
process. Files with a known cost are placed first, longest first, each on the
least loaded shard; every other file counts as DEFAULT_SECONDS.

Usage: python3 tool/ci_test_shard.py TOTAL INDEX
"""

from pathlib import Path
import sys

# Serial seconds measured locally on 2026-12-05 (flutter test, concurrency 1).
# Approximate is fine: these only balance the shards.
KNOWN_SECONDS = {
    "test/migration/catalog_addition_test.dart": 876,
    "test/migration/baseline_contracts_test.dart": 590,
    "test/migration/baseline_source_reconciliation_test.dart": 524,
    "test/migration/visual_presentation_evolution_test.dart": 352,
    "test/migration/reference_render_test.dart": 290,
    "test/migration/state_replay_test.dart": 200,
    "test/migration/param_interpolation_oracle_test.dart": 168,
    "test/migration/reference_source_transition_test.dart": 157,
    "test/migration/physical_events_oracle_test.dart": 120,
    "test/migration/viewer_export_source_transition_test.dart": 45,
}
DEFAULT_SECONDS = 2


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    total, index = int(sys.argv[1]), int(sys.argv[2])
    if not 0 <= index < total:
        raise SystemExit("INDEX must be in [0, TOTAL)")
    files = sorted(str(p) for p in Path("test").rglob("*_test.dart"))
    if not files:
        raise SystemExit("no test files found; run from the repository root")
    cost = {f: KNOWN_SECONDS.get(f, DEFAULT_SECONDS) for f in files}
    loads = [0] * total
    shards = [[] for _ in range(total)]
    # Longest first, then path, so the split is deterministic.
    for f in sorted(files, key=lambda f: (-cost[f], f)):
        target = loads.index(min(loads))
        shards[target].append(f)
        loads[target] += cost[f]
    print("\n".join(sorted(shards[index])))


if __name__ == "__main__":
    main()
