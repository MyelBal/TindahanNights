#!/usr/bin/env python3
"""Night pressure check: do the barangay's 24 nights outrun the money a couple puts into towers?

Feeds the game's real nights to the tower-defense curve checker from the gamedev-skills repo
(github.com/gamedev-skills/awesome-gamedev-agent-skills, Apache-2.0,
skills/genres/tower-defense/scripts/td_curve_check.py). That checker is not copied into this repo:
clone the repo anywhere and pass the script's path with --checker.

  python tools/td_pressure.py --checker PATH/td_curve_check.py [--skill average] [--seed 7]
                              [--player-dps 30] [--efficiency 0.6] [--keep spec.json]

How the game maps onto the checker's model (one checker "wave" = one night):
- Store tier per night: from tests/sim_economy.gd for that skill and seed (the tier sets night HP).
- Creatures: tests/td_nights.gd builds each night with the real WaveDirector and boss nights.
- Spending: the checker buys the reference tower with every peso it is given. The couple spends a
  share of each night's bounty on defense (sim_economy's defense_share), so each creature's bounty is
  BOUNTY x that share. Day money goes to the store tiers and gear, not towers, so clear_bonus is 0.
- Reference tower: the Turret at level 1 (P120, 7 dmg x 4 shots/s = 28 DPS).
- The two players' guns count as towers already owned: --player-dps converted to Turrets at start.
- Spawn spread: a night's creatures come over about 3/4 of its length (a ten-wave night 180 s; 4 waves 112 s).
- Kill zone: 14 m, about one tower's range across a lane.
It is a curve check, not a simulation: no splash, slows, upgrades, evolutions or targeting, so treat
the absolute numbers as rough and read the SHAPE across the month.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
GODOT = os.environ.get("GODOT", str(Path.home() / "AppData/Local/Microsoft/WinGet/Packages/"
                       "GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe"))
SHARE = {"efficient": 0.35, "average": 0.55}   # tests/sim_economy.gd SKILL[...].defense_share
TURRET = {"cost": 120, "dps": 28}
SPAN_SEC = 180.0
KILL_ZONE_M = 14.0


def godot(script: str, *args: str) -> str:
    out = subprocess.run([GODOT, "--headless", "--path", str(GAME), "-s", script, "--", *args],
                         capture_output=True, text=True, encoding="utf-8", timeout=600)
    if out.returncode != 0:
        sys.exit(f"godot {script} failed ({out.returncode}):\n{out.stderr[-2000:]}")
    return out.stdout


def tiers_from_sim(skill: str, seed: int) -> list[int]:
    tiers = []
    for line in godot("res://tests/sim_economy.gd", f"--skill={skill}", f"--seed={seed}").splitlines():
        m = re.match(r"SIM\s+(\d+)\s+(\d+)\s", line)
        if m:
            tiers.append(int(m.group(2)))
    if len(tiers) < 24:
        sys.exit(f"sim_economy printed {len(tiers)} days, expected 24")
    return tiers[:24]


def nights(tiers: list[int]) -> list[dict]:
    out = []
    for line in godot("res://tests/td_nights.gd", "--tiers=" + ",".join(map(str, tiers))).splitlines():
        if line.startswith("NIGHT "):
            out.append(json.loads(line[6:]))
    if len(out) != 24:
        sys.exit(f"td_nights printed {len(out)} nights, expected 24")
    return out


def spec(ns: list[dict], share: float, player_dps: float, efficiency: float) -> dict:
    waves = []
    for n in ns:
        total = sum(g["count"] for g in n["groups"])
        spacing = SPAN_SEC / max(1, total)
        waves.append({"groups": [{"hp": g["hp"], "count": g["count"], "speed": g["speed"],
                                  "spacing": spacing, "bounty": g["bounty"] * share} for g in n["groups"]],
                      "clear_bonus": 0})
    return {"start_gold": player_dps / TURRET["dps"] * TURRET["cost"], "tower": TURRET,
            "kill_zone": KILL_ZONE_M, "efficiency": efficiency, "waves": waves}


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    p.add_argument("--checker", required=True, help="path to td_curve_check.py")
    p.add_argument("--skill", choices=sorted(SHARE), default="average")
    p.add_argument("--seed", type=int, default=7)
    p.add_argument("--player-dps", type=float, default=30.0, help="both players' guns, hits that land")
    p.add_argument("--efficiency", type=float, default=0.6)
    p.add_argument("--keep", help="also write the spec here")
    a = p.parse_args()
    tiers = tiers_from_sim(a.skill, a.seed)
    sp = spec(nights(tiers), SHARE[a.skill], a.player_dps, a.efficiency)
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump(sp, f)
        path = f.name
    if a.keep:
        Path(a.keep).write_text(json.dumps(sp, indent=1), encoding="utf-8")
    print(f"skill {a.skill}, seed {a.seed}, tiers by night: {tiers}")
    print("(checker 'wave' = night)")
    try:
        return subprocess.run([sys.executable, "-I", a.checker, path]).returncode
    finally:
        os.unlink(path)


if __name__ == "__main__":
    sys.exit(main())
