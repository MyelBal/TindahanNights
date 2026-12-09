class_name RequestRules
extends RefCounted
## What a request from a player may look like. Every action has its argument list here, and GameState refuses
## anything else before a rule sees it (fail closed: an action that is not listed, a wrong type, a missing or an
## extra argument, a number that is not finite). The rules themselves then only decide whether it is allowed.

const MAX_TEXT := 64
const MAX_NUM := 1.0e6   # no position, price, pad or count in the game is near this

## Argument kinds: "text" (short string), "int", "num" (int or finite float), "bool", "dict", "product" (a Catalog
## id), "pet", "tower", "staff", "gun", "skill", "ride", "treat" ("" = none), "line" (ids of their rules), "friend" (a Merienda Friend id, "" = none), "seen" (an int: the level or state the player saw when they clicked).
const SPEC := {
	"take": ["product"], "return": ["product"], "handover": [], "shutter": ["bool"],
	"cash": ["int"], "ewallet": ["bool"], "utang": ["bool"],
	"grab": ["product"], "put_back": ["product"], "stock": ["product"],
	"buy": ["product", "int"], "bulk_order": ["text", "dict"], "continue": [],
	"build": ["int", "tower"], "upgrade": ["int", "text", "seen"], "sell": ["int"], "tmode": ["int"],
	"pet": ["pet"], "pet_pick": ["pet"], "pet_drop": ["num", "num", "num"], "pet_name": ["pet", "text"],
	"pet_acc": ["pet", "text"], "pet_pose": ["pet", "text"], "pet_coat": ["pet", "text"], "pet_groom": ["pet", "text"],
	"pet_trick": ["pet", "text"], "pet_wear": ["pet"], "rescue": ["pet"],
	"buy_treat": ["text", "treat", "int"], "hold_treat": ["treat"], "give_treat": ["pet"],
	"tindera_toggle": ["bool"], "take_window": ["staff", "bool"], "hire": ["staff"], "staff_off": ["staff", "bool"], "tier_up": ["seen"], "store_up": ["line", "seen"],
	"tower_unlock": ["tower"], "tower_bp": ["text"], "tower_equip": ["text", "int"],
	"gun_buy": ["gun"], "gun_up": ["gun", "seen"], "armor_up": ["seen"], "melee_buy": ["text"], "skill_up": ["skill", "seen"],
	"ending_choice": ["text"], "expedition": [], "go_home": [], "picnic": ["text"], "wish": [], "chest": ["int", "int"],
	"vehicle_buy": ["ride"], "ride": [], "buy_lot": ["int", "int"], "branch_up": ["text", "seen"],
	"skip_prep": [], "speed": ["seen"], "bakunawa_bang": [],
	"plush_grab": ["seen", "num"], "plush_fav": ["friend"], "plush_boop": ["friend"], "plush_plate": ["seen"],
	"plush_give": ["seen", "friend"],
	"gift_open": ["seen"], "bless_pick": ["seen", "int"],
	"final_skip": ["seen"],
}

## Actions that only make sense in some phases; the rest are checked by their own rules or harmless any time.
const PHASES := {
	"build": ["night", "dawn"], "upgrade": ["night", "dawn"], "sell": ["night", "dawn"], "tmode": ["night", "dawn"],
	"buy": ["day", "summary"], "grab": ["day", "summary"], "stock": ["day", "summary"],
	"rescue": ["expedition"], "buy_lot": ["expedition"], "branch_up": ["expedition"],
	"speed": ["night"], "skip_prep": ["night"], "bakunawa_bang": ["night"],
	"plush_grab": ["day", "summary", "dawn"], "plush_give": ["day", "summary", "dawn"], "plush_plate": ["day", "summary"],
	"gift_open": ["day", "summary"], "bless_pick": ["night"],
	"final_skip": ["night"],
}


## "" when the request is well formed and its phase is right, else why it was refused ("unknown", "args", "phase").
static func refusal(action: String, args: Array, phase: String) -> String:
	if not SPEC.has(action):
		return "unknown"
	if phase == "menu":
		return "phase"   # nobody is in a game
	var spec: Array = SPEC[action]
	if args.size() != spec.size():
		return "args"
	for i in args.size():
		if not _fits(args[i], spec[i]):
			return "args"
	if PHASES.has(action) and not (PHASES[action] as Array).has(phase):
		return "phase"
	return ""


static func _fits(v: Variant, kind: String) -> bool:
	match kind:
		"text":
			return v is String and (v as String).length() <= MAX_TEXT
		"int", "seen":
			return v is int and absi(v) <= int(MAX_NUM)
		"num":
			return (v is int or (v is float and is_finite(v))) and absf(v) <= MAX_NUM
		"bool":
			return v is bool
		"dict":
			return v is Dictionary and (v as Dictionary).size() <= MAX_TEXT
		"product":
			return v is String and Catalog.PRODUCTS.has(v)
		"pet":
			return v is String and PetRules.PETS.has(v)
		"tower":
			return v is String and TowerRules.TOWERS.has(v)
		"staff":
			return v is String and StaffRules.STAFF.has(v)
		"gun":
			return v is String and GunRules.GUNS.has(v)
		"skill":
			return v is String and SkillRules.SKILLS.has(v)
		"ride":
			return v is String and VehicleRules.VEHICLES.has(v)
		"treat":
			return v is String and (v == "" or PetRules.TREATS.has(v))
		"line":
			return v is String and StoreUpgrades.LINES.has(v)
		"friend":
			return v is String and (v == "" or PlushRules.FRIENDS.has(v))
	return false
