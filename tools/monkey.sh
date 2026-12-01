#!/bin/bash
# A careless stranger plays the game by itself (game/tests/qa_monkey.gd): headless, in its own user folder, so
# the real save, settings, logs and memory capsule are never touched.
#   bash tools/monkey.sh OUTDIR SEED SECONDS [more game flags, e.g. --fuzz --ff=4 --storebot --autopay]
# Writes OUTDIR/SEED.log and prints what went wrong in it. Never run it while the user's own game is open.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="${GODOT:-/c/Users/bauti/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
OUT="$1"; SEED="$2"; SECS="$3"; shift 3
mkdir -p "$OUT/user$SEED"
if tasklist | grep -qi tindahannights; then echo "the user's game is running: not now"; exit 2; fi
START="--solo"
case " $* " in *" --menu "*) START="";; esac
APPDATA="$(cygpath -w "$(cd "$OUT/user$SEED" && pwd)")" timeout $((SECS + 60)) "$G" --headless --path "$ROOT/game" -- $START --testsave --upnp-fake=no_router \
	--monkey="$SEED" --real-quit="$SECS" "$@" > "$OUT/$SEED.log" 2>&1
echo "seed $SEED exit $?"
sed -E 's/[0-9]{1,3}(\.[0-9]{1,3}){3}/<ip>/g' "$OUT/$SEED.log" > "$OUT/$SEED.tmp" && mv "$OUT/$SEED.tmp" "$OUT/$SEED.log"
grep -E "^MONKEY" "$OUT/$SEED.log" | tail -25
grep -E "INVARIANT|STUCK|CrashHandler|^SCRIPT ERROR" -A3 "$OUT/$SEED.log" | grep -vE "^--" | head -40
