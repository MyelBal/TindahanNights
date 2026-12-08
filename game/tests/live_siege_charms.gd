extends LiveCase
## Each Endless Siege charm does what its card says, measured on the real player, real bullets, real creatures and
## the real kill path (NightDirector's bounty, ActionFeel's streaks), not read back from the table.

const OPEN := Vector3(0.0, 0.0, 9.0)   # open road in front of the store, nothing between the muzzle and a target
const TANK_HP := 100000.0

var me: Node


func _setup() -> void:
	await open_world(true)
	me = world.get("_me")
	gs.s.night["prep"] = 999


func _give(charms: Dictionary, seat := "host") -> void:
	gs.s.bless = BlessRules.fresh()
	gs.s.bless.got[seat] = charms


## A creature that stands still. hp_mult is large unless the test wants it to die.
func _foe(at: Vector3, tank := true) -> Node:
	var z: Node = (load("res://scenes/zombie.tscn") as PackedScene).instantiate()
	z.type = "walker"
	z.hold = true
	z.hp_mult = TANK_HP / 52.0 if tank else 1.0
	z.position = at
	world.get_node("Enemies").add_child(z, true)
	return z


## One creature from the night's own spawner: its death pays the real bounty and counts for the streak.
func _spawned() -> Node:
	var enemies := world.get_node("Enemies")
	world._night._spawn_one("walker", "south_w")
	var z: Node = enemies.get_child(enemies.get_child_count() - 1)
	# The spawner rolled elite (double pay) and bound it into the death: bind a plain one, or the money varies.
	for c: Dictionary in z.killed.get_connections():
		z.killed.disconnect(c.callable)
	z.killed.connect(world._night._on_killed.bind(false))
	z.elite = false
	z.hold = true
	return z


func _kill(by: int) -> int:
	var z := _spawned()
	var before := int(gs.s.money)
	z.apply_hit(1000000, by, z.global_position)
	return int(gs.s.money) - before


## One shot of the player's pistol through the host's own spawn path, then long enough for the rounds to land.
func _shoot(from: Vector3, at: Vector3) -> void:
	var muzzle := from + Vector3(0, 1.0, 0)
	world._spawn_rounds(1, muzzle, (at + Vector3(0, 1.0, 0) - muzzle).normalized(), "pistol", 1, 7, false)
	await seconds(0.5)


## HP one body shot takes off a held creature.
func _shot_damage(charms: Dictionary) -> int:
	_give(charms)
	var z := _foe(OPEN)
	await frames(3)
	var hp0: int = z.health.hp
	await _shoot(OPEN + Vector3(0, 0, 4), OPEN)
	var lost: int = hp0 - z.health.hp
	z.queue_free()
	await frames(2)
	return lost


func test_sharp_rounds_add_18_percent_gun_damage() -> void:
	await _setup()
	var plain: int = await _shot_damage({})
	var sharp: int = await _shot_damage({"sharp": 5})
	assert_true(plain > 0, "the bullet hit")
	assert_almost(float(sharp) / plain, 1.9, 0.06, "5 stacks")
	await close_world()


## Rounds fired with the trigger held for 1.5 game seconds.
func _fired(charms: Dictionary) -> int:
	_give(charms)
	me.switch_gun("pistol")
	me.switch_gun("smg")
	await seconds(1.0)
	var full: int = me.ammo
	me.auto_fire = true
	await seconds(1.5)
	me.auto_fire = false
	return full - me.ammo


func test_quick_fingers_shoot_more_in_the_same_time() -> void:
	await _setup()
	world.set_build_mode(false)
	var plain: int = await _fired({})
	var quick: int = await _fired({"quick": 4})
	assert_true(plain > 5, "the gun fired %d" % plain)
	assert_almost(float(quick) / maxi(1, plain), 1.56, 0.15, "%d then %d rounds, 4 stacks" % [plain, quick])
	await close_world()


func test_deep_pockets_hold_more_and_reload_faster() -> void:
	await _setup()
	_give({})
	var base: Dictionary = me._gun_stats()
	_give({"pockets": 1})
	me.switch_gun("smg")
	me.switch_gun("pistol")
	await frames(3)
	assert_eq(me.ammo, int(round(base.mag * 1.35)), "the magazine the player is handed")
	assert_almost(float(me._gun_stats().reload), float(base.reload) * 0.88, 0.001)
	await close_world()


func test_thick_barong_takes_less_damage() -> void:
	await _setup()
	_give({})
	me.hp = 100
	me._hurt.rpc_id(1, 50)
	var plain: int = 100 - me.hp
	_give({"barong": 3})
	me.hp = 100
	me._hurt.rpc_id(1, 50)
	assert_true(plain > 0)
	assert_eq(100 - me.hp, int(round(plain * 0.7)))
	await close_world()


func test_lucky_coins_pay_more_for_your_own_kill() -> void:
	await _setup()
	_give({})
	var plain := _kill(1)
	await seconds(5.0)   # let the streak lapse: no tier pay in the next reading
	_give({"coins": 4})
	var lucky := _kill(1)
	await seconds(5.0)
	var tower := _kill(-1000)
	assert_true(plain > 0)
	assert_eq(lucky, int(round(plain * 1.8)))
	assert_eq(tower, plain, "a tower's kill pays the base")
	await close_world()


func test_warm_lugaw_heals_on_your_kill() -> void:
	await _setup()
	_give({"lugaw": 3})
	me.hp = 40
	_kill(1)
	assert_eq(me.hp, 52)
	await close_world()


func test_eagle_eye_hits_for_two_and_a_half_times() -> void:
	await _setup()
	_give({"eagle": 4})
	var z := _foe(OPEN)
	await frames(2)
	seed(20261209)
	var crits := 0
	for i in 4000:
		var d := BlessHooks.bullet_hit(z, 20, 1)
		assert_true(d == 20 or d == 50, "plain or x2.5, got %d" % d)
		if d == 50:
			crits += 1
	assert_almost(crits / 4000.0, 0.32, 0.03, "4 stacks, 8% each")
	await close_world()


func test_santelmo_rounds_burn_8_a_second_for_3_seconds() -> void:
	await _setup()
	var plain: int = await _shot_damage({})
	_give({"santelmo": 1})
	var z := _foe(OPEN)
	await frames(3)
	var hp0: int = z.health.hp
	await _shoot(OPEN + Vector3(0, 0, 4), OPEN)
	await seconds(4.0)
	assert_almost(float(hp0 - z.health.hp - plain), 24.0, 1.0, "the burn on top of the bullet")
	await close_world()


func test_ice_candy_slows_what_it_hits() -> void:
	await _setup()
	_give({"icecandy": 2})
	var z := _foe(OPEN)
	await frames(3)
	var muzzle := OPEN + Vector3(0, 1.0, 4.0)
	world._spawn_rounds(1, muzzle, Vector3(0, 0, -1), "pistol", 1, 7, false)
	await seconds(0.4)
	assert_almost(float(z._slow), 0.3, 0.001, "20% and 10% a stack")
	await close_world()


func test_piercing_bamboo_passes_through_one_more() -> void:
	await _setup()
	_give({})
	var front := _foe(OPEN)
	var back := _foe(OPEN + Vector3(0, 0, -2))
	await frames(3)
	await _shoot(OPEN + Vector3(0, 0, 4), OPEN + Vector3(0, 0, -2))
	var full: int = back.health.max_hp
	assert_true(front.health.hp < front.health.max_hp, "the front one is hit")
	assert_eq(back.health.hp, full, "a plain pistol round stops in the first")
	_give({"bamboo": 1})
	await _shoot(OPEN + Vector3(0, 0, 4), OPEN + Vector3(0, 0, -2))
	assert_true(back.health.hp < full, "with bamboo it reaches the second")
	await close_world()


func test_firecracker_heart_blows_up_the_neighbour() -> void:
	await _setup()
	_give({"cracker": 1})
	var dies := _foe(OPEN, false)
	var near := _foe(OPEN + Vector3(1.5, 0, 0))
	var far := _foe(OPEN + Vector3(6.0, 0, 0))
	await frames(3)
	dies.apply_hit(1000, 1, dies.global_position)
	assert_eq(near.health.max_hp - near.health.hp, 20, "10 + a fifth of the dead walker's 52")
	assert_eq(far.health.hp, far.health.max_hp)
	await close_world()


func test_parol_light_strengthens_towers_only() -> void:
	await _setup()
	_give({"parol": 2})
	var z := _foe(OPEN)
	await frames(2)
	var hp0: int = z.health.hp
	z.apply_hit(100, -1000, z.global_position)
	assert_eq(hp0 - z.health.hp, 124, "a tower")
	hp0 = z.health.hp
	z.apply_hit(100, 1, z.global_position)
	assert_eq(hp0 - z.health.hp, 100, "not a player's own hit")
	await close_world()


func test_helping_hands_repair_the_store_on_your_kill() -> void:
	await _setup()
	_give({"hands": 3})
	gs.s.store_hp = 50
	_kill(1)
	assert_eq(int(gs.s.store_hp), 53)
	await close_world()


func test_twin_shot_fires_one_more_bullet() -> void:
	await _setup()
	_give({"twin": 1})
	var bullets := world.get_node("Bullets")
	var before := bullets.get_child_count()
	world._spawn_rounds(1, OPEN + Vector3(0, 1, 0), Vector3(0, 0, 1), "pistol", 1, 7, false)
	assert_eq(bullets.get_child_count() - before, 2)
	await close_world()


func test_thunder_charm_strikes_on_the_eighth_hit() -> void:
	await _setup()
	_give({"thunder": 1})
	BlessHooks._thunder_hits.clear()
	var z := _foe(OPEN)
	var near := _foe(OPEN + Vector3(3.0, 0, 0))
	await frames(3)
	for i in 7:
		await _shoot(OPEN + Vector3(0, 0, 4), OPEN)
	assert_eq(near.health.hp, near.health.max_hp, "seven hits: no lightning yet")
	var hp0: int = z.health.hp
	await _shoot(OPEN + Vector3(0, 0, 4), OPEN)
	assert_eq(near.health.max_hp - near.health.hp, 40, "the neighbour is struck")
	assert_true(hp0 - z.health.hp > 40, "and the target takes the bolt and the bullet")
	await close_world()


func test_guardian_angel_gets_you_up_once_a_stack() -> void:
	await _setup()
	_give({"angel": 1})
	me.hp = 5
	me._hurt.rpc_id(1, 500)
	assert_eq(me.hp, 50)
	assert_true(not me.downed)
	me._hurt.rpc_id(1, 500)
	assert_true(me.downed, "only once")
	await close_world()


func test_two_hearts_alone_hit_12_percent_harder() -> void:
	await _setup()
	var plain: int = await _shot_damage({})
	var hearts: int = await _shot_damage({"hearts": 1})
	assert_almost(float(hearts) / plain, 1.12, 0.05)
	await close_world()


func test_a_streak_and_a_perfect_pair_come_from_real_kills() -> void:
	await _setup()
	_give({})
	world._add_player(2)   # the partner's body: the host counts a kill only for someone who is in the game
	await frames(5)
	var said: Array = []
	var hear := func(name: String, data: Dictionary) -> void:
		if name == "streak":
			said.append(data)
	gs.event.connect(hear)
	var money0 := int(gs.s.money)
	var bounty := 0
	for i in 5:   # five for the host: Double, Triple, then Rampage at 5 pays 10
		var z := _spawned()
		var m := int(gs.s.money)
		z.apply_hit(1000000, 1, z.global_position)
		bounty += int(gs.s.money) - m
	await frames(3)
	assert_eq(said.map(func(d: Dictionary) -> int: return int(d.n)), [2, 3, 5])
	var m2 := int(gs.s.money)
	var guest := _spawned()
	guest.apply_hit(1000000, 2, guest.global_position)   # 5 + 1 between two players: a Perfect Pair
	await frames(3)
	var pairs := said.filter(func(d: Dictionary) -> bool: return bool(d.pair))
	assert_eq(pairs.size(), 1, "one Perfect Pair")
	assert_eq(int(pairs[0].pay) if pairs else -1, StreakRules.PAIR_PAY)
	var again := _spawned()
	again.apply_hit(1000000, 2, again.global_position)
	await frames(3)
	assert_eq(said.filter(func(d: Dictionary) -> bool: return bool(d.pair)).size(), 1, "not again inside its cooldown")
	assert_eq(int(gs.s.night.get("streak_paid", 0)), 10 + StreakRules.PAIR_PAY)
	assert_true(int(gs.s.money) > m2 and int(gs.s.money) > money0 + bounty)
	var towers := _spawned()
	var n0 := said.size()
	towers.apply_hit(1000000, -1000, towers.global_position)
	await frames(3)
	assert_eq(said.size(), n0, "a tower's kill is nobody's streak")
	gs.event.disconnect(hear)
	await close_world()
