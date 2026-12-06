#!/bin/sh
# Re-render the 2.0 side and rebuild the side-by-side sheets: tools/parity.sh <tag> [view names...]
# (the 1.0 side comes from tools/parity_ref.mjs once, into screenshots/parity/ref10)
tag=$1; shift
cd "$(dirname "$0")/.."
godot_console --audio-driver Dummy --path . --resolution 1280x720 -- --inn --parity screenshots/parity/new_$tag "$@" 2>&1 | grep "^saved\|SCRIPT ERROR"
godot_console --headless --path . -s res://tools/parity_pair.gd -- screenshots/parity/ref10 screenshots/parity/new_$tag screenshots/parity/pair_$tag > /dev/null 2>&1
