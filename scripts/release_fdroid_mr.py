"""Update the open fdroiddata merge request with a new release's recipe.

Policy (docs/engineering/release/FDROID.md): update the existing MR in place;
never open a duplicate MR and never merge. The recipe comes from
scripts/build-fdroid.sh, the same template that is checked against the MR, and
F-Droid downloads the signed references from the GitHub release, so this runs
only after that release is read back.
"""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path
from typing import Any, Callable
from urllib.parse import quote

UPSTREAM = os.environ.get("FDROID_UPSTREAM_PROJECT", "fdroid/fdroiddata")
MR_IID = int(os.environ.get("FDROID_MR_IID", "46920"))
APP_ID = "com.trebuchetdynamics.fractal.forge"
RECIPE_PATH = f"metadata/{APP_ID}.yml"
GLAB_GIT = ["git", "-c", "credential.helper=", "-c", "credential.helper=!glab auth git-credential"]

Run = Callable[..., subprocess.CompletedProcess]


def _run(args: list[str], **kwargs: Any) -> subprocess.CompletedProcess:
    kwargs.setdefault("capture_output", True)
    kwargs.setdefault("text", True)
    return subprocess.run(args, **kwargs)


def marker(version: str) -> str:
    return f"<!-- release:{version} -->"


def comment_body(version: str, build: int, commit: str, references: dict[str, str]) -> str:
    codes = "/".join(f"{build}{i}" for i in (1, 2, 3))
    lines = [marker(version),
             f"Updated this MR to **{version}** (version codes {codes}, commit `{commit}`, tag `v{version}`).",
             "",
             f"Reference APKs are on the GitHub release (https://github.com/TrebuchetDynamics/flutter-fractal-forge/"
             f"releases/tag/v{version}), built at the recipe path `/tmp/fractal-forge-reproducible` and signed with "
             "the key in `AllowedAPKSigningKeys`. For each ABI, `apksigcopier compare` confirmed the reference "
             "signature copies onto the matching unsigned build:",
             "", "```"]
    lines += [f"{digest}  {name}" for name, digest in sorted(references.items())]
    lines += ["```", "", "Could a maintainer please run the pipeline?"]
    return "\n".join(lines)


class FdroidMr:
    def __init__(self, run: Run = _run, upstream: str = UPSTREAM, iid: int = MR_IID):
        self.run, self.iid = run, iid
        self.upstream = quote(upstream, safe="")

    def api(self, endpoint: str, *extra: str) -> Any:
        result = self.run(["glab", "api", endpoint, "--hostname", "gitlab.com", *extra])
        if result.returncode:
            raise RuntimeError(f"GitLab API call failed: {endpoint}")
        return json.loads(result.stdout)

    def source(self) -> tuple[str, str]:
        """(fork clone URL, branch) of the MR; refuses a closed or merged MR."""
        mr = self.api(f"projects/{self.upstream}/merge_requests/{self.iid}")
        if mr.get("state") != "opened":
            raise RuntimeError(f"fdroiddata !{self.iid} is {mr.get('state')}; not updating it")
        fork = self.api(f"projects/{mr['source_project_id']}")
        return fork["http_url_to_repo"], mr["source_branch"]

    def has_comment(self, version: str) -> bool:
        notes = self.api(f"projects/{self.upstream}/merge_requests/{self.iid}/notes?sort=desc&per_page=100")
        return any(marker(version) in (note.get("body") or "") for note in notes)

    def update(self, version: str, build: int, commit: str, recipe: str, references: dict[str, str]) -> dict:
        url, branch = self.source()
        with tempfile.TemporaryDirectory(prefix="fdroiddata-") as tmp:
            work = Path(tmp) / "fdroiddata"
            clone = self.run([*GLAB_GIT, "clone", "--quiet", "--depth", "1", "--branch", branch, url, str(work)])
            if clone.returncode:
                raise RuntimeError(f"could not clone the MR branch {branch}: {clone.stderr[-300:]}")
            target = work / RECIPE_PATH
            pushed = False
            if not target.is_file() or target.read_text() != recipe:
                target.write_text(recipe)
                for args in (["add", RECIPE_PATH],
                             ["commit", "--quiet", "-m",
                              f"Fractal Forge: update to {version} ({build}1/{build}2/{build}3)"]):
                    step = self.run(["git", "-C", str(work), *args])
                    if step.returncode:
                        raise RuntimeError(f"git {args[0]} failed in fdroiddata clone: {step.stderr[-300:]}")
                push = self.run([*GLAB_GIT, "-C", str(work), "push", "--quiet", "origin", f"HEAD:{branch}"])
                if push.returncode:
                    raise RuntimeError(f"push to the MR branch failed (not retried): {push.stderr[-300:]}")
                pushed = True
        commented = False
        if not self.has_comment(version):
            body = comment_body(version, build, commit, references)
            self.api(f"projects/{self.upstream}/merge_requests/{self.iid}/notes", "-X", "POST", "-f", f"body={body}")
            commented = True
        if not self.has_comment(version):
            raise RuntimeError("MR comment was not found after posting it; check !%d by hand" % self.iid)
        return {"mr": self.iid, "branch": branch, "recipe_pushed": pushed, "comment_posted": commented}
