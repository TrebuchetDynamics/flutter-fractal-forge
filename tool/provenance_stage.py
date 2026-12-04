#!/usr/bin/env python3
"""Check or append a source-only visual presentation stage from the repo root."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys


STAGE_DIR = Path("migration/oracles/visual-presentation")
TABLE = Path("test/migration/support/visual_presentation_evolution.dart")
TABLE_START = "const maintenanceStages = <MaintenanceStage>[\n"
SDK_PREFIXES = ("flutter/", "flutter-sdk/", "flutter-test/", "dart-sdk/")


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def canonical_json(value):
    return (json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode()


def read_terminal_stage():
    before_ids = set()
    after_ids = {}
    tasks = set()
    for path in STAGE_DIR.glob("*.json"):
        if not path.is_file():
            continue
        stage = json.loads(path.read_bytes())
        tasks.add(stage["task"].lower())
        # Compare complete bundles regardless of key order. Keep only their
        # fingerprints in memory; some stages contain large semantic deltas.
        for edge in ("before", "after"):
            bundle = {name: maps[edge] for name, maps in stage["binding_maps"].items()}
            key = sha256(json.dumps(bundle, sort_keys=True, separators=(",", ":")).encode())
            if edge == "before":
                before_ids.add(key)
            else:
                after_ids.setdefault(key, []).append(path)
    terminals = [path for key in after_ids.keys() - before_ids for path in after_ids[key]]
    if len(terminals) != 1:
        raise ValueError("expected one terminal visual presentation stage; check oracle adjacency")
    return json.loads(terminals[0].read_bytes()), tasks


def scan(before):
    hashes = {}
    changed = set()
    for bindings in before.values():
        for path, old_hash in bindings.items():
            if path.startswith(SDK_PREFIXES):
                continue
            if path not in hashes:
                try:
                    hashes[path] = sha256(Path(path).read_bytes())
                except (FileNotFoundError, NotADirectoryError, IsADirectoryError):
                    hashes[path] = None
            if hashes[path] != old_hash:
                changed.add(path)
    return hashes, changed


def warn_import_change(path, base):
    def import_lines(source):
        # Ignore comments like the closure collector. Compare whole directives,
        # including conditional imports that continue on another line.
        source = re.sub(rb"/\*[\s\S]*?\*/|//[^\n]*", b"", source)
        return re.findall(rb"""\bimport\s+['"][^'"]+['"][^;]*;""", source)

    detail = f"could not compare import lines with {base}"
    try:
        result = subprocess.run(
            ["git", "show", f"{base}:{path}"], capture_output=True, timeout=10,
        )
        if result.returncode == 0:
            if import_lines(result.stdout) == import_lines(Path(path).read_bytes()):
                return
            detail = f"import lines changed since {base}"
    except (OSError, subprocess.TimeoutExpired):
        pass  # The comparison is advisory; the path still has uncovered drift.
    print(f"warning: {path}: {detail}; flutter test test/migration decides "
          "whether the bindings are valid", file=sys.stderr)


def dart_string(value):
    escaped = value.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$")
    return f"'{escaped}'"


def add_stage(task, base, drops, before, hashes, changed, tasks):
    output = STAGE_DIR / f"{task.lower()}.json"
    if task.lower() in tasks or output.exists():
        raise ValueError(f"task {task} already exists")
    if not changed:
        raise ValueError("no uncovered bound files; run check first")
    for path in sorted(drops):
        if path not in hashes or path == TABLE.as_posix():
            raise ValueError(f"cannot --drop {path}: expected a removable bound repository path")
    missing = sorted(path for path in changed - drops if hashes[path] is None)
    if missing:
        raise ValueError(f"missing bound files: {', '.join(missing)}; restore them or pass --drop PATH")

    original_bytes = TABLE.read_bytes()
    original = original_bytes.decode("utf-8").replace("\r\n", "\n")
    # Include tasks registered via Dart constants (e.g. the archived policy),
    # without loading archived JSON as active stages.
    literal = re.escape(dart_string(task))
    if re.search(rf"\bconst \w+\s*=\s*{literal};|\bMaintenanceStage\(\s*{literal},",
                 original, re.IGNORECASE):
        raise ValueError(f"task {task} already exists")
    start = original.find(TABLE_START)
    end = original.find("\n];", start + len(TABLE_START)) if start >= 0 else -1
    if end < 0:
        raise ValueError(f"cannot find the maintenanceStages table in {TABLE}")

    table_path = TABLE.as_posix()
    allowed = (changed - drops) | ({table_path} & hashes.keys())
    record = [f"  MaintenanceStage({dart_string(task)}, ["]
    record.extend(f"    {dart_string(path)}," for path in sorted(allowed))
    removed = {name: drops & bindings.keys() for name, bindings in before.items()}
    if drops:
        record.append("  ], removedBindings: {")
        for name, paths in sorted(removed.items()):
            if paths:
                values = ", ".join(dart_string(path) for path in sorted(paths))
                record.append(f"    {dart_string(name)}: {{{values}}},")
        record.append("  }),")
    else:
        record.append("  ]),")

    created = False
    try:
        TABLE.write_text(original[:end] + "\n" + "\n".join(record) + original[end:], encoding="utf-8")
        # The policy itself is bound: hash its final text, not the old table.
        if table_path in hashes:
            hashes[table_path] = sha256(TABLE.read_bytes())
        payload = {
            "binding_maps": {
                name: {"before": bindings, "after": {
                    path: hashes.get(path, old_hash)
                    for path, old_hash in bindings.items() if path not in drops
                }}
                for name, bindings in before.items()
            },
            "semantic_deltas": {},
            "compiled_artifacts": [],
        }
        data = canonical_json({
            "schema": 1, "task": task, "base_revision": base, **payload,
            "candidate_identity": sha256(canonical_json(payload)),
        })
        with output.open("xb") as file:
            created = True
            file.write(data)
    except OSError:
        try:
            if created:
                output.unlink()
        finally:
            TABLE.write_bytes(original_bytes)
        raise
    print(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check", help="list uncovered bound repository files")
    add = commands.add_parser("add", help="append a source-only stage and its maintenance policy")
    add.add_argument("task", metavar="TASK")
    add.add_argument("--base", required=True, metavar="REVISION", help="full base commit SHA")
    add.add_argument("--drop", action="extend", nargs="+", default=[], metavar="PATH",
                     help="remove an explicitly named repository binding")
    args = parser.parse_args()
    if args.command == "add":
        if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]*", args.task):
            add.error("TASK must start with a letter or digit and use only letters, digits, '-' or '_'")
        if not re.fullmatch(r"[0-9a-fA-F]{40}", args.base):
            add.error("--base must contain 40 hexadecimal digits")

    try:
        terminal, tasks = read_terminal_stage()
        before = {name: maps["after"] for name, maps in terminal["binding_maps"].items()}
        hashes, changed = scan(before)
        if args.command == "check":
            for path in sorted(changed):
                print(path)
                if path.endswith(".dart") and hashes[path] is not None:
                    warn_import_change(path, terminal["base_revision"])
            return int(bool(changed))
        add_stage(args.task, args.base.lower(), set(args.drop), before, hashes, changed, tasks)
        return 0
    except (KeyError, ValueError, OSError) as error:
        parser.exit(2, f"{parser.prog}: error: {error}\n")


if __name__ == "__main__":
    sys.exit(main())
