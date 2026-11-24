class_name ForestMoments
extends RefCounted
## Little moments in the expedition forest, as pure rules: a picnic blanket to sit on together (both of
## you there: hearts and a full heal; alone: you save them a cushion), an old tree with words carved in a
## heart, and the stone shrines, where you can make one wish a trip (a shooting star, a little luck).
## The lines are made up for the game: sweet, forward-looking, never a claim about a real memory.

const PICNIC_TOGETHER := [
	"Two cushions, one blanket. Perfect fit.",
	"\"Subuan mo ako.\" \"Ikaw muna.\" Nobody eats for five minutes.",
	"The breeze stops just to listen to you two laugh.",
	"Next picnic: same blanket, same person. Deal?",
	"Pandesal, kesong puti, and you. Kumpleto na.",
	"A ladybug lands on both your hands at once. Lucky.",
	"You split the last turon exactly in half. Love is math.",
	"Shoulder to shoulder, watching the clouds go by. No rush.",
]
const PICNIC_ALONE := [
	"You sit and keep the other cushion free. It's theirs.",
	"The basket has two of everything. Someone packed for two.",
	"Quiet here. It would be better with them.",
	"You save half the sandwich. They'll want it later.",
]
const CARVINGS := [
	"Carved in a heart:  TAYO  (cut deep, so it lasts)",
	"Carved in a heart:  \"Dito ulit tayo, ha?\"",
	"Carved in a heart:  \"Hanggang pagtanda, sabay pa rin.\"",
	"Two initials in a heart, too worn to read. Still here, though.",
	"Carved in a heart:  \"Ikaw ang paborito kong tambayan.\"",
	"Carved in a heart:  \"Kahit saan, basta kasama ka.\"",
	"Carved in a heart:  \"Uuwi ako sa'yo. Lagi.\"",
	"Carved small, near the roots:  \"P.S. Mahal kita.\"",
]
const WISHES := [
	"A shooting star! Wish made. Secret muna.",
	"You close your eyes and wish. The flame flickers: noted.",
	"Wish made. The forest feels a little lighter.",
]
const WISHES_TOGETHER := [
	"You both wish. Neither says it out loud, but you both smile.",
	"Two wishes, one shooting star. Maybe the same wish.",
	"You wish together, pinkies linked. Secret muna.",
]
const WISH_COINS := 50
const PICNIC_HEAL := 100


## Words on the carved tree in chunk (cx, cz): the same tree always says the same thing.
static func carving(seed_value: int, cx: int, cz: int) -> String:
	return CARVINGS[absi(hash(Vector3i(cx, cz, seed_value + 7))) % CARVINGS.size()]


## Sit at the picnic in chunk `id` (once per blanket per trip). `together`: both players there.
## {"result": "ok", "together", "line", "heal"} or {"result": "done"}.
static func picnic(s: Dictionary, id: String, together: bool, rng: RandomNumberGenerator) -> Dictionary:
	var e: Dictionary = s.get("expedition", {})
	if not e.has("picnics"):
		e["picnics"] = []
	if (e.picnics as Array).has(id):
		return {"result": "done"}
	e.picnics.append(id)
	var pool: Array = PICNIC_TOGETHER if together else PICNIC_ALONE
	return {"result": "ok", "together": together, "line": pool[rng.randi() % pool.size()], "heal": PICNIC_HEAL}


## Make a wish at a shrine: once per trip, a little luck (coins). {"result": "ok", "line", "coins"} or "done".
static func wish(s: Dictionary, rng: RandomNumberGenerator, together := false) -> Dictionary:
	var e: Dictionary = s.get("expedition", {})
	if bool(e.get("wished", false)):
		return {"result": "done"}
	e["wished"] = true
	s.money = int(s.get("money", 0)) + WISH_COINS
	var pool: Array = WISHES_TOGETHER if together else WISHES
	return {"result": "ok", "line": pool[rng.randi() % pool.size()], "coins": WISH_COINS}


## 11:11 on the store clock (6 AM + clock x 12 h): a shooting star over the store and a line to wish on.
const ELEVEN_ELEVEN := (11.0 * 60.0 + 11.0 - 360.0) / 720.0
const ELEVEN_LINES := [
	"11:11. Make a wish! (The same one as yesterday? Thought so.)",
	"11:11. Close your eyes and wish for something for both of you.",
	"11:11. Wish made. The store smells like fresh pandesal.",
	"11:11. Quick, wish! ...Okay. Back to work, mahal.",
]


## Did the clock just pass 11:11 (from `before` to `now`)?
static func eleven_eleven(before: float, now: float) -> bool:
	return before < ELEVEN_ELEVEN and now >= ELEVEN_ELEVEN
