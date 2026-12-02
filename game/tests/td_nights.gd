extends SceneTree
## Prints the barangay campaign's 24 nights as creature groups, one JSON line per night, for
## tools/td_pressure.py (which feeds them to the tower-defense curve checker). Not part of the test suite
## (its name does not start with test_).
##   godot --headless --path game -s res://tests/td_nights.gd -- --tiers=1,1,1,1,1,2,...
##
## Each night is built by the real WaveDirector (authored waves, newcomers, ten_waves, the crowd cap) with the
## bosses CampaignRules puts on it when every act gate is met on time (6 Kapre Lord, 15 Aswang, 23 Tikbalang
## King, 24 all three). A creature's HP is the real one: base HP x the night's step x the store tier's step x
## its wave's step x the crowd it stands for. Sitan, the finale's final boss, is a fight of his own and is
## left out.

const NIGHTS := 24
const BOSS_NIGHTS := {6: ["boss_kapre"], 15: ["boss_aswang"], 23: ["boss"], 24: ["boss_kapre", "boss_aswang", "boss"]}
const ZOMBIE := preload("res://scripts/zombie.gd")
const WD := preload("res://scripts/wave_director.gd")   # no class_name


func _init() -> void:
	var tiers: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tiers="):
			tiers = Array(a.trim_prefix("--tiers=").split(",")).map(func(t): return int(t))
	var wd = WD.new()
	wd.load_waves()
	wd.calendar = true
	for n in range(1, NIGHTS + 1):
		wd.must_bosses = BOSS_NIGHTS.get(n, [])
		var tier: int = int(tiers[n - 1]) if n - 1 < tiers.size() else 1
		var night_hp := WD.hp_mult(n, wd.night_count()) * StoreTiers.night_mult({"store_tier": tier})
		var groups := {}   # type -> {count, hp_sum}
		var waves: Array = wd.waves_for_night(n)
		var k := 0
		for w in waves:
			k += 1
			var crowd := float(w.get("crowd", 1.0))
			for t in w.types:
				var boss := str(t).begins_with("boss")
				var c := int(w.types[t]) if boss else WD.scaled_count(int(w.types[t]), 2)
				var hp := float(ZOMBIE.STATS[t].hp) * night_hp * WD.wave_mult(k) * (1.0 if boss else crowd)
				var g: Dictionary = groups.get(t, {"count": 0, "hp_sum": 0.0})
				g.count += c
				g.hp_sum += hp * c
				groups[t] = g
		var out := []
		for t in groups:
			var g: Dictionary = groups[t]
			out.append({"type": t, "count": g.count, "hp": g.hp_sum / float(g.count),
				"speed": float(ZOMBIE.STATS[t].speed), "bounty": int(StoreRules.BOUNTY.get(t, 5))})
		print("NIGHT ", JSON.stringify({"night": n, "tier": tier, "groups": out}))
	wd.free()
	quit()
