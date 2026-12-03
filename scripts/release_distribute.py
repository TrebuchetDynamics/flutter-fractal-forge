"""Release-wide GitHub publication for ./release.sh.

The GitHub release gets these files: the signed F-Droid reference APKs (which
F-Droid's recipe downloads as ``fractal-forge-android-<abi>-v<version>.apk``),
the Linux and web archives, the fdroiddata archive and SHA256SUMS. Each write
goes through ``release_platform_lanes.publish_once``: read the remote first,
write once, read back, never retry an ambiguous write.
"""
from __future__ import annotations

import hashlib
import subprocess
from pathlib import Path
from typing import Any, Callable

ROOT = Path(__file__).resolve().parents[1]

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


def set_github_notes(version: str, notes: str, run: Run = _run) -> None:
    """Replace the generic notes the lanes publisher writes; editing notes is idempotent."""
    result = run(["gh", "release", "edit", f"v{version}", "--notes", notes])
    if result.returncode:
        raise RuntimeError(f"gh release edit failed: {result.stderr[-300:]}")
