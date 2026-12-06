#!/usr/bin/env python3
"""Release the next patch everywhere with one command.

``./release.sh`` (no arguments) runs this. In order, and stopping at the first
failure:

1. plan     finish a version prepared on origin/main if its marker is ahead of
            both remote tags and Play, or pick the next patch
2. prep     open and merge a PR with the version marker and store changelogs
            (skipped when origin/main already carries the identity)
3. prepare  ``release_platform_lanes.py --prepare``: build and verify each lane
4. publish  ``release_platform_lanes.py --publish``: publish verified lanes once
            (Play, Cloudflare web, Linux to the GitHub release)
5. fdroid    build and sign the F-Droid reference APKs at the recipe path
6. github    tag and release with every artifact and the store notes
7. mr        update the fdroiddata MR recipe and comment (never a new MR)
8. report   print where everything went and why anything was skipped

Preparation and publication stay two separately verified phases; this script
only stops chaining them by hand. An ambiguous remote write is never retried.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import stat
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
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
    finishes_prepared: bool = False

    def describe(self) -> str:
        action = "finishing a prepared version" if self.finishes_prepared else "next release"
        lines = [f"{action}: {self.version} (build {self.build})",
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
        finishes_prepared = not version and marker_code > max(sources["tag"], play)
        if version:
            if not re.fullmatch(r"\d+\.\d+\.[1-9]\d*", version):
                raise ValueError("--version must be X.Y.Z")
            build = int(version.rsplit(".", 1)[1])
        elif finishes_prepared:
            version, build = marker_name, marker_code
        else:
            build = max(sources.values()) + 1
            version = f"{marker_name.rsplit('.', 1)[0]}.{build}"
        needs_prep = marker_name != version
        return Plan(version, build, base, needs_prep, notes or self.release_notes(), sources,
                    finishes_prepared=finishes_prepared)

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


def _free_port_base() -> str | None:
    """The first base from 41000 whose 100 ports are all free on loopback."""
    import socket
    for base in range(41000, 61000, 1000):
        held = []
        try:
            for port in range(base, base + 100):
                probe = socket.socket()
                held.append(probe)
                probe.bind(("127.0.0.1", port))
            return str(base)
        except OSError:
            continue
        finally:
            for probe in held:
                probe.close()
    return None


def local_defaults(root: Path = ROOT, environ: dict = os.environ, which: Callable = None) -> list[str]:
    """Fill the lane variables that this checkout and machine already determine.

    Only unset variables are filled, and only from a file or tool that exists.
    The device is not derived: ANDROID_DEVICE and ANDROID_DISPOSABLE_DEVICE are
    the owner's statement that a device may lose its data, so they come from
    the shell or .env. Returns the keys set (never values).
    """
    import base64
    import shutil
    which = which or shutil.which
    found: dict[str, str] = {}
    node24 = None
    play = root / "play-console-upload/play-service-account.json"
    if play.is_file():
        found["PLAY_SERVICE_ACCOUNT_JSON"] = str(play)
    properties = Path(environ.get("ANDROID_KEY_PROPERTIES_FILE") or root / "android/key.properties")
    if properties.is_file():
        found["ANDROID_KEY_PROPERTIES_FILE"] = str(properties)
        values = dict(line.split("=", 1) for line in properties.read_text().splitlines() if "=" in line)
        store = values.get("storeFile", "").strip()
        for keystore in (Path(store), properties.parent / "app" / store, properties.parent / store):
            if store and keystore.is_file():
                found["ANDROID_KEYSTORE_BASE64"] = base64.b64encode(keystore.read_bytes()).decode()
                break
    if not which(environ.get("FDROID_BIN", "fdroid")) and (root / "scripts/ci/fdroid-container.sh").is_file():
        found["FDROID_BIN"] = str(root / "scripts/ci/fdroid-container.sh")
    flutter = which(environ.get("FLUTTER_BIN", "flutter"))
    if flutter:
        found["FLUTTER_ROOT"] = str(Path(flutter).resolve().parents[1])
    if not re.fullmatch(r"[0-9]{4,5}", environ.get("AUTOWORK_PORT_BASE", "")):
        base = _free_port_base()
        if base:
            found["AUTOWORK_PORT_BASE"] = base
    # Playwright 1.59.1 hangs under Node 26 (the 1.1.132 browser journey ran into its
    # 30-minute limit); Node 24 passes. Prefer an installed Node 24 when PATH has a newer one.
    major = _node_major(which("node"))
    if major is not None and major > 24:
        nvm = Path(environ.get("NVM_DIR") or Path.home() / ".nvm") / "versions/node"
        candidates = sorted(nvm.glob("v24.*/bin/node"), key=lambda path: [int(n) for n in path.parts[-3][1:].split(".")])
        if candidates:
            environ["PATH"] = f"{candidates[-1].parent}{os.pathsep}{environ.get('PATH', '')}"
            node24 = "PATH (Node 24)"
    if "TMPDIR" not in environ:
        scratch = Path.home() / ".cache/fractal-forge-release/tmp"
        scratch.mkdir(parents=True, exist_ok=True, mode=0o700)
        scratch.chmod(0o700)
        found["TMPDIR"] = str(scratch)
    filled = [key for key, value in found.items() if not environ.get(key)]
    for key in filled:
        environ[key] = found[key]
    return filled + ([node24] if node24 else [])


def _node_major(node: str | None) -> int | None:
    if not node:
        return None
    try:
        version = subprocess.run([node, "--version"], capture_output=True, text=True, timeout=10).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    match = re.match(r"v(\d+)\.", version)
    return int(match.group(1)) if match else None


def lane_blockers(environ: dict = os.environ) -> list[str]:
    """Why a lane that this machine can build would be skipped, before anything is written."""
    # Check the shared scratch directory before host probes (adb can start a daemon).
    tmpdir = environ.get("TMPDIR")
    try:
        mode = Path(tmpdir).stat().st_mode if tmpdir else 0
    except OSError:
        mode = 0
    if not stat.S_ISDIR(mode) or stat.S_IMODE(mode) != 0o700:
        path = "(unset)" if tmpdir is None else "(empty)" if not tmpdir else repr(tmpdir)
        return [f"TMPDIR {path}: select an existing directory with mode 0700 (chmod 700)"]

    import release_platform_lanes as lanes

    blockers = [f"{lane}: {reason}" for lane in ("android_play", "fdroid", "web", "linux")
                if (reason := lanes._host_unavailable(lane))]
    device, disposable = environ.get("ANDROID_DEVICE"), environ.get("ANDROID_DISPOSABLE_DEVICE")
    if not device or device != disposable:
        blockers.append("android_play, fdroid: set ANDROID_DEVICE and ANDROID_DISPOSABLE_DEVICE to the same "
                        "dedicated test device (shell or .env); the device gate may erase its app data")
    if not re.fullmatch(r"[0-9]{4,5}", environ.get("AUTOWORK_PORT_BASE", "")):
        blockers.append("web, linux: AUTOWORK_PORT_BASE has no free block of 100 ports")
    import shutil
    major = _node_major(shutil.which("node", path=environ.get("PATH")))
    if major is None or major > 24:
        blockers.append(f"web: Node {major or 'is missing'}; the browser journey needs Node 24 or older first on PATH "
                        "(Playwright 1.59.1 hangs under Node 26)")
    if not (Path(environ.get("FLUTTER_ROOT", "")) / "bin/flutter").is_file():
        blockers.append("fdroid references: FLUTTER_ROOT is not the pinned Flutter SDK")
    return blockers


def report(campaign: dict) -> str:
    header = [f"campaign status: {campaign.get('status')}"]
    checks = campaign.get("shared_checks")
    if checks:
        header.append("shared checks: " + ", ".join(f"{name}={checks.get(name, 'missing')}" for name in SHARED_CHECKS))
    shared_reason = None
    rows = []
    for lane, row in sorted(campaign.get("lanes", {}).items()):
        reason = row.get("publication_reason") or row.get("reason") or ""
        if row.get("stage") == "shared-gate":
            shared_reason = shared_reason or reason
            reason = "shared gate"
        rows.append(f"  {lane:13s} {row.get('status', '?'):20s} {row.get('publication', '?'):22s} {reason}")
    if shared_reason:
        header.append(f"shared gate: {shared_reason}")
    return "\n".join([*header, *rows])


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dry-run", action="store_true", help="print the plan; write nothing")
    parser.add_argument("--version", help="release this X.Y.Z instead of the next patch (to finish a partial release)")
    parser.add_argument("--notes-file", type=Path, help="store notes to use instead of merged PR titles")
    parser.add_argument("--allow-skipped-lanes", action="store_true",
                        help="release although a lane this machine could build will be skipped")
    args = parser.parse_args(argv)
    loaded = load_dotenv(ROOT / ".env")
    if loaded:
        print(f"loaded from .env: {', '.join(sorted(loaded))}", flush=True)
    filled = local_defaults()
    if filled:
        print(f"set from this checkout and machine: {', '.join(sorted(filled))}", flush=True)
    blockers = lane_blockers()
    for blocker in blockers:
        print(f"would be skipped: {blocker}", flush=True)
    # TMPDIR is shared by every lane, and planning itself can write (git fetch, Play edit).
    if any(blocker.startswith("TMPDIR ") for blocker in blockers):
        if args.dry_run:
            print("dry run: nothing was written", flush=True)
            return 0
        print("release: fix TMPDIR before releasing; nothing was written", file=sys.stderr)
        return 1
    if blockers and not args.dry_run and not args.allow_skipped_lanes:
        print("release: fix the lines above, or pass --allow-skipped-lanes; nothing was written", file=sys.stderr)
        return 1
    release = Release()
    notes = args.notes_file.read_text().strip() if args.notes_file else None
    if notes and len(notes) > PLAY_NOTES_LIMIT:
        parser.error(f"notes are {len(notes)} characters; the store limit is {PLAY_NOTES_LIMIT}")
    plan = release.plan(args.version, notes)
    print(plan.describe(), flush=True)
    if args.dry_run:
        print("dry run: nothing was written", flush=True)
        return 0
    try:
        start_branch = release.git("symbolic-ref", "--quiet", "HEAD").removeprefix("refs/heads/")
    except subprocess.CalledProcessError as error:
        if error.returncode != 1:  # Git uses 1 for a detached HEAD.
            raise
        start_branch = None

    try:
        commit = release.open_and_merge_prep(plan) if plan.needs_prep else plan.base_commit
        release.checkout_release_commit(commit)
        artifact_dir = ROOT / "release-artifacts" / f"release-{plan.version}"
        artifact_dir.mkdir(parents=True, exist_ok=True)
        release.lanes("prepare", plan, artifact_dir)
        campaign = release.lanes("publish", plan, artifact_dir)
        print(report(campaign), flush=True)
        blocker = shared_gate_blocker(campaign)
        if blocker:
            print(f"release-wide steps not run: {blocker}; nothing release-wide was published", flush=True)
            return 1
        steps = distribute(plan, commit, campaign, artifact_dir)
        print(report_steps(steps), flush=True)
        lanes_ok = campaign.get("status") in ("complete", "partial")
        return 0 if lanes_ok and all(s["status"] in ("published", "skipped") for s in steps.values()) else 1
    finally:
        if start_branch is not None:
            try:
                # Hooks and checkout filters can block, even though switching is local.
                release.run(["timeout", "--verbose", "--kill-after=5s", "60s", "git", "switch",
                             "--quiet", "--no-guess", "--no-overwrite-ignore", "--", start_branch])
            except (OSError, subprocess.CalledProcessError) as error:
                reason = getattr(error, "stderr", None) or str(error)
                print(f"release: could not restore branch '{start_branch}': {' '.join(reason.splitlines())}",
                      file=sys.stderr)


SHARED_CHECKS = ("source_integrity", "privacy_policy", "flutter_analyze", "flutter_host_tests")


def shared_gate_blocker(campaign: dict) -> str | None:
    """Why the release-wide steps must not run, or None when the shared gate passed.

    The tag, the GitHub release and the fdroiddata MR update are public and are not
    undone, so they need the same shared gate as every lane: all four checks passed
    and the gate completed.
    """
    checks = campaign.get("shared_checks") or {}
    bad = [f"{name}={checks.get(name, 'missing')}" for name in SHARED_CHECKS if checks.get(name) != "passed"]
    if bad:
        return "shared gate did not pass (" + ", ".join(bad) + ")"
    # The checks can all pass before a stage log write fails and stops the gate.
    if any(row.get("stage") == "shared-gate" for row in campaign.get("lanes", {}).values()):
        return "shared gate did not complete"
    return None


def _verified_paths(campaign: dict, lane: str) -> list[Path]:
    row = campaign.get("lanes", {}).get(lane, {})
    if row.get("status") != "verified":
        return []
    return [Path(a["path"]) for a in row.get("artifacts", [])]


def distribute(plan: Plan, commit: str, campaign: dict, artifact_dir: Path,
               run: Runner | None = None) -> dict[str, dict]:
    """F-Droid references, GitHub and the fdroiddata MR, each recorded separately."""
    import release_distribute as dist
    import release_fdroid_mr
    import release_platform_lanes as lanes

    sh = run or (lambda args, **kw: subprocess.run(args, cwd=ROOT, text=True, capture_output=True, **kw))
    identity = {"version": plan.version, "build_number": str(plan.build), "commit": commit}
    steps: dict[str, dict] = {}
    refs_dir, meta_dir = artifact_dir / "fdroid-references", artifact_dir / "fdroid-metadata"
    abis = ("armeabi-v7a", "arm64-v8a", "x86_64")
    refs = [refs_dir / f"fractal-forge-android-{abi}-v{plan.version}.apk" for abi in abis]

    build = sh(["bash", "scripts/build-fdroid-references.sh", f"--version={plan.version}",
                f"--build-number={plan.build}", f"--commit={commit}", f"--output-dir={refs_dir}"])
    meta = sh(["bash", "scripts/build-fdroid.sh", f"--version={plan.version}", f"--build-number={plan.build}",
               f"--commit={commit}", "--metadata-only", f"--output-dir={meta_dir}"])
    bundle = meta_dir / f"fractal-forge-fdroiddata-v{plan.version}.tar.gz"
    if build.returncode or not all(p.is_file() for p in refs):
        steps["fdroid-references"] = {"status": "failed", "reason": (build.stderr or build.stdout)[-400:]}
    elif meta.returncode or not bundle.is_file():
        steps["fdroid-references"] = {"status": "failed", "reason": "recipe rendering failed: " + meta.stderr[-300:]}
    else:
        steps["fdroid-references"] = {"status": "published", "reason": "built, signed and signature-checked"}

    files = [*_verified_paths(campaign, "linux"), *_verified_paths(campaign, "web")]
    if steps["fdroid-references"]["status"] == "published":
        files += [*refs, bundle]
    if not files:
        steps["github"] = {"status": "failed", "reason": "no verified release files"}
        steps["fdroid-mr"] = {"status": "skipped", "reason": "no GitHub release to point at"}
        return steps
    files.append(dist.write_checksums(files, artifact_dir / "SHA256SUMS"))
    record = dist.asset_record(identity, files)
    record["notes"] = plan.notes

    github = lanes.publish_once(record, lanes._github_write, lanes._github_readback)
    if github["publication"] == "published":
        try:
            dist.set_github_notes(plan.version, plan.notes)
        except RuntimeError as error:
            github["publication_reason"] = f"published; notes not updated: {error}"
    steps["github"] = {"status": github["publication"], "reason": github.get("publication_reason", "")}

    has_refs = steps["fdroid-references"]["status"] == "published"
    if github["publication"] != "published" or not has_refs:
        steps["fdroid-mr"] = {"status": "skipped",
                              "reason": "needs the signed references on a confirmed GitHub release"}
        return steps
    import tarfile
    with tarfile.open(bundle) as archive:
        member = next(m for m in archive.getmembers() if m.name.endswith(release_fdroid_mr.RECIPE_PATH))
        recipe = archive.extractfile(member).read().decode()
    digests = {p.name: dist.sha256_file(p) for p in refs}
    try:
        outcome = release_fdroid_mr.FdroidMr().update(plan.version, plan.build, commit, recipe, digests)
        steps["fdroid-mr"] = {"status": "published", "reason": json.dumps(outcome)}
    except RuntimeError as error:
        steps["fdroid-mr"] = {"status": "failed", "reason": str(error)}
    return steps


def report_steps(steps: dict[str, dict]) -> str:
    return "\n".join(["release-wide steps:", *(f"  {name:18s} {row['status']:22s} {row.get('reason', '')}"
                                              for name, row in steps.items())])


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as error:
        print(f"release: {error}", file=sys.stderr)
        raise SystemExit(1)
