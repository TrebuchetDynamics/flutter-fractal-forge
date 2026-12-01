"""GitLab release and fdroiddata MR writers: no network, no publication."""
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


class GitLabTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.asset = Path(self.tmp.name) / "fractal-forge-linux-x64-v1.1.130.tar.gz"
        self.asset.write_bytes(b"linux")
        self.record = dist.asset_record({"version": "1.1.130", "build_number": "130", "commit": COMMIT},
                                        [self.asset])

    def tearDown(self):
        self.tmp.cleanup()

    def fake(self, tag_commit=None, release=None, download=b"linux"):
        calls = []

        def run(args, **kwargs):
            calls.append(list(args))
            if args[:2] == ["glab", "api"]:
                endpoint = args[2]
                if "/repository/tags/" in endpoint:
                    return done(args, json.dumps({"commit": {"id": tag_commit}})) if tag_commit else \
                        done(args, "", 1, "404 Not Found")
                if "/releases/" in endpoint:
                    return done(args, json.dumps(release)) if release else done(args, "", 1, "404 Not Found")
            if args[0] == "curl":
                Path(args[args.index("-o") + 1]).write_bytes(download)
                return done(args)
            return done(args)
        return dist.GitLab(run=run), calls

    def test_absent_release_reads_as_not_found(self):
        gitlab, _ = self.fake()
        self.assertEqual(gitlab.readback(self.record, None), {"found": False})

    def test_tag_on_another_commit_is_a_conflict(self):
        gitlab, _ = self.fake(tag_commit="b" * 40)
        self.assertTrue(gitlab.readback(self.record, None)["conflict"])

    def test_found_only_when_every_asset_hash_matches(self):
        release = {"assets": {"links": [{"name": self.asset.name, "url": "https://x/" + self.asset.name}]}}
        gitlab, _ = self.fake(tag_commit=COMMIT, release=release)
        self.assertTrue(gitlab.readback(self.record, None)["found"])
        gitlab, _ = self.fake(tag_commit=COMMIT, release=release, download=b"tampered")
        self.assertIsNone(gitlab.readback(self.record, None))

    def test_write_fast_forwards_main_pushes_tag_and_creates_release(self):
        gitlab, calls = self.fake()
        gitlab.write(self.record)
        pushes = [c for c in calls if "push" in c]
        self.assertEqual([c[-1] for c in pushes], [f"{COMMIT}:refs/heads/main", f"{COMMIT}:refs/tags/v1.1.130"])
        self.assertTrue(all("--force" not in c and "-f" not in c[c.index("push"):] for c in pushes))
        self.assertTrue(all("credential.helper=!glab auth git-credential" in c for c in pushes))
        create = next(c for c in calls if c[:3] == ["glab", "release", "create"])
        self.assertIn(str(self.asset), create)
        self.assertEqual(create[create.index("--ref") + 1], COMMIT)

    def test_write_uploads_only_missing_assets_to_an_existing_release(self):
        other = Path(self.tmp.name) / "SHA256SUMS"
        other.write_text("x")
        record = dist.asset_record(self.record["identity"], [self.asset, other])
        release = {"assets": {"links": [{"name": self.asset.name, "url": "u"}]}}
        gitlab, calls = self.fake(tag_commit=COMMIT, release=release)
        gitlab.write(record)
        upload = next(c for c in calls if c[:3] == ["glab", "release", "upload"])
        self.assertIn(str(other), upload)
        self.assertNotIn(str(self.asset), upload)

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
