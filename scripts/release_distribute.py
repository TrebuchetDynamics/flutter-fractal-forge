"""Release-wide GitHub and GitLab publication for ./release.sh.

Both destinations get the same files: the signed F-Droid reference APKs (which
F-Droid's recipe downloads as ``fractal-forge-android-<abi>-v<version>.apk``),
the Linux and web archives, the fdroiddata archive and SHA256SUMS. Each write
goes through ``release_platform_lanes.publish_once``: read the remote first,
write once, read back, never retry an ambiguous write.
"""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import tempfile
from pathlib import Path
from typing import Any, Callable
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
GITLAB_PROJECT = os.environ.get("GITLAB_RELEASE_PROJECT", "TrebuchetDynamics/flutter-fractal-forge")
GITLAB_REMOTE = os.environ.get("GITLAB_RELEASE_REMOTE", "gitlab")
# Use glab's stored token for git over HTTPS; the plain stored credential was rejected in 1.1.127.
GLAB_GIT = ["git", "-c", "credential.helper=", "-c", "credential.helper=!glab auth git-credential"]

Run = Callable[..., subprocess.CompletedProcess]


def _run(args: list[str], **kwargs: Any) -> subprocess.CompletedProcess:
    kwargs.setdefault("capture_output", True)
    kwargs.setdefault("text", True)
    return subprocess.run(args, cwd=ROOT, **kwargs)


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def asset_record(identity: dict[str, str], paths: list[Path]) -> dict[str, Any]:
    """A verified lane-shaped record that publish_once accepts."""
    artifacts = [{"name": p.name, "path": str(p), "sha256": sha256_file(p), "bytes": p.stat().st_size}
                 for p in paths]
    names = [a["name"] for a in artifacts]
    if len(set(names)) != len(names):
        raise ValueError(f"duplicate release asset names: {names}")
    return {"status": "verified", "identity": identity, "artifacts": artifacts}


def write_checksums(paths: list[Path], target: Path) -> Path:
    target.write_text("".join(f"{sha256_file(p)}  {p.name}\n" for p in sorted(paths, key=lambda p: p.name)))
    return target


class GitLab:
    def __init__(self, run: Run = _run, project: str = GITLAB_PROJECT, remote: str = GITLAB_REMOTE):
        self.run, self.project, self.remote = run, project, remote
        self.api_project = quote(project, safe="")

    def api(self, endpoint: str) -> Any:
        result = self.run(["glab", "api", endpoint, "--hostname", "gitlab.com"])
        if result.returncode:
            message = (result.stderr or result.stdout or "").lower()
            if "404" in message or "not found" in message:
                return None
            raise RuntimeError(f"GitLab API read failed: {endpoint}")
        return json.loads(result.stdout)

    def tag_commit(self, tag: str) -> str | None:
        data = self.api(f"projects/{self.api_project}/repository/tags/{quote(tag, safe='')}")
        return data["commit"]["id"] if data else None

    def readback(self, record: dict[str, Any], publication: Any) -> dict[str, Any] | None:
        version, commit = record["identity"]["version"], record["identity"]["commit"]
        tag = f"v{version}"
        tagged = self.tag_commit(tag)
        if tagged is not None and tagged != commit:
            return {"found": False, "conflict": True,
                    "publication_reason": f"GitLab tag {tag} points to {tagged[:12]}, not {commit[:12]}"}
        release = self.api(f"projects/{self.api_project}/releases/{quote(tag, safe='')}")
        if tagged is None or release is None:
            return {"found": False}
        links = {link["name"]: link for link in release.get("assets", {}).get("links", [])}
        for artifact in record["artifacts"]:
            link = links.get(artifact["name"])
            if link is None:
                return {"found": False}
            with tempfile.TemporaryDirectory(prefix="release-gitlab-readback-") as directory:
                target = Path(directory) / artifact["name"]
                download = self.run(["curl", "-fsSL", "--max-time", "300", "-o", str(target),
                                     link.get("direct_asset_url") or link["url"]])
                if download.returncode or not target.is_file() or sha256_file(target) != artifact["sha256"]:
                    return None
        return {"found": True, "tag": tag, "verified_assets": sorted(links)}

    def write(self, record: dict[str, Any]) -> dict[str, Any]:
        version, commit = record["identity"]["version"], record["identity"]["commit"]
        tag = f"v{version}"
        # Fast-forward only: git refuses a non-fast-forward push without --force.
        for refspec in (f"{commit}:refs/heads/main", f"{commit}:refs/tags/{tag}"):
            push = self.run([*GLAB_GIT, "push", self.remote, refspec])
            if push.returncode:
                raise RuntimeError(f"push to {self.remote} failed for {refspec.split(':')[1]}: {push.stderr[-300:]}")
        paths = [a["path"] for a in record["artifacts"]]
        release = self.api(f"projects/{self.api_project}/releases/{quote(tag, safe='')}")
        if release is None:
            notes = record.get("notes") or f"Fractal Forge {version}"
            create = self.run(["glab", "release", "create", tag, *paths, "--repo", self.project,
                               "--name", f"Fractal Forge {version}", "--notes", notes, "--ref", commit])
            if create.returncode:
                raise RuntimeError(f"glab release create failed: {create.stderr[-300:]}")
        else:
            existing = {link["name"] for link in release.get("assets", {}).get("links", [])}
            missing = [p for p in paths if Path(p).name not in existing]
            if missing:
                upload = self.run(["glab", "release", "upload", tag, *missing, "--repo", self.project])
                if upload.returncode:
                    raise RuntimeError(f"glab release upload failed: {upload.stderr[-300:]}")
        return {"tag": tag}


def set_github_notes(version: str, notes: str, run: Run = _run) -> None:
    """Replace the generic notes the lanes publisher writes; editing notes is idempotent."""
    result = run(["gh", "release", "edit", f"v{version}", "--notes", notes])
    if result.returncode:
        raise RuntimeError(f"gh release edit failed: {result.stderr[-300:]}")
