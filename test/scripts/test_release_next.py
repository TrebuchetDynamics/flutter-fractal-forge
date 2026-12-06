"""release_next.py regressions: no network, no publication."""
import importlib.util
from io import StringIO
import json
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("release_next", ROOT / "scripts/release_next.py")
release_next = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = release_next  # dataclasses resolve their module here
spec.loader.exec_module(release_next)

MARKER = "# comment\nversionName=1.1.{n}\nversionCode={n}\n"


class FakeRunner:
    """Answers git/gh calls from a table and records every command."""

    def __init__(self, marker=128, tags=(104, 127), log="", pulls=(), merged=True, branch="main"):
        self.calls = []
        self.marker, self.tags, self.log, self.pulls, self.merged = marker, tags, log, list(pulls), merged
        self.branch = branch
        self.restore_error = None

    def __call__(self, args, *, input=None, check=True):
        self.calls.append(list(args))
        out = ""
        if args[:2] == ["git", "show"]:
            out = MARKER.format(n=self.marker)
        elif args[:3] == ["git", "ls-remote", "--tags"]:
            out = "\n".join(f"{'a' * 40}\trefs/tags/v1.1.{t}" for t in self.tags)
        elif args[:2] == ["git", "rev-parse"]:
            out = "main" if "--abbrev-ref" in args else "b" * 40
        elif args == ["git", "symbolic-ref", "--quiet", "HEAD"]:
            if self.branch is None:
                if check:
                    raise subprocess.CalledProcessError(1, args, output="", stderr="")
                return subprocess.CompletedProcess(args, 1, "", "")
            out = f"refs/heads/{self.branch}\n"
        elif "switch" in args and args[-1] == self.branch and self.restore_error:
            raise subprocess.CalledProcessError(1, args, stderr=self.restore_error)
        elif args[:2] == ["git", "log"]:
            out = self.log
        elif args[:2] == ["gh", "api"] and "pulls?state=open" in args[2]:
            out = json.dumps(self.pulls)
        elif args[:4] == ["gh", "api", "-X", "POST"] and args[4].endswith("/pulls"):
            out = json.dumps({"number": 200})
        elif args[:4] == ["gh", "api", "-X", "PUT"] and args[4].endswith("/merge"):
            out = json.dumps({"merged": self.merged, "sha": "c" * 40})
        return subprocess.CompletedProcess(args, 0, out, "")


def merge(title, number=1):
    return f"Merge pull request #{number} from o/b\x1f{title}\n\x1e"


class ReleaseNextPlanTest(unittest.TestCase):
    def release(self, play=128, **kwargs):
        runner = FakeRunner(**kwargs)
        return release_next.Release(run=runner, play_status=lambda: {"latestVersionCode": play}), runner

    def test_marker_ahead_of_tag_and_play_finishes_prepared_version(self):
        for play, marker, tags in [(131, 132, (131,)), (0, 140, ())]:
            with self.subTest(play=play, marker=marker, tags=tags):
                release, _ = self.release(play=play, marker=marker, tags=tags)
                plan = release.plan()
                self.assertEqual((plan.version, plan.build), (f"1.1.{marker}", marker))
                self.assertFalse(plan.needs_prep)
                self.assertIn(f"finishing a prepared version: 1.1.{marker} (build {marker})",
                              plan.describe().splitlines())

    def test_next_build_is_one_above_tags_marker_and_play_when_not_resuming(self):
        for play, marker, tags, expected in [(131, 131, (131,), 132), (131, 132, (132,), 133),
                                             (132, 132, (131,), 133), (131, 128, (127,), 132),
                                             (100, 128, (133,), 134)]:
            with self.subTest(play=play, marker=marker, tags=tags):
                release, _ = self.release(play=play, marker=marker, tags=tags)
                plan = release.plan()
                self.assertEqual((plan.version, plan.build), (f"1.1.{expected}", expected))
                self.assertTrue(plan.needs_prep)
                self.assertIn(f"next release: 1.1.{expected} (build {expected})", plan.describe().splitlines())

    def test_explicit_version_finishes_a_partial_release_without_prep(self):
        release, _ = self.release(play=129, marker=129)
        plan = release.plan(version="1.1.129")
        self.assertEqual(plan.build, 129)
        self.assertFalse(plan.needs_prep)
        self.assertIn("next release: 1.1.129 (build 129)", plan.describe().splitlines())

    def test_rejects_malformed_version_and_inconsistent_marker(self):
        release, _ = self.release()
        with self.assertRaises(ValueError):
            release.plan(version="1.1")
        runner = FakeRunner()
        runner.marker = "x"
        bad = release_next.Release(run=lambda a, **k: subprocess.CompletedProcess(
            a, 0, "versionName=1.1.5\nversionCode=6\n" if a[:2] == ["git", "show"] else "", ""),
            play_status=lambda: {})
        with self.assertRaises(RuntimeError):
            bad.plan()

    def test_notes_stop_at_last_prep_and_skip_chores(self):
        log = (merge("Fix the Apollonian GPU hang", 121) + merge("chore(release): prepare 1.1.128", 120)
               + merge("Add Sacks Spiral", 116))
        release, _ = self.release(log=log)
        self.assertEqual(release.release_notes(), "What's new: Fix the Apollonian GPU hang.")
        log = merge("docs: tidy", 3) + merge("Add Ulam Spiral", 2) + merge("Add Sacks Spiral", 1)
        release, _ = self.release(log=log)
        self.assertEqual(release.release_notes(), "What's new: Add Sacks Spiral; Add Ulam Spiral.")

    def test_notes_fit_the_store_limit_on_a_whole_item(self):
        log = "".join(merge(f"Change number {i} with a fairly long descriptive title", i) for i in range(40))
        release, _ = self.release(log=log)
        notes = release.release_notes()
        self.assertLessEqual(len(notes), release_next.PLAY_NOTES_LIMIT)
        self.assertTrue(notes.endswith("title."))

    def test_prep_files_write_marker_and_identical_abi_changelogs(self):
        release, _ = self.release()
        plan = release_next.Plan("1.1.130", 130, "b" * 40, True, "What's new: X.")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "fdroid").mkdir()
            (root / release_next.MARKER).write_text(MARKER.format(n=129))
            (root / release_next.CHANGELOGS).mkdir(parents=True)
            changed = release.write_prep_files(plan, root)
            self.assertIn("versionName=1.1.130\nversionCode=130", (root / release_next.MARKER).read_text())
            texts = {(root / release_next.CHANGELOGS / f"130{s}.txt").read_text() for s in ("", "1", "2", "3")}
            self.assertEqual(texts, {"What's new: X.\n"})
            self.assertEqual(len(changed), 5)


class DotenvTest(unittest.TestCase):
    def test_loads_keys_without_overriding_the_shell(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / ".env"
            path.write_text("# c\nexport A='one'\nB=\"two\"\nC=three\nbad key=x\n\n")
            environ = {"C": "shell"}
            loaded = release_next.load_dotenv(path, environ)
        self.assertEqual(sorted(loaded), ["A", "B"])
        self.assertEqual(environ, {"A": "one", "B": "two", "C": "shell"})


class LocalDefaultsTest(unittest.TestCase):
    def test_makes_an_existing_default_tmpdir_private(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            scratch = home / ".cache/fractal-forge-release/tmp"
            scratch.mkdir(parents=True)
            scratch.chmod(0o755)
            environ = {"AUTOWORK_PORT_BASE": "41000"}
            with patch.object(Path, "home", return_value=home):
                filled = release_next.local_defaults(home, environ, lambda name: None)
            self.assertIn("TMPDIR", filled)
            self.assertEqual(environ["TMPDIR"], str(scratch))
            self.assertEqual(stat.S_IMODE(scratch.stat().st_mode), 0o700)

    def test_leaves_shell_supplied_tmpdir_unchanged(self):
        with tempfile.TemporaryDirectory() as tmp:
            scratch = Path(tmp)
            scratch.chmod(0o755)
            environ = {"TMPDIR": tmp, "AUTOWORK_PORT_BASE": "41000"}
            self.assertNotIn("TMPDIR", release_next.local_defaults(scratch, environ, lambda name: None))
            self.assertEqual(environ["TMPDIR"], tmp)
            self.assertEqual(stat.S_IMODE(scratch.stat().st_mode), 0o755)

    def test_leaves_an_explicitly_empty_tmpdir_for_preflight(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            environ = {"TMPDIR": "", "AUTOWORK_PORT_BASE": "41000"}
            with patch.object(Path, "home", return_value=home):
                self.assertNotIn("TMPDIR", release_next.local_defaults(home, environ, lambda name: None))
            self.assertEqual(environ["TMPDIR"], "")
            self.assertFalse((home / ".cache/fractal-forge-release/tmp").exists())

    def test_fills_only_unset_variables_from_files_that_exist_and_never_a_device(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "play-console-upload").mkdir()
            (root / "play-console-upload/play-service-account.json").write_text("{}")
            (root / "android/app").mkdir(parents=True)
            (root / "android/app/upload.jks").write_bytes(b"fixture")
            (root / "android/key.properties").write_text("storeFile=upload.jks\nkeyAlias=a\n")
            (root / "scripts/ci").mkdir(parents=True)
            (root / "scripts/ci/fdroid-container.sh").write_text("")
            (root / "sdk/bin").mkdir(parents=True)
            (root / "sdk/bin/flutter").write_text("")
            environ = {"PLAY_SERVICE_ACCOUNT_JSON": "/shell/play.json", "TMPDIR": tmp}
            which = lambda name: str(root / "sdk/bin/flutter") if name == "flutter" else None
            filled = release_next.local_defaults(root, environ, which)
        self.assertEqual(environ["PLAY_SERVICE_ACCOUNT_JSON"], "/shell/play.json")
        self.assertEqual(environ["ANDROID_KEYSTORE_BASE64"], "Zml4dHVyZQ==")
        self.assertEqual(environ["ANDROID_KEY_PROPERTIES_FILE"], str(root / "android/key.properties"))
        self.assertEqual(environ["FDROID_BIN"], str(root / "scripts/ci/fdroid-container.sh"))
        self.assertEqual(environ["FLUTTER_ROOT"], str((root / "sdk").resolve()))
        self.assertRegex(environ["AUTOWORK_PORT_BASE"], r"^[0-9]{5}$")
        self.assertNotIn("PLAY_SERVICE_ACCOUNT_JSON", filled)
        self.assertFalse({"ANDROID_DEVICE", "ANDROID_DISPOSABLE_DEVICE"} & set(environ))

    def test_prefers_an_installed_node_24_when_path_has_a_newer_node(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            newer = root / "node"
            newer.write_text("#!/bin/sh\necho v26.14.0\n")
            newer.chmod(0o755)
            for version in ("v24.2.0", "v24.19.0", "v22.1.0"):
                (root / f"nvm/versions/node/{version}/bin").mkdir(parents=True)
                (root / f"nvm/versions/node/{version}/bin/node").write_text("")
            environ = {"TMPDIR": tmp, "AUTOWORK_PORT_BASE": "41000", "NVM_DIR": str(root / "nvm"), "PATH": "/usr/bin"}
            filled = release_next.local_defaults(root, environ, lambda name: str(newer) if name == "node" else None)
        self.assertEqual(environ["PATH"], f"{root}/nvm/versions/node/v24.19.0/bin:/usr/bin")
        self.assertIn("PATH (Node 24)", filled)

    def test_an_empty_machine_sets_nothing_and_the_release_stops_before_any_write(self):
        with tempfile.TemporaryDirectory() as tmp:
            environ = {"TMPDIR": tmp, "AUTOWORK_PORT_BASE": "41000"}
            self.assertEqual(release_next.local_defaults(Path(tmp), environ, lambda name: None), [])
            self.assertTrue(any("ANDROID_DISPOSABLE_DEVICE" in line for line in release_next.lane_blockers(environ)))
        source = (ROOT / "scripts/release_next.py").read_text()
        self.assertLess(source.index("blockers = lane_blockers()"), source.index("plan = release.plan("))


class TmpdirPreflightTest(unittest.TestCase):
    def test_reports_nonprivate_modes_and_accepts_0700(self):
        with tempfile.TemporaryDirectory() as tmp:
            scratch = Path(tmp)
            environ = {"TMPDIR": tmp, "PATH": ""}
            for mode in (0o755, 0o710, 0o701, 0o600):
                with self.subTest(mode=oct(mode)):
                    scratch.chmod(mode)
                    self.assertTrue(any(tmp in line and "0700" in line and "chmod 700" in line
                                        for line in release_next.lane_blockers(environ)))
            scratch.chmod(0o700)
            self.assertFalse(any("TMPDIR" in line for line in release_next.lane_blockers(environ)))

    def test_reports_unset_empty_missing_and_nondirectory_paths(self):
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp) / "file"
            file.touch(mode=0o700)
            for path in (None, "", str(Path(tmp) / "missing"), str(file)):
                with self.subTest(path=path):
                    environ = {"PATH": ""}
                    if path is not None:
                        environ["TMPDIR"] = path
                    description = path or ("(unset)" if path is None else "(empty)")
                    self.assertTrue(any("TMPDIR" in line and description in line and "0700" in line
                                        for line in release_next.lane_blockers(environ)))

    def test_stops_before_host_probes_and_planning_even_with_allow_skipped_lanes(self):
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp).chmod(0o755)
            with (patch.dict(release_next.os.environ, {"TMPDIR": tmp, "PATH": ""}, clear=True),
                  patch.object(release_next, "load_dotenv", return_value=[]),
                  patch.object(release_next, "local_defaults", return_value=[]),
                  patch("release_platform_lanes._host_unavailable",
                        side_effect=AssertionError("host probes must not run")),
                  patch.object(release_next.Release, "plan", side_effect=AssertionError("planning must not run"))):
                self.assertEqual(release_next.main(["--allow-skipped-lanes"]), 1)
                self.assertEqual(release_next.main(["--dry-run"]), 0)


class ReleaseNextPrepTest(unittest.TestCase):
    plan = release_next.Plan("1.1.130", 130, "b" * 40, True, "What's new: X.")

    def test_existing_open_prep_pr_is_merged_instead_of_duplicated(self):
        pulls = [{"number": 122, "title": "chore(release): prepare 1.1.130", "head": {"sha": "d" * 40}}]
        runner = FakeRunner(pulls=pulls)
        release = release_next.Release(run=runner, play_status=lambda: {})
        self.assertEqual(release.open_and_merge_prep(self.plan), "c" * 40)
        posts = [c for c in runner.calls if c[:4] == ["gh", "api", "-X", "POST"]]
        self.assertEqual(posts, [])
        merge_call = next(c for c in runner.calls if c[-1].startswith("sha="))
        self.assertEqual(merge_call[-1], "sha=" + "d" * 40)

    def test_two_open_prep_prs_stop_the_release(self):
        pulls = [{"number": n, "title": "chore(release): prepare 1.1.130", "head": {"sha": "d" * 40}}
                 for n in (1, 2)]
        release = release_next.Release(run=FakeRunner(pulls=pulls), play_status=lambda: {})
        with self.assertRaises(RuntimeError):
            release.open_and_merge_prep(self.plan)

    def test_unmerged_prep_pr_stops_before_any_lane(self):
        pulls = [{"number": 7, "title": "chore(release): prepare 1.1.130", "head": {"sha": "d" * 40}}]
        runner = FakeRunner(pulls=pulls, merged=False)
        release = release_next.Release(run=runner, play_status=lambda: {})
        with self.assertRaises(RuntimeError):
            release.open_and_merge_prep(self.plan)
        self.assertFalse(any("release_platform_lanes.py" in " ".join(c) for c in runner.calls))

    def test_dirty_tree_refuses_to_open_a_prep_pr(self):
        runner = FakeRunner()
        original = runner.__call__

        def dirty(args, **kwargs):
            if args[:3] == ["git", "status", "--porcelain"]:
                return subprocess.CompletedProcess(args, 0, " M lib/x.dart", "")
            return original(args, **kwargs)

        release = release_next.Release(run=dirty, play_status=lambda: {})
        with self.assertRaises(RuntimeError):
            release.open_and_merge_prep(self.plan)
        self.assertFalse(any(c[:2] == ["git", "push"] for c in runner.calls))


class ReleaseNextCheckoutTest(unittest.TestCase):
    detach = ["git", "switch", "--quiet", "--detach", "b" * 40]
    restore = ["timeout", "--verbose", "--kill-after=5s", "60s", "git", "switch", "--quiet",
               "--no-guess", "--no-overwrite-ignore", "--", "operator/work"]

    def setUp(self):
        self.runner = FakeRunner(branch="operator/work")
        release = release_next.Release(run=self.runner, play_status=lambda: {})
        root = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.multiple(release_next, ROOT=Path(root), Release=lambda: release,
                                         local_defaults=lambda: [], lane_blockers=lambda: []))
        campaign = {"status": "complete", "shared_checks": dict.fromkeys(release_next.SHARED_CHECKS, "passed")}

        def lanes(mode, plan, artifact_dir):
            self.assertEqual(self.runner.calls[-1], self.detach)
            return campaign

        def distribute(plan, commit, campaign, artifact_dir):
            self.assertEqual(self.runner.calls[-1], self.detach)
            return {"github": {"status": "published"}}

        self.lanes = self.enterContext(patch.object(release, "lanes", side_effect=lanes))
        self.distribute = self.enterContext(patch.object(release_next, "distribute", side_effect=distribute))
        self.stderr = self.enterContext(patch.object(sys, "stderr", new_callable=StringIO))

    def run_release(self):
        return release_next.main(["--version", "1.1.128"])

    def assert_restored(self):
        self.assertEqual(self.runner.calls[-2:], [self.detach, self.restore])

    def test_restores_branch_after_release(self):
        self.assertEqual(self.run_release(), 0)
        self.distribute.assert_called_once()
        self.assert_restored()

    def test_restores_branch_when_lane_raises(self):
        self.lanes.side_effect = RuntimeError("lane prepare failed")
        with self.assertRaisesRegex(RuntimeError, "lane prepare failed"):
            self.run_release()
        self.distribute.assert_not_called()
        self.assert_restored()

    def test_initially_detached_has_no_switch_back(self):
        self.runner.branch = None
        self.assertEqual(self.run_release(), 0)
        self.assertEqual([call for call in self.runner.calls if "switch" in call], [self.detach])

    def test_restore_failure_does_not_change_the_release_result(self):
        self.runner.restore_error = "error: local changes would be overwritten\nAborting\n"
        self.assertEqual(self.run_release(), 0)
        self.assert_restored()
        self.assertEqual(self.stderr.getvalue().splitlines(), [
            "release: could not restore branch 'operator/work': error: local changes would be overwritten Aborting",
        ])

    def test_restore_failure_does_not_mask_a_lane_exception(self):
        self.runner.restore_error = "fatal: branch is already checked out\n"
        self.lanes.side_effect = RuntimeError("lane prepare failed")
        with self.assertRaisesRegex(RuntimeError, "lane prepare failed"):
            self.run_release()
        self.assert_restored()
        self.assertIn("branch is already checked out", self.stderr.getvalue())


class SharedGateTest(unittest.TestCase):
    PASSED = {"source_integrity": "passed", "privacy_policy": "passed",
              "flutter_analyze": "passed", "flutter_host_tests": "passed"}

    def test_all_four_passed_allows_the_release_wide_steps(self):
        self.assertIsNone(release_next.shared_gate_blocker({"shared_checks": dict(self.PASSED)}))

    def test_a_timed_out_host_test_blocks_the_release_wide_steps(self):
        # 1.1.130, first attempt: flutter test timed out, every check was recorded as
        # unknown, and the tag, GitHub release and fdroiddata MR update still ran.
        checks = dict.fromkeys(self.PASSED, "unknown")
        self.assertIn("flutter_host_tests=unknown", release_next.shared_gate_blocker({"shared_checks": checks}))

    def test_one_failed_or_missing_check_blocks(self):
        for name in self.PASSED:
            with self.subTest(name=name):
                failed = dict(self.PASSED, **{name: "failed"})
                self.assertIn(f"{name}=failed", release_next.shared_gate_blocker({"shared_checks": failed}))
                missing = {k: v for k, v in self.PASSED.items() if k != name}
                self.assertIn(f"{name}=missing", release_next.shared_gate_blocker({"shared_checks": missing}))
        self.assertIsNotNone(release_next.shared_gate_blocker({}))

    def test_a_shared_stage_log_failure_blocks_even_after_all_checks_pass(self):
        campaign = {"shared_checks": dict(self.PASSED), "lanes": {
            "web": {"status": "skipped-failed", "stage": "shared-gate",
                    "reason": "could not write flutter_host_tests.json"},
        }}
        self.assertIsNotNone(release_next.shared_gate_blocker(campaign))

    def test_report_prints_the_shared_failure_once_above_all_seven_lanes(self):
        reason = "shared flutter_host_tests failed (1): Failing tests:\n  test/viewer_test.dart: resets zoom"
        lanes = ("android_play", "fdroid", "web", "linux", "windows", "macos", "ios")
        checks = dict(self.PASSED, flutter_host_tests="failed")
        campaign = {"status": "failed", "shared_checks": checks, "lanes": {
            lane: {"status": "skipped-failed", "publication": "not-attempted",
                   "stage": "shared-gate", "reason": reason} for lane in lanes
        }}
        output = release_next.report(campaign)
        self.assertEqual(output.count(reason), 1)
        for check, verdict in checks.items():
            self.assertIn(f"{check}={verdict}", output)
        for lane in lanes:
            row = next(line for line in output.splitlines() if line.lstrip().startswith(lane + " "))
            self.assertTrue(row.endswith(" shared gate"), row)
            self.assertLess(output.index(reason), output.index(row))

    def test_main_does_not_distribute_when_the_gate_did_not_pass(self):
        source = (ROOT / "scripts/release_next.py").read_text()
        gate = source.index("blocker = shared_gate_blocker(campaign)")
        call = source.index("steps = distribute(plan, commit, campaign, artifact_dir)")
        self.assertLess(gate, call)
        self.assertIn("return 1", source[gate:call])


if __name__ == "__main__":
    unittest.main()
