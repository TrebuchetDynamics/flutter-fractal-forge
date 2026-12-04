"""Exercise the provenance CLI against a disposable two-stage checkout."""

import hashlib
import json
from pathlib import Path
import runpy
import subprocess
import sys

import pytest


TOOL = Path(__file__).resolve().parents[2] / "tool/provenance_stage.py"
STAGES = Path("migration/oracles/visual-presentation")
TABLE = Path("test/migration/support/visual_presentation_evolution.dart")
BASE = "a" * 40
SDK = {
    f"{prefix}/example.dart": "b" * 64
    for prefix in ("flutter", "flutter-sdk", "flutter-test", "dart-sdk")
}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value, depth=0):
    # Encode structure independently of the CLI's JSON encoder settings.
    pad = "  " * depth
    if isinstance(value, dict) and value:
        rows = [
            f"{pad}  {canonical(key)}: {canonical(value[key], depth + 1)}"
            for key in sorted(value)
        ]
        return "{\n" + ",\n".join(rows) + f"\n{pad}}}"
    return json.dumps(value, ensure_ascii=False)


@pytest.fixture
def checkout(tmp_path):
    (tmp_path / STAGES / "archived-candidates").mkdir(parents=True)
    (tmp_path / STAGES / "archived-candidates/ignored.json").write_text("not JSON")
    (tmp_path / TABLE).parent.mkdir(parents=True)
    (tmp_path / TABLE).write_text(
        "const maintenanceStages = <MaintenanceStage>[\n"
        "  MaintenanceStage('TERMINAL', ['a.txt']),\n"
        "];\n\nconst otherList = [\n];\n"
    )
    for name in ("a.txt", "b.txt", "fixture.dart"):
        (tmp_path / name).write_text("original\n")
    current = {
        "modules": {"a.txt": digest(b"original\n"), **SDK},
        "reference": {
            str(path): digest((tmp_path / path).read_bytes())
            for path in ("a.txt", "b.txt", "fixture.dart", TABLE)
        },
    }
    middle = {**current, "modules": {**current["modules"], "a.txt": "c" * 64}}
    start = {**middle, "reference": {**middle["reference"], "a.txt": "d" * 64}}
    # The alphabetically first file is last in the chain; neither map alone
    # suffices to order the stages (each has an unchanged map).
    for filename, task, before, after in (
        ("z-first.json", "FIRST", start, middle),
        ("a-terminal.json", "TERMINAL", middle, current),
    ):
        (tmp_path / STAGES / filename).write_text(json.dumps({
            "task": task,
            "base_revision": BASE,
            "binding_maps": {
                name: {"before": before[name], "after": after[name]}
                for name in current
            },
        }))
    return tmp_path


def run(root, *args):
    return subprocess.run(
        [sys.executable, str(TOOL), *args], cwd=root,
        capture_output=True, text=True, timeout=10,
    )


def test_check_reports_changed_and_missing(checkout):
    result = run(checkout, "check")
    assert (result.returncode, result.stdout, result.stderr) == (0, "", "")

    (checkout / "b.txt").unlink()
    (checkout / "a.txt").write_text("changed\n")
    result = run(checkout, "check")
    assert (result.returncode, result.stdout, result.stderr) == (1, "a.txt\nb.txt\n", "")


def test_add_writes_a_valid_stage(checkout):
    (checkout / "a.txt").write_text("changed\n")
    result = run(checkout, "add", "FIXTURE-1", "--base", BASE)
    assert result.returncode == 0, result.stderr
    directory = checkout / STAGES
    predecessor = json.loads((directory / "a-terminal.json").read_text())
    raw = (directory / "fixture-1.json").read_bytes()
    stage = json.loads(raw)
    before = {
        name: entry["after"] for name, entry in predecessor["binding_maps"].items()
    }
    table = (checkout / TABLE).read_text()
    assert "MaintenanceStage('FIXTURE-1', [" in table.split("];", 1)[0]
    assert "'a.txt'" in table and f"'{TABLE}'" in table
    expected_maps = {
        name: {"before": hashes, "after": {
            path: digest((checkout / path).read_bytes())
            if path in ("a.txt", str(TABLE)) else old
            for path, old in hashes.items()
        }}
        for name, hashes in before.items()
    }
    identity = {
        "binding_maps": expected_maps, "semantic_deltas": {}, "compiled_artifacts": [],
    }
    assert stage == {
        "schema": 1, "task": "FIXTURE-1", "base_revision": BASE, **identity,
        "candidate_identity": digest((canonical(identity) + "\n").encode()),
    }
    assert raw == (canonical(stage) + "\n").encode()
    result = run(checkout, "check")
    assert (result.returncode, result.stdout, result.stderr) == (0, "", "")


@pytest.mark.parametrize("task,options,change,error", [
    ("FIXTURE-1", ["--base", BASE], False, "no uncovered bound files"),
    ("TERMINAL", ["--base", BASE], True, "already exists"),
    ("FIXTURE-1", [], True, "--base"),
    ("FIXTURE-1", ["--base", "bad"], True, "40 hexadecimal digits"),
])
def test_add_refuses(checkout, task, options, change, error):
    if change:
        (checkout / "a.txt").write_text("changed\n")
    directory = checkout / STAGES
    before = {file.name: file.read_bytes() for file in directory.glob("*.json")}
    table = (checkout / TABLE).read_bytes()
    result = run(checkout, "add", task, *options)
    assert result.returncode != 0
    assert error in result.stderr
    assert {file.name: file.read_bytes() for file in directory.glob("*.json")} == before
    assert (checkout / TABLE).read_bytes() == table


def test_add_rolls_back_when_stage_write_fails(checkout, monkeypatch, capsys):
    (checkout / "a.txt").write_text("changed\n")
    table = (checkout / TABLE).read_bytes()
    output = checkout / STAGES / "fixture-1.json"
    actual_open = Path.open

    def open_path(path, mode="r", *args, **kwargs):
        file = actual_open(path, mode, *args, **kwargs)
        if path.name == output.name and mode == "xb":
            original_write = file.write

            def write_partial(data):
                original_write(data[:10])
                raise OSError("simulated disk full")

            file.write = write_partial
        return file

    monkeypatch.chdir(checkout)
    monkeypatch.setattr(Path, "open", open_path)
    monkeypatch.setattr(sys, "argv", [str(TOOL), "add", "FIXTURE-1", "--base", BASE])
    with pytest.raises(SystemExit) as error:
        runpy.run_path(str(TOOL), run_name="__main__")
    assert error.value.code == 2
    assert "simulated disk full" in capsys.readouterr().err
    assert not output.exists()
    assert (checkout / TABLE).read_bytes() == table


def test_add_drops_bindings_only_where_present(checkout):
    (checkout / "a.txt").unlink()
    (checkout / "b.txt").unlink()
    result = run(checkout, "add", "DROP-1", "--base", BASE)
    assert result.returncode != 0
    assert "--drop" in result.stderr
    assert not (checkout / STAGES / "drop-1.json").exists()

    result = run(checkout, "add", "DROP-1", "--base", BASE, "--drop", "a.txt", "b.txt")
    assert result.returncode == 0, result.stderr
    maps = json.loads((checkout / STAGES / "drop-1.json").read_text())["binding_maps"]
    assert set(maps["modules"]["before"]) - set(maps["modules"]["after"]) == {"a.txt"}
    assert set(maps["reference"]["before"]) - set(maps["reference"]["after"]) == {"a.txt", "b.txt"}
    table = (checkout / TABLE).read_text()
    assert "removedBindings: {" in table
    assert "'modules': {'a.txt'}," in table
    assert "'reference': {'a.txt', 'b.txt'}," in table
    assert run(checkout, "check").returncode == 0


@pytest.mark.parametrize("original,updated", [
    ("import 'old.dart';\n", "import 'new.dart';\n"),
    ("import\n  'old.dart';\n", "import\n  'new.dart';\n"),
    ("library; import 'old.dart';\n", "library; import 'new.dart';\n"),
    ("@pragma('fixture') import 'old.dart';\n",
     "@pragma('fixture') import 'new.dart';\n"),
    ("import 'stub.dart'\n    if (dart.library.io) 'old.dart';\n",
     "import 'stub.dart'\n    if (dart.library.io) 'new.dart';\n"),
    ("import 'old.dart';\n", "/*\nimport 'old.dart';\n*/\n"),
])
def test_check_warns_about_import_changes_on_stderr(checkout, original, updated):
    def git(*args):
        return subprocess.run(
            ["git", *args], cwd=checkout, check=True, capture_output=True,
            text=True, timeout=10,
        ).stdout.strip()

    dart = checkout / "fixture.dart"
    dart.write_text(original)
    git("init", "-q")
    git("add", "fixture.dart")
    git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
        "-c", "commit.gpgSign=false", "-c", "core.hooksPath=/dev/null",
        "commit", "-qm", "fixture base")
    terminal = checkout / STAGES / "a-terminal.json"
    stage = json.loads(terminal.read_text())
    stage["base_revision"] = git("rev-parse", "HEAD")
    stage["binding_maps"]["reference"]["after"]["fixture.dart"] = digest(original.encode())
    terminal.write_text(json.dumps(stage))

    dart.write_text(original + "// No import change.\n")
    result = run(checkout, "check")
    assert (result.returncode, result.stdout, result.stderr) == (1, "fixture.dart\n", "")

    dart.write_text(updated)
    result = run(checkout, "check")
    assert (result.returncode, result.stdout) == (1, "fixture.dart\n")
    assert "fixture.dart: import lines changed" in result.stderr
    assert "flutter test test/migration" in result.stderr


def test_check_still_reports_drift_when_git_is_unavailable(checkout, monkeypatch):
    (checkout / "fixture.dart").write_text("import 'new.dart';\n")
    monkeypatch.setenv("PATH", str(checkout / "empty-path"))
    result = run(checkout, "check")
    assert (result.returncode, result.stdout) == (1, "fixture.dart\n")
    assert "could not compare import lines" in result.stderr
    assert "flutter test test/migration" in result.stderr
