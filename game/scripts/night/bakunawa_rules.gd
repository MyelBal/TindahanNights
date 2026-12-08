class_name BakunawaRules
extends RefCounted
## The Bakunawa night's numbers and choices (host logic: BakunawaEvent; its looks: BakunawaShow). Pure.

## It rises this far into the night's waves (wave 4 of ten, 2 of four), never with the first.
const WAVE_SHARE := 0.4
const RISE_SEC := 3.0
const TOTAL_SEC := 48.0
const STUN_SEC := 6.0
const STUN_MULT := 2.0
const CENTER := Vector3(0, 0, 3)
const RADIUS := 9.0
const HEIGHT := 3.2
const SPEED := 7.0
const DIVE_FIRST := 6.0
const DIVE_EVERY := 8.0
const DIVE_WARN := 1.6
const DIVE_BACK := 1.2
const DIVE_R := 2.8
const DIVE_DMG := 18
const NOISE_FULL := 100.0
const NOISE_BANG := 3.0
const NOISE_TOGETHER := 4.0
const TOGETHER_SEC := 1.5
const BANG_CD := 0.3
const NOISE_FALL := 2.0
const POT_REACH := 2.6
const POTS := [Vector3(-3.0, 0, -0.8), Vector3(3.8, 0, -0.8)]
const CHANCE := 12
const LIVE := ["rise", "fly", "stun"]


## "" (none tonight yet), "rise", "fly", "stun", "won" or "gone". An unknown value reads as "" (fail closed).
static func stage(s: Dictionary) -> String:
	var n: Dictionary = s.get("night", {})
	var b: Dictionary = n.get("bakunawa", {})
	var st := str(b.get("st", ""))
	return st if st in LIVE or st in ["won", "gone"] else ""


static func live(s: Dictionary) -> bool:
	return str(s.get("phase", "")) == "night" and stage(s) in LIVE


## Does it come tonight? `kind`: CampaignRules.night_kind; `night`: TownRules.night; `date`: the host's "YYYY-MM-DD".
## Certain the first time a save may see it, and once on the 9th of any real month (their monthsary); else a
## fixed 12% by the day (a retry of the same night does not reroll).
static func due(s: Dictionary, kind: String, night: int, date: String) -> bool:
	if not kind in ["normal", "advent"] or night < 2:
		return false
	if int(s.get("bakunawa_seen", 0)) <= 0:
		return true
	if date.ends_with("-09") and str(s.get("bakunawa_date", "")) != date:
		return true
	return absi(hash("bakunawa%d" % int(s.get("day", 1)))) % 100 < CHANCE


## The wave it rises with, in a night of `waves` waves.
static func wave(waves: int) -> int:
	return maxi(2, roundi(float(waves) * WAVE_SHARE))


static func reward(night: int) -> int:
	return mini(1500, 500 + 60 * maxi(1, night))


static func hp_mult(night_mult: float, players: int) -> float:
	return night_mult * (0.65 if players <= 1 else 1.0)


## Where its head is `t` seconds into its circling.
static func circle(t: float) -> Vector3:
	var a := t * SPEED / RADIUS
	return CENTER + Vector3(cos(a) * RADIUS, HEIGHT + sin(t * 1.3) * 0.6, sin(a) * RADIUS)


## A player at `pos` can bang a pot now.
static func pot_near(s: Dictionary, pos: Vector3) -> bool:
	if not live(s) or stage(s) == "stun":
		return false
	for p: Vector3 in POTS:
		if Vector2(p.x - pos.x, p.z - pos.z).length() <= POT_REACH:
			return true
	return false
