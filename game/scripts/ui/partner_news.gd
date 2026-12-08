class_name PartnerNews
extends RefCounted
## One line telling you what your partner just did with the shared wallet or the shared store (user test
## 2026-11-27: "make it sync realtime with pop up messages saying the action like lara placed an order").
## Built from the host's "result" event; anything not listed, or not a success, says nothing (fail closed).


## The line for `data` (a "result" event: action, result and the action's own fields) done by `who`, or "".
static func text(data: Dictionary, who: String) -> String:
	var r = data.get("result", "")
	match str(data.get("action", "")):
		"bulk_order":
			if str(r) == "ok":
				return "%s placed tomorrow's order: %d boxes (₱%d)." % [who, int(data.get("boxes", 0)), int(data.get("cost", 0))]
		"buy":
			var pid := str(data.get("pid", ""))
			if r is bool and r and Catalog.PRODUCTS.has(pid):
				return "%s bought a box of %s." % [who, _name(Catalog.info(pid), "stock")]
		"gun_buy":
			if str(r) == "ok":
				return "%s bought the %s." % [who, _name(GunRules.GUNS.get(str(data.get("gun", "")), {}), "gun")]
		"gun_up":
			if str(r) == "ok":
				return "%s upgraded the %s." % [who, _name(GunRules.GUNS.get(str(data.get("gun", "")), {}), "gun")]
		"armor_up":
			if str(r) == "ok":
				return "%s upgraded the armor." % who
		"melee_buy":
			if str(r) == "ok":
				return "%s bought the %s." % [who, str(data.get("id", "")).capitalize()]
		"skill_up":
			if str(r) == "ok":
				return "%s raised %s to level %d." % [who, _name(SkillRules.SKILLS.get(str(data.get("id", "")), {}), "a skill"), int(data.get("level", 0))]
		"tower_unlock":
			if str(r) == "ok":
				return "%s unlocked the %s." % [who, _name(TowerRules.TOWERS.get(str(data.get("type", "")), {}), "tower")]
		"plush_grab":
			if str(r) == "win":
				return "%s won %s!" % [who, _name(PlushRules.FRIENDS.get(str(data.get("id", "")), {}), "a friend")]
		"tower_bp":
			if str(r) == "ok":
				return "%s bought a tower blueprint." % who
		"store_up":
			if str(r) == "ok":
				return "%s upgraded %s to level %d." % [who, _name(StoreUpgrades.LINES.get(str(data.get("id", "")), {}), "the store"), int(data.get("level", 0))]
		"tier_up":
			if str(r) == "ok":
				return "%s upgraded the store to %s!" % [who, str(data.get("name", "the next tier"))]
		"hire":
			if str(r) == "ok":
				return "%s hired %s." % [who, _name(StaffRules.STAFF.get(str(data.get("who", "")), {}), "someone")]
		"vehicle_buy":
			if str(r) == "ok":
				return "%s bought the %s." % [who, _name(VehicleRules.VEHICLES.get(str(data.get("id", "")), {}), "ride")]
		"buy_lot":
			if str(r) == "ok":
				return "%s opened %s." % [who, str(data.get("name", "a branch"))]
		"branch_up":
			if str(r) == "ok":
				return "%s upgraded a branch." % who
		"buy_treat":
			if str(r) == "ok":
				return "%s bought %s." % [who, _name(PetRules.TREATS.get(str(data.get("kind", "")), {}), "treats").to_lower()]
		"build":
			if str(r) == "ok":
				return "%s built a %s." % [who, _name(TowerRules.TOWERS.get(str(data.get("type", "")), {}), "tower")]
		"upgrade":
			if str(r) == "ok" or str(r) == "evolved":
				return "%s %s %s." % [who, "evolved a tower into" if str(r) == "evolved" else "upgraded", str(data.get("name", "a tower"))]
	return ""


static func _name(info: Dictionary, fallback: String) -> String:
	return str(info.get("name", fallback))
