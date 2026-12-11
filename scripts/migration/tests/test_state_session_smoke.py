import base64
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import zlib

import pytest

SCRIPT = Path(__file__).resolve().parents[1] / "run_state_session_smoke.py"
spec = importlib.util.spec_from_file_location("state_session_smoke", SCRIPT)
smoke = importlib.util.module_from_spec(spec)
spec.loader.exec_module(smoke)


@pytest.mark.parametrize("mode", ["default", "extended", "trajectory", "session"])
def test_projection_preserves_complete_source_records_and_provenance(mode):
    options = {} if mode == "default" else {mode: True}
    inputs = smoke.fixture_inputs(**options)
    assert inputs == smoke.fixture_inputs(**options)
    ids = {"default": smoke.MODULE_IDS, "extended": smoke.EXTENDED_MODULE_IDS,
           "trajectory": smoke.TRAJECTORY_MODULE_IDS, "session": smoke.SESSION_MODULE_IDS}[mode]
    target = {"default": "rust_state_session_smoke_test.dart",
              "extended": "rust_state_extended_smoke_test.dart",
              "trajectory": "rust_state_trajectory_smoke_test.dart",
              "session": "rust_state_whole_session_smoke_test.dart"}[mode]
    dart = (smoke.ROOT / "integration_test/migration" / target).read_text()
    for kind, projected in inputs.items():
        path = f"migration/baseline/{kind}.json"
        raw = (smoke.ROOT / path).read_bytes()
        # NumberToken equality includes the original lexical number representation.
        load = lambda data: json.loads(data, parse_int=smoke.NumberToken,
                                       parse_float=smoke.NumberToken)
        original, derived = load(raw), load(projected)
        key = "id" if kind == "modules" else "module_id"
        expected = [r for r in original["payload"]["records"] if r[key] in ids]
        assert len(expected) == len(ids)
        assert smoke.compact(derived["payload"]["records"]) == smoke.compact(expected)
        assert [r[key] for r in expected] == [r[key] for r in derived["payload"]["records"]]
        assert {k: v for k, v in derived.items() if k not in ("payload", "provenance")} == {
            k: v for k, v in original.items() if k not in ("payload", "provenance")}
        sources = {path: hashlib.sha256(raw).hexdigest()}
        assert derived["provenance"] == {
            **{k: original["provenance"][k] for k in ("flutter_version", "hash_algorithm", "registry_mode")},
            "sources": sources,
            "source_set_sha256": hashlib.sha256(smoke.compact(sources).encode()).hexdigest(),
            "fixture_projection": {
                "selected_ids": list(ids),
                "original_source_set_sha256": original["provenance"]["source_set_sha256"],
            },
        }
        assert hashlib.sha256(projected).hexdigest() in dart


def test_session_stage_c_projection_and_oracle():
    modules = {
        "mandelbrot", "julia", "cantor_set", "recursive_sine_sphere",
        "kaleidoscope_basic", "kaleidoscope_fractal", "number_wall",
        "thomas_attractor", "four_wing", "lorenz_2d", "mandelbulb",
        "quaternion_julia_3d", "gaussian_prime_lattice", "burning_ship",
    }
    aliases = {
        "burning_ship_cubic", "burning_ship_power4", "burning_ship_power5",
        "burning_ship_power6", "burning_ship_power7", "f0113_burning_ship_d_7",
        "f0114_burning_ship_d_8", "f0115_burning_ship_d_9", "f0116_burning_ship_d_10",
        "f0117_burning_ship_d_11", "f0118_burning_ship_d_12", "f0140_burning_ship_z_2_5",
        "f0141_burning_ship_z_1_5",
    }
    for kind, projected in smoke.fixture_inputs(session=True).items():
        key = "id" if kind == "modules" else "module_id"
        ids = [record[key] for record in json.loads(projected)["payload"]["records"]]
        assert len(ids) == 27
        assert set(ids) == modules | aliases
    oracle = smoke.ROOT / "migration/oracles/module-semantics.json"
    assert hashlib.sha256(oracle.read_bytes()).hexdigest() == (
        "b0af0a5a50194ffa74b0b4ed545756dbc4ee1d1a9f0d8eeb63d2c2b1fd7efa16"
    )


def test_session_launch_and_refusals(tmp_path, monkeypatch):
    output = tmp_path / "session.json"
    result = subprocess.run([sys.executable, str(SCRIPT), "--session", "--",
                             sys.executable, "-c",
                             "import json,sys; open(sys.argv[1], 'w').write(json.dumps(sys.argv[2:]))",
                             str(output), "--dart-define=RUST_CORE=true"], capture_output=True)
    assert result.returncode == 0, result.stderr
    defines = [arg.split("=", 1)[1] for arg in json.loads(output.read_text())]
    assert len(defines) == 5
    actual = smoke.flutter_encoded(defines)
    assert actual == b",".join(base64.b64encode(d.encode()) for d in defines)
    assert len(actual) <= 32768
    assert f"aggregate: {len(actual)}/32768 bytes".encode() in result.stdout
    for define, raw in zip(defines[1:], smoke.fixture_inputs(session=True).values()):
        assert zlib.decompress(base64.b64decode(define.split("=", 1)[1])) == raw
    for mode in ("extended", "trajectory"):
        conflict = subprocess.run([sys.executable, str(SCRIPT), "--session", f"--{mode}",
                                   "--", "command"], capture_output=True)
        assert conflict.returncode == 2
        assert b"mutually exclusive" in conflict.stderr
    monkeypatch.setattr(smoke.subprocess, "run", lambda *a, **k: pytest.fail("must not launch"))
    for mode in ("extended", "trajectory"):
        with pytest.raises(ValueError, match="mutually exclusive"):
            smoke.fixture_inputs(session=True, **{mode: True})
    for flag in ("--dart-define=STATE_SESSION_MODULES=bad", "-DX=" + "x" * 26000):
        with pytest.raises(ValueError, match="override refused|exceeds"):
            smoke.launch(["command", flag], session=True)
    raw = (smoke.ROOT / "migration/baseline/modules.json").read_bytes()
    with pytest.raises(ValueError, match="SHA-256 mismatch"):
        smoke.project("modules", raw + b" ", session=True)
    for invalid in ("missing", "duplicate"):
        envelope = json.loads(raw)
        records = envelope["payload"]["records"]
        selected = next(r for r in records if r["id"] in smoke.SESSION_MODULE_IDS)
        if invalid == "missing":
            records.remove(selected)
        else:
            records.append(selected)
        data = json.dumps(envelope).encode()
        monkeypatch.setitem(smoke.ORIGINAL_SHA256, "modules", hashlib.sha256(data).hexdigest())
        with pytest.raises(ValueError, match="missing or duplicate"):
            smoke.project("modules", data, session=True)


@pytest.mark.parametrize("extended", [False, True, "trajectory"])
def test_argv_protocol_round_trip_and_command_exit(tmp_path, extended):
    trajectory, extended = extended == "trajectory", extended is True
    output = tmp_path / "argv.json"
    command = [sys.executable, "-c",
               "import json,sys; open(sys.argv[1], 'w').write(json.dumps(sys.argv[2:])); sys.exit(19)",
               str(output), "literal ; $(never-run)", "--dart-define=UNICODE=λ"]
    mode = ["--trajectory"] if trajectory else (["--extended"] if extended else [])
    result = subprocess.run([sys.executable, str(SCRIPT), *mode, "--", *command], capture_output=True)
    assert result.returncode == 19, result.stderr
    argv = json.loads(output.read_text())
    assert argv[:2] == command[-2:]
    defines = [arg.split("=", 1)[1] for arg in argv[1:]]
    inputs = smoke.fixture_inputs(extended=extended, trajectory=trajectory)
    assert len(defines) == 5
    for define, (kind, raw) in zip(defines[1:], inputs.items()):
        key, encoded = define.split("=", 1)
        assert key == f"STATE_SESSION_{kind.upper()}"
        decoded = zlib.decompress(base64.b64decode(encoded, validate=True))
        assert decoded == raw
        assert hashlib.sha256(decoded).hexdigest().encode() in result.stdout
    actual = b",".join(base64.b64encode(d.encode()) for d in defines)
    assert smoke.flutter_encoded(defines) == actual
    assert f"aggregate: {len(actual)}/32768".encode() in result.stdout


@pytest.mark.parametrize("extended", [False, True, "trajectory"])
def test_aggregate_budget_rejects_without_launch_or_truncation(monkeypatch, extended):
    trajectory, extended = extended == "trajectory", extended is True
    launched = []
    monkeypatch.setattr(smoke.subprocess, "run", lambda argv, **kw: launched.append(argv) or
                        subprocess.CompletedProcess(argv, 0))
    monkeypatch.delenv("DART_DEFINES", raising=False)
    # Exercise the inclusive boundary and actual budget with both supported flag forms.
    base = len(smoke.flutter_encoded([
        f"STATE_SESSION_{k.upper()}={base64.b64encode(zlib.compress(v, 9)).decode()}"
        for k, v in smoke.fixture_inputs(extended=extended, trajectory=trajectory).items()]))
    monkeypatch.setattr(smoke, "MAX_ENCODED_BYTES", base)
    assert smoke.launch(["command"], extended=extended, trajectory=trajectory) == 0
    monkeypatch.setattr(smoke, "MAX_ENCODED_BYTES", base - 1)
    with pytest.raises(ValueError, match="exceeds"):
        smoke.launch(["command"], extended=extended, trajectory=trajectory)
    monkeypatch.setattr(smoke, "MAX_ENCODED_BYTES", 32768)
    for flag in (["--dart-define=" + "X=" + "λ" * 13000],
                 ["--dart-define", "X=" + "x" * 26000],
                 ["--DartDefines=X=" + "x" * 26000],
                 ["--DartDefines", "X=" + "x" * 26000],
                 ["-D", "X=" + "x" * 26000],
                 ["-DX=" + "x" * 26000]):
        with pytest.raises(ValueError, match="exceeds"):
            smoke.launch(["command", *flag], extended=extended, trajectory=trajectory)
    assert len(launched) == 1


@pytest.mark.parametrize("extended", [False, True, "trajectory"])
def test_invalid_inputs_and_launch_errors_fail_closed(tmp_path, monkeypatch, extended):
    trajectory, extended = extended == "trajectory", extended is True
    raw = (smoke.ROOT / "migration/baseline/modules.json").read_bytes()
    for tampered in (b"{}", raw[:len(raw) // 2], raw + b" "):
        with pytest.raises(ValueError, match="SHA-256 mismatch"):
            smoke.project("modules", tampered, extended=extended, trajectory=trajectory)
    monkeypatch.setattr(smoke, "ROOT", tmp_path)
    with pytest.raises(FileNotFoundError):
        smoke.fixture_inputs(extended=extended, trajectory=trajectory)
    mode = ["--trajectory"] if trajectory else (["--extended"] if extended else [])
    for argv in ([], ["--", "missing-executable"],
                 ["--", "command", "--dart-define=STATE_SESSION_MODULES=override"],
                 ["--", "command", "-DSTATE_SESSION_MODULES=override"],
                 ["--", "command", "--DartDefines=STATE_SESSION_MODULES=override"],
                 ["--", "command", "--dart-define-from-file=hidden.json"],
                 ["--", "command", "--dart-define"]):
        result = subprocess.run([sys.executable, str(SCRIPT), *mode, *argv], capture_output=True)
        assert result.returncode == 2
        assert b"state-session fixture:" in result.stderr
    if trajectory:
        for invalid in ("missing", "duplicate"):
            envelope = json.loads(raw)
            records = envelope["payload"]["records"]
            selected = next(r for r in records if r["id"] in smoke.TRAJECTORY_MODULE_IDS)
            if invalid == "missing":
                records.remove(selected)
            else:
                records.append(selected)
            data = json.dumps(envelope).encode()
            monkeypatch.setitem(smoke.ORIGINAL_SHA256, "modules", hashlib.sha256(data).hexdigest())
            with pytest.raises(ValueError, match="missing or duplicate"):
                smoke.project("modules", data, trajectory=True)
        with pytest.raises(ValueError, match="mutually exclusive"):
            smoke.fixture_inputs(extended=True, trajectory=True)
        result = subprocess.run([sys.executable, str(SCRIPT), "--extended", "--trajectory",
                                 "--", "command"], capture_output=True)
        assert result.returncode == 2
    monkeypatch.setenv("DART_DEFINES", "inherited")
    with pytest.raises(ValueError, match="inherited DART_DEFINES refused"):
        smoke.launch(["command"], extended=extended, trajectory=trajectory)
