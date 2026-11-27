#!/bin/bash
# Boots the real game headless (autoloads + world.gd + every script the game loads) and fails on any script
# error. The unit tests only load the scripts they use, so a parse error in world.gd passed all 653 of them and
# the game then would not start (2026-11-27). Run it with the tests before every commit and export.
#   bash tools/boot_check.sh
G="${GODOT:-/c/Users/bauti/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
out="$(timeout 120 "$G" --headless --path "$ROOT/game" --log-file "${TMPDIR:-/tmp}/tindahan_boot_check.log" --quit-after 300 -- --solo --testsave 2>&1)"   # (--log-file: test runs stay out of the real logs folder)
errors="$(echo "$out" | grep -A3 "SCRIPT ERROR")"
if [ -n "$errors" ]; then
	echo "$errors"
	echo "boot check: FAIL"
	exit 1
fi
echo "boot check: PASS"
