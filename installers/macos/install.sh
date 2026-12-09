#!/usr/bin/env bash
# Install NeedForTerminal into the current user's Applications folder.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
APP_DIR="$HOME/Applications/NeedForTerminal"
PYTHON=""

for candidate in python3 python; do
    if command -v "$candidate" >/dev/null 2>&1; then
        version="$($candidate -c 'import sys; print("%d.%d" % sys.version_info[:2])' 2>/dev/null || true)"
        if [[ "$version" =~ ^([0-9]+)\.([0-9]+)$ ]] && (( 10#${BASH_REMATCH[1]} > 3 || (10#${BASH_REMATCH[1]} == 3 && 10#${BASH_REMATCH[2]} >= 8) )); then
            PYTHON="$(command -v "$candidate")"
            break
        fi
    fi
done

if [[ -z "$PYTHON" ]]; then
    echo "NeedForTerminal requires Python 3.8 or newer (python3 was not found)." >&2
    exit 1
fi

for file in bin/main.py bin/Terminal/main.py bin/UI/main.py; do
    if [[ ! -f "$PROJECT_ROOT/$file" ]]; then
        echo "Installer could not find $file. Run this script from a complete project checkout." >&2
        exit 1
    fi
done

if ! "$PYTHON" -c 'import tkinter' >/dev/null 2>&1; then
    echo "Warning: Tkinter is not available in $PYTHON; the windowed game will not launch." >&2
fi

mkdir -p "$HOME/Applications"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/bin"
cp "$PROJECT_ROOT/bin/main.py" "$APP_DIR/bin/main.py"
cp -R "$PROJECT_ROOT/bin/Terminal" "$APP_DIR/bin/Terminal"
cp -R "$PROJECT_ROOT/bin/UI" "$APP_DIR/bin/UI"

cat > "$APP_DIR/NeedForTerminal.command" <<EOF
#!/bin/bash
cd "$APP_DIR"
exec "$PYTHON" "$APP_DIR/bin/main.py" ui
EOF
cat > "$APP_DIR/NeedForTerminal-Terminal.command" <<EOF
#!/bin/bash
cd "$APP_DIR"
exec "$PYTHON" "$APP_DIR/bin/main.py" terminal
EOF
chmod +x "$APP_DIR/NeedForTerminal.command" "$APP_DIR/NeedForTerminal-Terminal.command"

printf 'NeedForTerminal installed successfully.\n\n'
printf 'Windowed game: %s\n' "$APP_DIR/NeedForTerminal.command"
printf 'Terminal game: %s\n' "$APP_DIR/NeedForTerminal-Terminal.command"
printf '\nOpen either launcher from Finder, or run it from Terminal.\n'
