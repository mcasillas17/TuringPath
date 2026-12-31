#!/bin/zsh
set -e
cd "${0:A:h}"
engine="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ ! -x "$engine" ]]; then
    engine="$(command -v godot || true)"
fi
if [[ -z "$engine" || ! -x "$engine" ]]; then
    echo 'Install Godot 4.7 or set GODOT_BIN to its executable.'
    exit 1
fi
if [[ ! -d .godot/imported ]]; then
    "$engine" --headless --import --path "$PWD"
fi
exec "$engine" --path "$PWD" --resolution 1060x780 -- --workbench
