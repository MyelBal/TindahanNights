extends TestCase
## Harbor town's creatures (#35 step 5b): every kind is complete (stats, name, bounty, a model), and a harbor
## night brings only the harbor's kinds while the barangay's nights are unchanged.

const Z := preload("res://scripts/zombie.gd")
const WaveDirector := preload("res://scripts/wave_director.gd")
const HARBOR_KINDS := ["pontianak", "toyol", "jiangshi", "penanggalan", "krasue",
	"boss_jiangshi", "boss_penanggalan", "boss_pontianak"]


func test_every_harbor_kind_has_stats_a_name_a_bounty_and_a_model() -> void:
	for k in HARBOR_KINDS:
		assert_true(Z.STATS.has(k), "stats for " + k)
		assert_true(FolkloreModels.NAMES.has(k), "name for " + k)
		assert_true(StoreRules.BOUNTY.has(k), "bounty for " + k)
		var r := FolkloreModels.build(k)
		assert_true(r.meshes.size() > 0, "a model for " + k)
		var box := FolkloreModels.mesh_box(r.model)
		assert_true(box.size.y > 0.3, "%s stands %.2f m" % [k, box.size.y])
		r.model.free()


func test_the_roster_maps_every_barangay_kind_to_a_real_harbor_one() -> void:
	var roster := TownRules.roster({"town": "harbor"})
	for from in roster:
		assert_true(Z.STATS.has(from), "barangay kind " + str(from))
		assert_true(Z.STATS.has(roster[from]), "harbor kind " + str(roster[from]))
		assert_true(str(from).begins_with("boss") == str(roster[from]).begins_with("boss"), "a boss stays a boss: " + str(from))
	assert_true(TownRules.roster({}).is_empty(), "the barangay keeps its own")
	assert_true(TownRules.roster({"town": "atlantis"}).is_empty(), "an unknown town reads as the barangay")
	for k in ["penanggalan", "krasue"]:
		assert_true(k in FolkloreModels.FLYING, k + " flies like the creature it stands for")


func test_swap_roster_adds_up_kinds_that_share_a_harbor_kind() -> void:
	var waves := [{"types": {"runner": 3, "duwende": 5, "walker": 2, "boss_kapre": 1, "mystery": 4}}]
	WaveDirector.swap_roster(waves, TownRules.ROSTER.harbor)
	assert_eq(waves[0].types, {"toyol": 8, "pontianak": 2, "boss_jiangshi": 1, "mystery": 4})
	var same := [{"types": {"walker": 2}}]
	WaveDirector.swap_roster(same, {})
	assert_eq(same[0].types, {"walker": 2})


func test_a_harbor_night_brings_only_harbor_creatures_and_the_barangay_is_unchanged() -> void:
	var wd := WaveDirector.new()
	wd.load_waves()
	var before := _kinds(wd.waves_for_night(12))
	wd.roster = TownRules.ROSTER.harbor
	wd.must_bosses = ["boss_jiangshi"]
	var harbor := wd.waves_for_night(12)
	var kinds := _kinds(harbor)
	for k in kinds:
		assert_true(str(k) in HARBOR_KINDS, "harbor night has " + str(k))
	assert_true(kinds.has("boss_jiangshi"))
	var total_b := 0
	var total_h := 0
	for w in wd.waves_for_night(12):
		total_h += int(w.count)
	wd.roster = {}
	wd.must_bosses = []
	assert_eq(_kinds(wd.waves_for_night(12)), before, "the barangay's night is as it was")
	for w in wd.waves_for_night(12):
		total_b += int(w.count)
	# The same crowd plus the Elder, give or take the cap's rounding (cap_crowd keeps one of each kind, and the
	# harbor has fewer kinds: toyol stands for runner and duwende, jiangshi for brute and sigbin; since wave 2 also for the Batibat, and
	# the penanggalan for the Bal-bal, so the rounding can differ by one more).
	assert_true(absi(total_h - (total_b + 1)) <= 4, "harbor %d vs barangay %d + the Elder" % [total_h, total_b])
	# Past the authored nights the rotating bosses are the harbor's too.
	wd.roster = TownRules.ROSTER.harbor
	for k in _kinds(wd.waves_for_night(40)):
		assert_true(str(k) in HARBOR_KINDS, "endless harbor night has " + str(k))
	wd.free()


func test_the_harbor_boss_night_names_its_boss() -> void:
	var s := {"town": "harbor", "day": 31, "town_day0": 26, "campaign": {"done": 0, "act": 0, "stats": {}}}
	assert_eq(CampaignRules.tonight_text(s), "Tonight: the Jiangshi Elder comes")


func _kinds(waves: Array) -> Array:
	var out := []
	for w in waves:
		for t in w.types:
			if int(w.types[t]) > 0 and not out.has(t):
				out.append(t)
	out.sort()
	return out


func test_each_build_is_its_own_copy_with_its_own_joints() -> void:
	for kind in ["walker", "brute", "flyer", "boss", "penanggalan"]:
		var a := FolkloreModels.build(kind)
		var b := FolkloreModels.build(kind)
		assert_true(a.model != b.model, kind + ": a new model each time")
		for k in ["body", "head", "arm_l", "arm_r", "leg_l", "leg_r"]:
			assert_true(a[k] is Node3D and b[k] is Node3D and a[k] != b[k], "%s %s" % [kind, k])
			assert_true(b.model.is_ancestor_of(b[k]), "%s %s belongs to its own model" % [kind, k])
		assert_eq((a.meshes as Array).size(), (b.meshes as Array).size(), kind)
		(b.arm_l as Node3D).rotation.x = 1.0
		assert_true(absf((a.arm_l as Node3D).rotation.x - 1.0) > 0.001, kind + ": posing one leaves the other")
		a.model.free()
		b.model.free()
