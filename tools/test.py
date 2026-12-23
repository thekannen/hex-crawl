"""Run the Godot 3.0 test suite and the Python tests.

The Godot test project is the folder with project.godot: the repository, or
its tests folder. Its runner is tests/run.gd.

    python tools/test.py [--godot PATH]    # default: $GODOT
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
TIMEOUT = 60


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT"))
    args = parser.parse_args(argv)
    if not args.godot:
        print("error: pass --godot PATH or set the GODOT environment variable", file=sys.stderr)
        return 2
    if (REPO / "project.godot").is_file():
        project, runner = REPO, "res://tests/run.gd"
    else:
        project, runner = REPO / "tests", "res://run.gd"
    cmd = [args.godot, "--no-window", "--path", str(project), "-s", runner]
    try:
        proc = subprocess.run(
            # No input: a script error must not leave Godot waiting at its debugger prompt.
            cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
            timeout=TIMEOUT, errors="replace",
        )
    except subprocess.TimeoutExpired as exc:
        print(exc.stdout or "")
        print(f"error: Godot timed out after {TIMEOUT}s", file=sys.stderr)
        return 1
    except OSError as exc:
        print(f"error: cannot run Godot: {exc}", file=sys.stderr)
        return 2
    print(proc.stdout, end="")
    py = subprocess.run(
        [sys.executable, "-m", "unittest", "discover", "-s", "tests", "-p", "test_*.py"],
        cwd=REPO, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace",
    )
    print(py.stdout, end="")
    if py.returncode != 0:
        print("error: the Python tests failed", file=sys.stderr)
        return 1
    errors = [ln for ln in proc.stdout.splitlines() if "SCRIPT ERROR" in ln]
    if errors:
        print("error: Godot reported script errors:", file=sys.stderr)
        for ln in errors:
            print("  " + ln, file=sys.stderr)
        return 1
    match = re.search(r"^RESULT pass=(\d+) fail=(\d+)\s*$", proc.stdout, re.M)
    if not match:
        print("error: no RESULT line (Godot crashed or the runner failed to start)", file=sys.stderr)
        return 1
    return 0 if int(match.group(2)) == 0 and proc.returncode == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
