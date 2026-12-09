#!/usr/bin/env python3
"""Launch the terminal game, or pass ``ui`` to launch the Tkinter edition."""

import subprocess
import sys
from pathlib import Path


def main():
    """Dispatch to the selected game while preserving the current Python."""
    mode = sys.argv[1].lower() if len(sys.argv) > 1 else "terminal"
    if mode in ("ui", "gui", "window"):
        target = Path(__file__).resolve().parent / "UI" / "main.py"
    elif mode in ("terminal", "cli"):
        target = Path(__file__).resolve().parent / "Terminal" / "main.py"
    else:
        print("Usage: python bin/main.py [terminal|ui]", file=sys.stderr)
        return 2

    return subprocess.call([sys.executable, str(target), *sys.argv[2:]])


if __name__ == "__main__":
    raise SystemExit(main())
