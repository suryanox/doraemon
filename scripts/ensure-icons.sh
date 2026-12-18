#!/bin/sh
# Runs at the start of every Xcode build (see the "Generate icons" phase of the DoraemonPolish target).
#
# Creates Doraemon's app icon and the Polish action icon the first time, and again whenever
# scripts/generate_icons.py changes. Does nothing (instantly) when the icons are already up to date.
# It never fails the build: if anything goes wrong, the existing icons are kept and a warning is shown.

ROOT="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
APP_STAMP="$ROOT/DoraemonApp/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
ACTION_STAMP="$ROOT/DoraemonPolish/Assets.xcassets/ActionIcon.imageset/ActionIcon@3x.png"
GENERATOR="$ROOT/scripts/generate_icons.py"
VENV="$ROOT/.build/icon-venv"

if [ -f "$APP_STAMP" ] && [ -f "$ACTION_STAMP" ] && [ ! "$GENERATOR" -nt "$APP_STAMP" ]; then
    exit 0
fi

# Xcode's build environment can confuse Python tooling.
unset PYTHONHOME PYTHONPATH SDKROOT

echo "note: Generating Doraemon icons..."

if [ ! -x "$VENV/bin/python" ]; then
    PY="$(command -v python3 || echo /usr/bin/python3)"
    echo "note: Setting up Pillow for icon generation (one time)..."
    if ! "$PY" -m venv "$VENV" || ! "$VENV/bin/pip" install --quiet pillow numpy; then
        echo "warning: Couldn't set up Pillow, so the icons were not regenerated. Run 'make icons' to see why."
        rm -rf "$VENV"
        exit 0
    fi
fi

if ! "$VENV/bin/python" "$GENERATOR"; then
    echo "warning: Icon generation failed. Run 'make icons' to see why."
fi

exit 0
