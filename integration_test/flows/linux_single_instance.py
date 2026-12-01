#!/usr/bin/env python3
"""Smoke-test a built Linux bundle (requires Xvfb, D-Bus, xwininfo and pgrep).

From the repository root:
  timeout 45 xvfb-run -a dbus-run-session -- python3 \
    integration_test/flows/linux_single_instance.py \
    build/linux/x64/release/bundle/flutter_fractals
"""

import os
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
import time


if (len(sys.argv) != 2 or not os.environ.get("DISPLAY")
        or not os.environ.get("DBUS_SESSION_BUS_ADDRESS")):
    sys.exit(__doc__)
binary = Path(sys.argv[1]).resolve(strict=True)


def windows():
    tree = subprocess.check_output(["xwininfo", "-root", "-tree"], text=True, timeout=5)
    return re.findall(r'^\s*(0x[0-9a-f]+) "flutter_fractals":', tree, re.MULTILINE)


def observe_until(condition, seconds):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if condition():
            return
        time.sleep(0.1)


with TemporaryDirectory(prefix="fractal-forge-single-instance-") as scratch:
    env = dict(os.environ, GDK_BACKEND="x11", LIBGL_ALWAYS_SOFTWARE="1")
    for directory in ("CONFIG", "CACHE", "DATA", "STATE"):
        env[f"XDG_{directory}_HOME"] = str(Path(scratch) / directory.lower())
    with subprocess.Popen([binary], env=env) as first:
        try:
            observe_until(lambda: windows() or first.poll() is not None, 20)
            original = windows()
            if len(original) != 1 or first.poll() is not None:
                sys.exit(f"First launch did not open one window: {original}; exit={first.poll()}")
            with subprocess.Popen([binary], env=env) as second:
                try:
                    observe_until(lambda: second.poll() is not None or len(windows()) > 1, 10)
                    current = windows()
                    result = subprocess.run(
                        ["pgrep", "-cfx", "-P", str(os.getpid()), re.escape(str(binary))],
                        capture_output=True, text=True, timeout=5,
                    )
                    if result.returncode not in (0, 1):  # 1 means no matches.
                        sys.exit(f"pgrep failed: {result.stderr}")
                    count = result.stdout.strip()
                    print(f"pgrep -c={count}; windows before={original}, after={current}; "
                          f"original PID={first.pid}; second exit={second.poll()}")
                    if (count != "1" or current != original or first.poll() is not None
                            or second.poll() != 0):
                        sys.exit("Expected one bundle process and the original window after relaunch.")
                finally:
                    if second.poll() is None:
                        second.kill()
        finally:
            if first.poll() is None:
                first.kill()
