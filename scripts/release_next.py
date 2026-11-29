#!/usr/bin/env python3
"""Release the next patch everywhere with one command.

``./release.sh`` (no arguments) runs this. In order, and stopping at the first
failure:

1. plan     pick the next patch from remote tags, fdroid/version.properties on
            origin/main and Play's latest consumed version code
2. prep     open and merge a PR with the version marker and store changelogs
            (skipped when origin/main already carries the identity)
3. prepare  ``release_platform_lanes.py --prepare``: build and verify each lane
4. publish  ``release_platform_lanes.py --publish``: publish verified lanes once
5. report   print where each lane went and why any lane was skipped

Preparation and publication stay two separately verified phases; this script
only stops chaining them by hand. An ambiguous remote write is never retried.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[1]
REPO = os.environ.get("GITHUB_RELEASE_REPO", "TrebuchetDynamics/flutter-fractal-forge")
CHANGELOGS = "fastlane/metadata/android/en-US/changelogs"
MARKER = "fdroid/version.properties"
PLAY_NOTES_LIMIT = 500
ABI_SUFFIXES = ("1", "2", "3")

Runner = Callable[..., subprocess.CompletedProcess]


def _run(args: list[str], *, input: str | None = None, check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(args, cwd=ROOT, input=input, text=True, capture_output=True, check=check)


@dataclass
class Plan:
    version: str
    build: int
    base_commit: str
    needs_prep: bool
    notes: str
    sources: dict = field(default_factory=dict)

    def describe(self) -> str:
        lines = [f"next release: {self.version} (build {self.build})",
                 f"  from origin/main {self.base_commit[:8]}",
                 "  version sources: " + ", ".join(f"{k}={v}" for k, v in self.sources.items()),
                 f"  prep PR: {'needed' if self.needs_prep else 'not needed (origin/main already carries it)'}",
                 f"  store notes ({len(self.notes)} chars): {self.notes}"]
        return "\n".join(lines)


class Release:
    def __init__(self, run: Runner = _run, play_status: Callable[[], dict] | None = None):
        self.run = run
        self.play_status = play_status or self._play_status

    # ---- read-only helpers -------------------------------------------------
    def git(self, *args: str) -> str:
        return self.run(["git", *args]).stdout.strip()

    def _play_status(self) -> dict:
        result = self.run(["scripts/ci/play-status.sh"])
        return json.loads(result.stdout)

    def remote_tag_builds(self) -> list[int]:
        out = self.git("ls-remote", "--tags", "origin", "v*")
        builds = []
        for line in out.splitlines():
            match = re.search(r"refs/tags/v(\d+)\.(\d+)\.(\d+)$", line)
            if match:
                builds.append(int(match.group(3)))
        return builds

    def marker_on_main(self) -> tuple[str, int]:
        text = self.git("show", f"origin/main:{MARKER}")
        values = dict(line.split("=", 1) for line in text.splitlines() if "=" in line and not line.startswith("#"))
        name, code = values["versionName"], int(values["versionCode"])
        if name.rsplit(".", 1)[-1] != str(code):
            raise RuntimeError(f"{MARKER} on origin/main is inconsistent: {name} vs {code}")
        return name, code

    def release_notes(self) -> str:
        """Merged PR titles on main since the last release prep, as one short line."""
        log = self.git("log", "--first-parent", "--format=%s%x1f%b%x1e", "origin/main", "-200")
        titles: list[str] = []
        for record in log.split("\x1e"):
            if not record.strip():
                continue
            subject, _, body = record.strip().partition("\x1f")
            title = body.strip().splitlines()[0] if subject.startswith("Merge pull request") and body.strip() else subject
            if title.startswith("chore(release): prepare"):
                break
            if not re.match(r"(chore|docs|test|ci)(\(|:)", title) and not subject.startswith("Merge main"):
                titles.append(title.rstrip("."))
        if not titles:
            return "Maintenance and stability improvements."
        text = "What's new: " + "; ".join(reversed(titles)) + "."
        if len(text) > PLAY_NOTES_LIMIT:
            text = text[: PLAY_NOTES_LIMIT - 1].rsplit(";", 1)[0].rstrip() + "."
        return text

    def plan(self, version: str | None = None, notes: str | None = None) -> Plan:
        self.git("fetch", "--quiet", "origin", "main", "--tags")
        base = self.git("rev-parse", "origin/main")
        marker_name, marker_code = self.marker_on_main()
        tags = self.remote_tag_builds()
        play = int(self.play_status().get("latestVersionCode") or 0)
        sources = {"tag": max(tags, default=0), "marker": marker_code, "play": play}
        if version:
            if not re.fullmatch(r"\d+\.\d+\.[1-9]\d*", version):
                raise ValueError("--version must be X.Y.Z")
            build = int(version.rsplit(".", 1)[1])
        else:
            build = max(sources.values()) + 1
            version = f"{marker_name.rsplit('.', 1)[0]}.{build}"
        needs_prep = marker_name != version
        return Plan(version, build, base, needs_prep, notes or self.release_notes(), sources)

    # ---- writes ------------------------------------------------------------
    def write_prep_files(self, plan: Plan, root: Path) -> list[str]:
        marker = root / MARKER
        text = marker.read_text()
        text = re.sub(r"^versionName=.*$", f"versionName={plan.version}", text, flags=re.M)
        text = re.sub(r"^versionCode=.*$", f"versionCode={plan.build}", text, flags=re.M)
        marker.write_text(text)
        changed = [MARKER]
        for suffix in ("", *ABI_SUFFIXES):
            path = root / CHANGELOGS / f"{plan.build}{suffix}.txt"
            path.write_text(plan.notes.rstrip() + "\n")
            changed.append(path.relative_to(root).as_posix())
        return changed

    def open_prep_pr(self, plan: Plan) -> dict | None:
        pulls = json.loads(self.run(["gh", "api", f"repos/{REPO}/pulls?state=open&base=main&per_page=100"]).stdout)
        title = f"chore(release): prepare {plan.version}"
        matches = [p for p in pulls if p.get("title") == title]
        if len(matches) > 1:
            raise RuntimeError(f"{len(matches)} open PRs are titled '{title}'; close the extras first")
        return matches[0] if matches else None

    def merge_pr(self, number: int, head_sha: str) -> str:
        merged = json.loads(self.run(["gh", "api", "-X", "PUT", f"repos/{REPO}/pulls/{number}/merge",
                                      "-f", "merge_method=merge", "-f", f"sha={head_sha}"]).stdout)
        if not merged.get("merged"):
            raise RuntimeError(f"prep PR #{number} was not merged; nothing was published")
        self.git("fetch", "--quiet", "origin", "main")
        return merged["sha"]

    def open_and_merge_prep(self, plan: Plan) -> str:
        """Merge an open prep PR for this version, or open one; returns the merge commit."""
        existing = self.open_prep_pr(plan)
        if existing:
            print(f"merging existing prep PR #{existing['number']}", flush=True)
            return self.merge_pr(existing["number"], existing["head"]["sha"])
        branch = f"release/prep-{plan.version}"
        head = self.git("rev-parse", "--abbrev-ref", "HEAD")
        if self.git("status", "--porcelain"):
            raise RuntimeError("working tree is dirty; release from a clean checkout")
        self.git("switch", "--quiet", "-c", branch, "origin/main")
        try:
            changed = self.write_prep_files(plan, ROOT)
            self.git("add", "--", *changed)
            self.git("commit", "--quiet", "-m", f"chore(release): prepare {plan.version}\n\n{plan.notes}")
            commit = self.git("rev-parse", "HEAD")
            self.git("push", "--quiet", "-u", "origin", branch)
        finally:
            self.git("switch", "--quiet", head)
        body = (f"Release identity for **{plan.version} ({plan.build})**, opened by `./release.sh`.\n\n"
                f"Store notes:\n\n> {plan.notes}\n")
        pr = json.loads(self.run(["gh", "api", "-X", "POST", f"repos/{REPO}/pulls",
                                  "-f", f"title=chore(release): prepare {plan.version}",
                                  "-f", f"head={branch}", "-f", "base=main", "-f", f"body={body}"]).stdout)
        return self.merge_pr(pr["number"], commit)

    def checkout_release_commit(self, commit: str) -> None:
        if self.git("status", "--porcelain"):
            raise RuntimeError("working tree is dirty; release from a clean checkout")
        self.git("switch", "--quiet", "--detach", commit)

    def lanes(self, mode: str, plan: Plan, artifact_dir: Path) -> dict:
        campaign = artifact_dir / "campaign.json"
        result = self.run([sys.executable, "scripts/release_platform_lanes.py", "--best-effort",
                           f"--{mode}={plan.version}", f"--build-number={plan.build}",
                           f"--artifact-dir={artifact_dir}", f"--campaign-file={campaign}"], check=False)
        sys.stderr.write(result.stderr)
        if result.returncode not in (0,) and not campaign.exists():
            raise RuntimeError(f"lane {mode} failed before writing a campaign (exit {result.returncode})")
        return json.loads(campaign.read_text())


def load_dotenv(path: Path, environ: dict = os.environ) -> list[str]:
    """Load KEY=VALUE lines without overriding the shell; returns the keys set (never values)."""
    if not path.is_file():
        return []
    loaded = []
    for line in path.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.removeprefix("export ").split("=", 1)
        key, value = key.strip(), value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in "'\"":
            value = value[1:-1]
        if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", key) and key not in environ:
            environ[key] = value
            loaded.append(key)
    return loaded


def report(campaign: dict) -> str:
    rows = []
    for lane, row in sorted(campaign.get("lanes", {}).items()):
        reason = row.get("publication_reason") or row.get("reason") or ""
        rows.append(f"  {lane:13s} {row.get('status', '?'):20s} {row.get('publication', '?'):22s} {reason}")
    return "\n".join([f"campaign status: {campaign.get('status')}", *rows])


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dry-run", action="store_true", help="print the plan; write nothing")
    parser.add_argument("--version", help="release this X.Y.Z instead of the next patch (to finish a partial release)")
    parser.add_argument("--notes-file", type=Path, help="store notes to use instead of merged PR titles")
    args = parser.parse_args(argv)
    loaded = load_dotenv(ROOT / ".env")
    if loaded:
        print(f"loaded from .env: {', '.join(sorted(loaded))}", flush=True)
    release = Release()
    notes = args.notes_file.read_text().strip() if args.notes_file else None
    if notes and len(notes) > PLAY_NOTES_LIMIT:
        parser.error(f"notes are {len(notes)} characters; the store limit is {PLAY_NOTES_LIMIT}")
    plan = release.plan(args.version, notes)
    print(plan.describe(), flush=True)
    if args.dry_run:
        print("dry run: nothing was written", flush=True)
        return 0
    commit = release.open_and_merge_prep(plan) if plan.needs_prep else plan.base_commit
    release.checkout_release_commit(commit)
    artifact_dir = ROOT / "release-artifacts" / f"release-{plan.version}"
    artifact_dir.mkdir(parents=True, exist_ok=True)
    release.lanes("prepare", plan, artifact_dir)
    campaign = release.lanes("publish", plan, artifact_dir)
    print(report(campaign), flush=True)
    return 0 if campaign.get("status") in ("complete", "partial") else 1


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as error:
        print(f"release: {error}", file=sys.stderr)
        raise SystemExit(1)
