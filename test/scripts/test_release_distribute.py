"""Release asset records and fdroiddata MR writer: no network, no publication."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import release_distribute as dist  # noqa: E402
import release_fdroid_mr as mr  # noqa: E402

COMMIT = "a" * 40


def done(args, out="", code=0, err=""):
    return subprocess.CompletedProcess(args, code, out, err)


class AssetRecordTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.asset = Path(self.tmp.name) / "fractal-forge-linux-x64-v1.1.130.tar.gz"
        self.asset.write_bytes(b"linux")
        self.record = dist.asset_record({"version": "1.1.130", "build_number": "130", "commit": COMMIT},
                                        [self.asset])

    def tearDown(self):
        self.tmp.cleanup()

    def test_duplicate_asset_names_are_rejected(self):
        with self.assertRaises(ValueError):
            dist.asset_record(self.record["identity"], [self.asset, self.asset])

    def test_checksums_list_every_file(self):
        target = dist.write_checksums([self.asset], Path(self.tmp.name) / "SHA256SUMS")
        self.assertEqual(target.read_text(), f"{hashlib.sha256(b'linux').hexdigest()}  {self.asset.name}\n")


class FdroidMrTest(unittest.TestCase):
    def fake(self, state="opened", notes=(), recipe_now="old: 1\n", clone_ok=True):
        calls, posted = [], []

        def run(args, **kwargs):
            calls.append(list(args))
            if args[:2] == ["glab", "api"]:
                endpoint = args[2]
                if endpoint.endswith("/notes") and "-X" in args:
                    posted.append(args[-1])
                    return done(args, "{}")
                if "/notes" in endpoint:
                    bodies = [{"body": b} for b in (*notes, *[p.removeprefix("body=") for p in posted])]
                    return done(args, json.dumps(bodies))
                if "/merge_requests/" in endpoint:
                    return done(args, json.dumps({"state": state, "source_project_id": 7,
                                                  "source_branch": "new-app"}))
                if endpoint == "projects/7":
                    return done(args, json.dumps({"http_url_to_repo": "https://gitlab.com/fork/fdroiddata.git"}))
            if "clone" in args:
                if not clone_ok:
                    return done(args, "", 128, "denied")
                work = Path(args[-1])
                (work / "metadata").mkdir(parents=True)
                (work / mr.RECIPE_PATH).write_text(recipe_now)
            return done(args)
        return mr.FdroidMr(run=run), calls, posted

    def test_updates_recipe_pushes_and_comments_once(self):
        client, calls, posted = self.fake()
        result = client.update("1.1.130", 130, COMMIT, "new: 1\n", {"a.apk": "f" * 64})
        self.assertEqual(result, {"mr": mr.MR_IID, "branch": "new-app", "recipe_pushed": True,
                                  "comment_posted": True})
        push = next(c for c in calls if "push" in c)
        self.assertEqual(push[-1], "HEAD:new-app")
        self.assertNotIn("--force", push)
        self.assertEqual(len(posted), 1)
        self.assertIn(mr.marker("1.1.130"), posted[0])
        self.assertFalse(any("merge_requests" in c[2] and c[-1].endswith("/merge") for c in calls if len(c) > 2))

    def test_rerun_with_same_recipe_and_comment_writes_nothing(self):
        client, calls, posted = self.fake(notes=[mr.marker("1.1.130")], recipe_now="new: 1\n")
        result = client.update("1.1.130", 130, COMMIT, "new: 1\n", {})
        self.assertFalse(result["recipe_pushed"] or result["comment_posted"])
        self.assertFalse(any("push" in c for c in calls))
        self.assertEqual(posted, [])

    def test_closed_mr_is_never_updated(self):
        client, calls, _ = self.fake(state="merged")
        with self.assertRaises(RuntimeError):
            client.update("1.1.130", 130, COMMIT, "new: 1\n", {})
        self.assertFalse(any("clone" in c for c in calls))

    def test_never_opens_a_new_merge_request(self):
        client, calls, _ = self.fake()
        client.update("1.1.130", 130, COMMIT, "new: 1\n", {})
        self.assertFalse(any(c[:2] == ["glab", "api"] and c[2].endswith("/merge_requests") and "-X" in c
                             for c in calls))


if __name__ == "__main__":
    unittest.main()
