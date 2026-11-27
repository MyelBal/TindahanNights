#!/bin/bash
# A two-player session over a relay-like link, on one PC (docs/NETCODE.md "Bandwidth: surviving a slow relay").
# Starts tools/slow_link.py, a headless host and a headless joiner that connects through the link, both at a
# real screen's 144 fps (--max-fps), and leaves host.log, join.log and link.log in OUTDIR.
#   bash tools/relay_pair.sh OUTDIR SECONDS ["LINK ARGS"] ["HOST ARGS"] ["JOIN ARGS"]
# The defaults model the Tailscale DERP relay the user plays over: 22 ms each way, 170 bytes of tunnel cost a
# packet, 6000 KB at 8 Mbit/s and then 1 Mbit/s sustained. Put --capsule in the host or join args to send
# the 35 MB memory capsule over the link (it deletes the joiner's "already have it" mark first).
# Never run it while the user's own TindahanNights.exe is open (one game at a time on this laptop).
# --log-file keeps these runs out of the game's own logs folder: it keeps only the newest 40 files, and test
# runs once rotated a real session's log out of it.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="${GODOT:-/c/Users/bauti/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
OUT="$1"; SECS="${2:-300}"
LINK="${3:---delay-ms 22 --overhead 170 --burst-kb 6000 --peak-kbit 8000 --kbit 1000}"
HOSTA="${4:---storebot --autopay}"
JOINA="${5:---storebot}"
mkdir -p "$OUT"
if [[ " $HOSTA $JOINA " == *" --capsule "* ]]; then
	rm -f "$APPDATA/Godot/app_userdata/Tindahan Nights/capsule_remote/.capsule_hash"
	HOSTA="${HOSTA//--capsule/}"; JOINA="${JOINA//--capsule/}"
fi
python "$ROOT/tools/slow_link.py" --listen 7778 --target 7777 --seconds $((SECS + 20)) $LINK > "$OUT/link.log" 2>&1 &
"$G" --headless --path "$ROOT/game" --log-file "$OUT/host.godot.log" -- --host --testsave --log --upnp-fake=no_router --max-fps=144 \
	--quit-at=$((SECS + 10)) $HOSTA > "$OUT/host.log" 2>&1 &
sleep 6
"$G" --headless --path "$ROOT/game" --log-file "$OUT/join.godot.log" -- --join=127.0.0.1:7778 --testsave --log --max-fps=144 --quit-at=$SECS $JOINA \
	> "$OUT/join.log" 2>&1
sleep 8
wait
echo "relay_pair: logs in $OUT"
