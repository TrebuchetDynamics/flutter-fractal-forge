"""Exercise the real gate with isolated command doubles; never contact Android."""

import json
import os
import re
from pathlib import Path
import subprocess
import textwrap
from unittest import mock

import pytest


ROOT = Path(__file__).resolve().parents[2]
DEVICE = "disposable-emulator-5554"


@pytest.fixture
def gate(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/pre-release-gate.sh").write_bytes(
        (ROOT / "scripts/pre-release-gate.sh").read_bytes()
    )
    (tmp_path / "scripts/verify-restored-viewer.py").write_bytes(
        (ROOT / "scripts/verify-restored-viewer.py").read_bytes()
    )
    (tmp_path / "pubspec.yaml").write_text("version: 1.2.3+45\n")
    lifecycle = tmp_path / "integration_test/flows/lifecycle_restoration_test.dart"
    lifecycle.parent.mkdir(parents=True)
    lifecycle.touch()
    commands = tmp_path / "commands.jsonl"
    installed = tmp_path / "production-app-and-user-data"
    installed.write_text("release-signed app with irreplaceable presets")
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    double = bin_dir / "double"
    double.write_text(
        "#!/usr/bin/python3\n" + textwrap.dedent('''\
        import json, os, pathlib, sys, time
        name = pathlib.Path(sys.argv[0]).name
        args = sys.argv[1:]
        if name == "timeout" and args[0] != "--signal=INT":
            # Exercise real timeout behavior without waiting out the suite deadline.
            if (os.environ.get("STALL_COMBINED_SUITE")
                    and args[:3] == ["--verbose", "--kill-after=10s", "600s"]):
                args[2] = "1s"
            os.execv("/usr/bin/timeout", [name, *args])
        with open(os.environ["COMMANDS"], "a") as log:
            log.write(json.dumps([name, *args]) + "\\n")
        installed = pathlib.Path(os.environ["INSTALLED"])
        if name == "adb":
            if args[:2] == ["-s", os.environ["TEST_DEVICE"]]:
                args = args[2:]
            failure = os.environ.get("ADB_FAILURE")
            app_state = installed.read_text() if failure and installed.exists() else ""
            lost_at_abi = pathlib.Path(os.environ["COMMANDS"] + ".lost-at-abi")
            if failure == "abi-probe" and args == ["shell", "getprop", "ro.product.cpu.abi"]:
                lost_at_abi.touch()
            if args != ["connect", os.environ["TEST_DEVICE"]] and (
                failure == "readiness" or lost_at_abi.exists()
                or app_state == "transport lost before package lookup"
                or (failure in {"after-install", "install"} and app_state == "disposable release artifact")
            ):
                print("adb: device not found", file=sys.stderr)
                sys.exit(1)
            if "SOAK_DONE" in os.environ and pathlib.Path(os.environ["SOAK_DONE"]).exists():
                failure = os.environ.get("TERMINAL_FAILURE", "").split(":")
                if args[:3] == ["shell", "dumpsys", failure[0]]:
                    print("collector returned no required marker")
                    sys.exit(19 if failure[-1] == "exit" else 0)
            if args == ["get-state"]:
                print("device")
            elif args == ["shell", "date", "+%m-%d_%H:%M:%S.000"]:
                print("11-08_00:00:00.000")
            elif args == ["shell", "getprop", "ro.product.cpu.abi"]:
                print("x86_64")
            elif args[:3] == ["shell", "pm", "path"] and installed.exists():
                print("package:/data/app/release-signed/base.apk")
            elif args[:1] == ["uninstall"]:
                installed.unlink(missing_ok=True)
            elif args[:1] == ["install"]:
                installed.write_text("disposable release artifact")
                if failure == "install":
                    print("adb: device not found", file=sys.stderr)
                    sys.exit(1)
                if failure == "install-present":
                    print("adb: install response failed", file=sys.stderr)
                    sys.exit(17)
            elif args[:4] == ["shell", "settings", "get", "global"]:
                print("1")
            elif args == ["shell", "dumpsys", "activity", "activities"]:
                print("ResumedActivity: ActivityRecord{123 u0 com.trebuchetdynamics.fractal.forge/.MainActivity t1}")
            elif args[:3] == ["shell", "dumpsys", "meminfo"]:
                print("TOTAL PSS: 100000")
            elif args[:3] == ["shell", "dumpsys", "gfxinfo"]:
                terminal = pathlib.Path(os.environ["SOAK_DONE"]).exists() if "SOAK_DONE" in os.environ else False
                frames = 20 if terminal or os.environ.get("TERMINAL_FAILURE") or os.environ.get("TERMINAL_JANK") else 4
                jank = os.environ.get("TERMINAL_JANK", "0.00") if terminal else "0.00"
                janky_frames = int(frames * float(jank) / 100)
                print(f"Total frames rendered: {frames}\\nJanky frames: {janky_frames} ({jank}%)")
            elif args == ["shell", "dumpsys", "battery"]:
                print("level: 85")
            elif args == ["shell", "dumpsys", "thermalservice"]:
                print("Thermal Status: 0")
            elif args[:2] == ["exec-out", "uiautomator"]:
                print(os.environ.get("RESTORED_UI", '<hierarchy><node content-desc="Interactive fractal canvas&#10;Julia"/></hierarchy>'))
        elif name == "flutter":
            if "integration_test" in " ".join(args):
                # Flutter may uninstall/reinstall the production package itself.
                installed.write_text("debug-signed instrumented package")
            if args[:2] == ["build", "apk"] and os.environ.get("ADB_FAILURE") == "package-lookup":
                installed.write_text("transport lost before package lookup")
            if (os.environ.get("STALL_COMBINED_SUITE")
                    and "integration_test/device_gate_suite_test.dart" in args):
                time.sleep(5)
            if os.environ.get("FAIL_GATE", "NEVER") in " ".join(args):
                sys.exit(17)
        elif name == "timeout":
            if "SOAK_DONE" in os.environ:
                # Synchronize with a complete periodic snapshot, then simulate
                # expiry of the unchanged 300-second deadline (no real device).
                ready = pathlib.Path(os.environ["SOAK_READY"])
                deadline = time.monotonic() + 5
                while not ready.exists():
                    assert time.monotonic() < deadline, "periodic sample never completed"
                    time.sleep(0.01)
                pathlib.Path(os.environ["SOAK_DONE"]).touch()
                sys.exit(124)
            # No soak evidence: the real gate must reject this fast/empty run.
            sys.exit(0)
        elif name == "sleep" and args == ["60"] and "SOAK_DONE" in os.environ:
            pathlib.Path(os.environ["SOAK_READY"]).touch()
            while not pathlib.Path(os.environ["SOAK_DONE"]).exists():
                time.sleep(0.01)
            time.sleep(0.1)
        ''')
    )
    # Advance Bash's clock only when the timeout double has completed.
    clock = tmp_path / "clock.bash"
    clock.write_text("set -T\ntrap 'if [[ -e \"$SOAK_DONE\" ]]; then SECONDS=300; else SECONDS=0; fi' DEBUG\n")
    double.chmod(0o755)
    for name in ("adb", "flutter", "waydroid", "sleep", "timeout"):
        (bin_dir / name).symlink_to(double)
    env = os.environ.copy()
    for name in ("ANDROID_DEVICE", "FLUTTER_BIN", "RELEASE_BUILD_NAME", "RELEASE_BUILD_NUMBER"):
        env.pop(name, None)
    env.update(PATH=f"{bin_dir}:/usr/bin:/bin", COMMANDS=str(commands),
               INSTALLED=str(installed), TEST_DEVICE=DEVICE)

    def run(*args, fail_gate=None, android_device=None, restored_ui=None,
            complete_soak=False, terminal_failure=None, terminal_jank=None,
            through_release=False, scratch_base=None, adb_failure=None, through_lanes=False,
            blocked_gate_log=False, stall_combined_suite=False):
        run_env = env.copy()
        if stall_combined_suite:
            run_env.update(STALL_COMBINED_SUITE="1", LC_ALL="C")
        if blocked_gate_log:
            (tmp_path / "evidence/gate.log").mkdir(parents=True)
        if adb_failure:
            run_env["ADB_FAILURE"] = adb_failure
        if scratch_base is not None:
            scratch_base.mkdir()
            run_env["TMPDIR"] = str(scratch_base)
        if complete_soak:
            subprocess.run(["git", "init", "-q", str(tmp_path)], check=True)
            run_env.update(BASH_ENV=str(clock), SOAK_DONE=str(tmp_path / "soak-done"),
                           SOAK_READY=str(tmp_path / "soak-ready"))
        if terminal_failure:
            run_env["TERMINAL_FAILURE"] = terminal_failure
        if terminal_jank:
            run_env["TERMINAL_JANK"] = terminal_jank
        if restored_ui is not None:
            run_env["RESTORED_UI"] = restored_ui
        if android_device is not None:
            run_env["ANDROID_DEVICE"] = android_device
        if fail_gate:
            run_env["FAIL_GATE"] = fail_gate
        if through_lanes:
            from test_release_qualification_safety import ARTIFACT, IDENTITY, LANES

            (tmp_path / "scripts/release.sh").write_text("exit 0\n")
            run_env.update(ANDROID_DEVICE=DEVICE, ANDROID_DISPOSABLE_DEVICE=DEVICE)
            with mock.patch.dict(os.environ, run_env, clear=True), \
                 mock.patch.object(LANES, "ROOT", tmp_path), \
                 mock.patch.object(LANES, "frozen_identity", return_value=IDENTITY), \
                 mock.patch.object(LANES, "common_gate", return_value={}), \
                 mock.patch.object(LANES, "_host_unavailable",
                                   side_effect=lambda lane: None if lane == "android_play" else "fixture"), \
                 mock.patch.object(LANES, "verify_artifact_receipts", return_value=[ARTIFACT]), \
                 mock.patch.object(LANES, "_android_certificate_check", return_value={"verdict": "passed"}):
                result = LANES.main(["--best-effort", f"--prepare={IDENTITY['version']}",
                                     f"--build-number={IDENTITY['build_number']}",
                                     "--artifact-dir", str(tmp_path / "artifacts"),
                                     "--campaign-file", str(tmp_path / "campaign.json")])
        elif through_release:
            from test_release_play_pipeline import make_project, release, status_file

            lane = tmp_path / "lane"
            lane.mkdir()
            project, lane_env, _ = make_project(lane)
            for script in ("pre-release-gate.sh", "verify-restored-viewer.py"):
                (project / "scripts" / script).write_bytes((tmp_path / "scripts" / script).read_bytes())
            lane_env.update(run_env)
            result = release(project, lane_env, "--allow-dirty", *args,
                             status=status_file(lane, [], uploaded=[]))
        else:
            result = subprocess.run(
                ["bash", str(tmp_path / "scripts/pre-release-gate.sh"),
                 "--log-dir", str(tmp_path / "evidence"), *args],
                cwd=tmp_path, env=run_env, text=True, capture_output=True, timeout=20,
            )
        calls = [json.loads(line) for line in commands.read_text().splitlines()] if commands.exists() else []
        return result, calls, installed

    return run


@pytest.mark.parametrize("args", [[], ["--device", DEVICE], ["--skip-host", "--device", DEVICE]])
def test_default_refuses_before_touching_installed_production_app(gate, args):
    result, calls, installed = gate(*args)
    assert result.returncode != 0
    assert installed.read_text() == "release-signed app with irreplaceable presets"
    assert calls == [], "Refusal must precede Flutter, ADB, and EXIT cleanup"
    assert "disposable" in result.stderr.lower()
    assert not (installed.parent / "evidence").exists()


@pytest.mark.parametrize("args", [
    ["--disposable-device", DEVICE],
    ["--device", DEVICE, "--disposable-device", "another-device"],
    ["--device", DEVICE, "--disposable-device", ""],
])
def test_opt_in_must_name_the_explicit_selected_device(gate, args):
    result, calls, installed = gate(*args)
    assert result.returncode != 0
    assert calls == []
    assert installed.read_text() == "release-signed app with irreplaceable presets"


@pytest.mark.parametrize("args", [
    ["--device", "another-device", f"--device={DEVICE}", "--disposable-device", DEVICE],
    [f"--device=another-device", "--device", DEVICE, "--disposable-device", DEVICE],
    ["--device", DEVICE, "--disposable-device", "another-device", f"--disposable-device={DEVICE}"],
    ["--device", DEVICE, "--disposable-device=another-device", "--disposable-device", DEVICE],
    ["--device", "--disposable-device", "--disposable-device=--disposable-device"],
    ["--device=-s", "--disposable-device=-s"],
    ["--device", "-s", "--disposable-device", "-s"],
    ["--device"], ["--disposable-device"],
    ["--device="], ["--disposable-device="],
    ["--device", "", "--disposable-device", DEVICE],
])
@pytest.mark.parametrize("plan_only", [False, True])
def test_ambiguous_or_missing_device_arguments_refuse_before_commands(gate, args, plan_only):
    result, calls, installed = gate(*args, *(["--dry-run"] if plan_only else []),
                                    fail_gate="analyze")
    assert result.returncode == 2, result.stdout + result.stderr
    assert calls == []
    assert installed.read_text() == "release-signed app with irreplaceable presets"
    assert not (installed.parent / "evidence").exists()


@pytest.mark.parametrize("args", [["--disposable-device=-s"], ["--dry-run"]])
def test_option_like_android_device_environment_refuses_before_commands(gate, args):
    result, calls, installed = gate(*args, android_device="-s", fail_gate="analyze")
    assert result.returncode == 2
    assert calls == []
    assert installed.read_text() == "release-signed app with irreplaceable presets"


def test_identical_repeated_device_arguments_are_unambiguous(gate):
    result, calls, installed = gate(
        "--device", DEVICE, f"--device={DEVICE}",
        "--disposable-device", DEVICE, f"--disposable-device={DEVICE}", fail_gate="analyze",
    )
    assert result.returncode == 17
    assert calls == [["flutter", "analyze"]]
    assert installed.read_text() == "release-signed app with irreplaceable presets"


@pytest.mark.parametrize("args", [
    ["--help"], ["--dry-run"], ["--dry-run", "--device", DEVICE],
    ["--dry-run", "--device", DEVICE, "--disposable-device", DEVICE],
])
def test_help_and_dry_run_execute_no_commands(gate, args):
    result, calls, installed = gate(*args)
    assert result.returncode == 0, result.stderr
    assert calls == []
    assert installed.read_text() == "release-signed app with irreplaceable presets"
    assert "disposable" in result.stdout.lower()
    assert not (installed.parent / "evidence").exists()
    if "--dry-run" in args:
        assert "not qualification evidence" in result.stdout.lower()


def test_gate_heading_does_not_depend_on_external_date(gate, tmp_path):
    date = tmp_path / "bin/date"
    date.write_text("#!/bin/sh\nexit 42\n")
    date.chmod(0o755)
    result, calls, _ = gate("--device", DEVICE, "--disposable-device", DEVICE,
                            fail_gate="analyze")
    assert result.returncode == 17, result.stdout + result.stderr
    assert calls == [["flutter", "analyze"]]
    headings = (tmp_path / "evidence/gate.log").read_text()
    assert re.search(r"^=== analyzer === \[\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z\]$", headings, re.M)


@pytest.mark.parametrize("host_gate, expected", [
    ("analyze", [["flutter", "analyze"]]),
    ("test", [["flutter", "analyze"], ["flutter", "test"]]),
])
def test_host_failure_does_not_trigger_device_cleanup(gate, host_gate, expected):
    result, calls, installed = gate("--device", DEVICE, "--disposable-device", DEVICE,
                                  fail_gate=host_gate)
    assert result.returncode == 17
    assert calls == expected
    assert installed.read_text() == "release-signed app with irreplaceable presets"


@pytest.mark.parametrize("failing_test", [
    "integration_test/device_gate_suite_test.dart", "catalog_thumbnail_performance_test.dart",
    "lifecycle_restoration_test.dart", "integration_test/flows/critical_journey_test.dart -d",
    "build apk",
])
def test_disposable_opt_in_still_propagates_integration_failures(gate, failing_test):
    result, calls, _ = gate("--device", DEVICE, "--disposable-device", DEVICE,
                            fail_gate=failing_test)
    assert result.returncode == 17, result.stdout + result.stderr
    assert any(call[0] == "flutter" and failing_test in " ".join(call) for call in calls)
    assert not any(call[0] == "timeout" for call in calls)
    assert "completed successfully" not in result.stdout


def test_stalled_combined_suite_times_out_before_later_device_gates(gate):
    result, calls, _ = gate("--skip-host", "--device", DEVICE, "--disposable-device", DEVICE,
                            stall_combined_suite=True)
    assert result.returncode == 124, result.stdout + result.stderr
    assert "=== combined device integration suite ===" in result.stdout
    assert "sending signal TERM" in result.stdout
    assert [call for call in calls if call[0] == "flutter"] == [
        ["flutter", "test", "integration_test/device_gate_suite_test.dart", "-d", DEVICE],
    ]


def test_android_device_environment_is_not_disposal_consent(gate):
    result, calls, installed = gate(android_device=DEVICE)
    assert result.returncode == 2
    assert calls == []
    assert installed.read_text() == "release-signed app with irreplaceable presets"


def test_android_device_environment_accepts_only_explicit_matching_consent(gate):
    result, calls, installed = gate(f"--disposable-device={DEVICE}",
                                    android_device=DEVICE, fail_gate="analyze")
    assert result.returncode == 17
    assert calls == [["flutter", "analyze"]]
    assert installed.read_text() == "release-signed app with irreplaceable presets"


@pytest.mark.parametrize("failure, step, installs", [
    ("readiness", "device readiness", 0),
    ("abi-probe", "probe device ABI", 0),
    ("package-lookup", "check installed package before uninstall", 0),
    ("install", "install production-mode device artifact", 1),
    ("after-install", "prepare durable viewer session", 1),
])
def test_lost_adb_names_device_and_step_without_retry(gate, failure, step, installs):
    result, calls, _ = gate("--skip-host", "--device", DEVICE, "--disposable-device", DEVICE,
                            adb_failure=failure)
    assert result.returncode == 3, result.stdout + result.stderr
    assert f"adb lost device {DEVICE} during {step}" in result.stderr
    assert calls.count(["adb", "connect", DEVICE]) == 1
    assert sum(call[:4] == ["adb", "-s", DEVICE, "install"] for call in calls) == installs
    if failure == "readiness":
        assert calls == [["adb", "connect", DEVICE], ["adb", "-s", DEVICE, "get-state"]]
    if failure == "abi-probe":
        assert calls == [["adb", "connect", DEVICE], ["adb", "-s", DEVICE, "get-state"],
                         ["adb", "-s", DEVICE, "shell", "getprop", "ro.product.cpu.abi"],
                         ["adb", "-s", DEVICE, "get-state"]]
    if failure == "package-lookup":
        assert not any(call[:4] == ["adb", "-s", DEVICE, "uninstall"] for call in calls)


def test_readiness_log_failure_is_not_a_lost_device(gate):
    result, _, _ = gate("--skip-host", "--device", DEVICE, "--disposable-device", DEVICE,
                        blocked_gate_log=True)
    assert result.returncode == 1, result.stdout + result.stderr
    assert "gate.log" in result.stderr
    assert "adb lost device" not in result.stderr


def test_failed_install_with_present_package_still_fails(gate):
    result, calls, installed = gate("--skip-host", "--device", DEVICE, "--disposable-device", DEVICE,
                                    adb_failure="install-present")
    assert result.returncode == 17, result.stdout + result.stderr
    assert "install reported failure but package is present" in result.stderr
    assert installed.read_text() == "disposable release artifact"
    assert sum(call[:4] == ["adb", "-s", DEVICE, "install"] for call in calls) == 1
    assert "=== prepare durable viewer session ===" not in result.stdout


def test_android_play_stage_records_lost_device_reason(gate):
    result, _, installed = gate(adb_failure="after-install", through_lanes=True)
    assert result == 1
    campaign = json.loads((installed.parent / "campaign.json").read_text())
    assert campaign["publishers_called"] is False
    lane = campaign["lanes"]["android_play"]
    assert lane["status"] == "skipped-failed"
    stage = json.loads((Path(campaign["stage_log_directory"]) / "android_play-device-gate.json").read_text())
    assert stage["status"] == "failed"
    assert stage["returncode"] == 3, stage
    assert "adb lost device " + DEVICE + " during prepare durable viewer session" in stage["stderr"]
    assert "=== prepare durable viewer session ===" in stage["reason"]
    assert f"adb lost device {DEVICE} during prepare durable viewer session" in stage["reason"]


@pytest.mark.parametrize("restored_ui", [
    '<hierarchy><node text="Julia"/></hierarchy>',
    '<hierarchy><node text="Tools"/></hierarchy>',
    '<hierarchy><node text="Julia Controls"/></hierarchy>',
    '<hierarchy><node text="Julia Tools"/></hierarchy>',
])
def test_restoration_requires_julia_canvas(gate, restored_ui):
    result, calls, _ = gate("--device", DEVICE, "--disposable-device", DEVICE,
                            restored_ui=restored_ui)
    assert result.returncode != 0
    assert "Process-death restoration did not return to the Julia viewer" in result.stderr
    assert not any(call[0] == "timeout" for call in calls)
    assert not any("lifecycle_restoration_test.dart" in " ".join(call) for call in calls)


@pytest.mark.parametrize("soak_args, expected_deadline", [
    ([], "300s"),
    (["--soak-seconds", "1800"], "1800s"),
], ids=["default-five-minutes", "explicit-thirty-minutes"])
def test_disposable_route_runs_mandatory_gates_and_rejects_missing_soak(
        gate, soak_args, expected_deadline):
    result, calls, _ = gate("--device", DEVICE, "--disposable-device", DEVICE, *soak_args)
    assert result.returncode != 0
    assert "Soak ended without the expected wall-clock timeout" in result.stderr
    flutter = [call[1:] for call in calls if call[0] == "flutter"]
    assert flutter[:2] == [["analyze"], ["test"]]
    offline_test = ["test", "--dart-define=FORCE_GPU_RENDER=true",
                    "integration_test/flows/critical_journey_test.dart", "-d", DEVICE]
    assert [call for call in flutter[2:] if call[0] == "test"] == [
        ["test", "integration_test/device_gate_suite_test.dart", "-d", DEVICE],
        ["test", "--dart-define=FORCE_RUNTIME_CATALOG_THUMBNAILS=true",
         "--dart-define=FORCE_GPU_RENDER=true",
         "integration_test/performance/catalog_thumbnail_performance_test.dart", "-d", DEVICE],
        ["test", "integration_test/flows/lifecycle_restoration_test.dart", "-d", DEVICE],
        offline_test,
    ]
    offline_index = calls.index(["adb", "-s", DEVICE, "shell", "svc", "wifi", "disable"])
    assert calls.index(["flutter", *offline_test]) > offline_index
    assert sum(call == ["adb", "-s", DEVICE, "install", "build/app/outputs/flutter-apk/app-release.apk"]
               for call in calls) == 2
    assert ["adb", "-s", DEVICE, "shell", "date", "+%m-%d_%H:%M:%S.000"] in calls
    assert not any(call[3:5] == ["logcat", "-c"] for call in calls)
    soak = next(call for call in calls if call[:2] == ["timeout", "--signal=INT"])
    assert soak[3] == expected_deadline
    # Arbitrary keys can bypass the disabled system/navigation categories.
    assert "--pct-anyevent" in soak
    assert soak[soak.index("--pct-anyevent") + 1] == "0"
    assert soak[soak.index("monkey") + 3:soak.index("monkey") + 7] == ["-s", "1", "-v", "-v"]
    assert "completed successfully" not in result.stdout


def test_terminal_snapshot_completes_real_soak_parser(gate):
    result, calls, installed = gate("--device", DEVICE, "--disposable-device", DEVICE,
                                    complete_soak=True)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Soak final janky frames: 0% (limit 10%)" in result.stdout
    assert "Monkey seed: 1 (fixed); verbosity: -v -v" in result.stdout
    assert "Pre-release gate completed successfully" in result.stdout
    assert calls.index(["adb", "-s", DEVICE, "get-state"]) < calls.index(
        ["adb", "-s", DEVICE, "shell", "getprop", "ro.product.cpu.abi"])
    evidence = installed.parent / "evidence"
    console_headings = [line for line in result.stdout.splitlines() if line.startswith("=== ")]
    log_headings = [line for line in (evidence / "gate.log").read_text().splitlines()
                    if line.startswith("=== ")]
    assert "=== long-duration interaction soak ===" in console_headings
    assert len(log_headings) == len(console_headings)
    for logged, console in zip(log_headings, console_headings):
        assert re.fullmatch(re.escape(console) + r" \[\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z\]", logged)
    for metric in ("memory", "frames", "battery", "thermal"):
        raw = (evidence / f"soak-{metric}.log").read_text()
        assert len(re.findall(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$", raw, re.M)) == 2
    frames = (evidence / "soak-frames.log").read_text()
    assert re.findall(r"Total frames rendered: (\d+)", frames) == ["4", "20"]
    # Exactly one periodic and one terminal framestats collection; the final
    # post-validation evidence command does not request framestats.
    samples = [i for i, call in enumerate(calls) if call[-1:] == ["framestats"]]
    assert len(samples) == 2
    cleanup = [i for i, call in enumerate(calls)
               if call == ["adb", "-s", DEVICE, "shell", "ps", "-A"]]
    assert any(samples[0] < i < samples[1] for i in cleanup)
    timeout = next(call for call in calls if call[0] == "timeout")
    assert timeout[3] == "300s"


@pytest.mark.parametrize("metric", ["meminfo", "gfxinfo", "battery", "thermalservice"])
@pytest.mark.parametrize("failure", ["exit", "marker"])
@pytest.mark.parametrize("external_scratch", [False, True])
def test_terminal_collector_failure_blocks_real_release_upload(
        gate, metric, failure, external_scratch, tmp_path):
    result, calls, installed = gate("--device", DEVICE, "--disposable-device", DEVICE,
                                    complete_soak=True, terminal_failure=f"{metric}:{failure}",
                                    through_release=True,
                                    scratch_base=tmp_path / "ambient-scratch" if external_scratch else None)
    assert result.returncode != 0
    assert "Terminal soak evidence collection failed" in result.stdout + result.stderr
    assert "completed successfully" not in result.stdout
    lane_calls = (installed.parent / "lane/calls.log").read_text()
    assert "offline-gate" in lane_calls
    assert "upload" not in lane_calls
    assert "readback" not in lane_calls
    # An earlier mature success must never mask a failed terminal collector.
    frames_calls = [call for call in calls if call[-1:] == ["framestats"]]
    assert len(frames_calls) == 2
    # Follow the wrapper's reported path: ambient TMPDIR can place evidence
    # outside the lane fixture, just as it does in the real offline pipeline.
    evidence = re.search(r"^\[release-play\] gate evidence dir: (.+)$", result.stderr, re.M)
    assert evidence is not None, result.stderr
    evidence_dir = Path(evidence.group(1))
    if external_scratch:
        assert evidence_dir.is_relative_to(tmp_path / "ambient-scratch")
    raw_frames = (evidence_dir / "device/soak-frames.log").read_text()
    assert "Total frames rendered: 20\nJanky frames: 0 (0.00%)" in raw_frames


def test_terminal_jank_cannot_fall_back_to_earlier_mature_success(gate):
    result, _, installed = gate("--device", DEVICE, "--disposable-device", DEVICE,
                                complete_soak=True, terminal_jank="15.00")
    assert result.returncode != 0
    assert "Final janky frames exceeded 10% (15%)" in result.stderr
    raw = (installed.parent / "evidence/soak-frames.log").read_text()
    assert re.findall(r"Janky frames: .*", raw) == [
        "Janky frames: 0 (0.00%)", "Janky frames: 3 (15.00%)"]
