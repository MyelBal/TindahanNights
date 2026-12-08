class_name BookRules
extends RefCounted
## The Talaan, the creature book the two share: s.book = {kind: kills}, counted by the host. Only the kinds in
## ENTRIES exist in it (anything else is ignored), and the siege never writes in it.

const FIRST_PAY := 50   # pesos, once per kind
const GOLD_AT := 100    # kills for a gold frame

## kind -> [a line of its folklore, how to beat it], in the book's order.
const ENTRIES := {
	"walker": ["A neighbour by day, a hunter by night. Salt and garlic keep it off.", "Slow and plain. Any tower will do."],
	"runner": ["It cries like a lost baby to lure travellers off the path.", "Quick but frail. Slow it down."],
	"brute": ["A dark giant who smokes a cigar high up in an old balete tree.", "Very tough. Focus your fire."],
	"flyer": ["It splits at the waist and flies off on bat wings, leaving its legs behind.", "It flies. Cannons cannot reach it."],
	"duwende": ["Say \"tabi tabi po\" when you pass their mound.", "Small and many. Splash damage clears them."],
	"santelmo": ["A ball of fire over fields and rivers, said to be a wandering soul.", "It flies. Cannons cannot reach it."],
	"sigbin": ["It is said to walk backwards, head between its hind legs, unseen.", "Hidden in the dark. Get close, or light it with a Parol."],
	"nuno": ["An old dwarf of the anthill. Disturb his home and you fall ill.", "Kill it first: it heals the others."],
	"bungisngis": ["A giant of Tagalog tales who laughs at everything.", "Shoot the eye while it laughs."],
	"batibat": ["An Ilocano tree spirit who sits on sleepers when her tree is cut.", "Shoot her while she sits by a tower."],
	"balbal": ["In Palawan tales it steals the dead and leaves a banana trunk behind.", "Kill it first, or fight away from it."],
	"bakunawa": ["The sea serpent that swallows moons. Banged pots make it let go.", "Bang the pots until it reels, then strike."],
	"boss": ["The horse-headed trickster who leads travellers astray.", "Keep every tower on him."],
	"boss_aswang": ["Capiz is the province most tied to aswang tales.", "Deal with her helpers, then her."],
	"boss_kapre": ["A kapre guards his tree and is said to spare the polite.", "Huge and slow. Build deep along his road."],
	"boss_sitan": ["The Tagalog keeper of Kasanaan, the place of suffering.", "Purify your towers and never stop firing."],
	"pontianak": ["A Malay spirit whose coming is told by the scent of frangipani.", "Any tower will do."],
	"toyol": ["A Malay child spirit, kept to steal coins.", "Small and fast. Splash damage clears them."],
	"jiangshi": ["The hopping corpse of Chinese tales, arms held stiff.", "Very tough. Focus your fire."],
	"penanggalan": ["A Malay head that flies at night with its insides trailing.", "It flies. Cannons cannot reach it."],
	"krasue": ["A floating head of Thai tales that glows in the dark.", "It flies. Cannons cannot reach it."],
	"boss_jiangshi": ["A paper charm on the brow is said to hold a jiangshi still.", "Huge and slow. Build deep along its road."],
	"boss_penanggalan": ["Thorny leaves were hung at windows to snag her.", "Keep every tower on her."],
	"boss_pontianak": ["When her cry sounds faint, they say, she is near.", "Keep every tower on her."],
}


static func kills(s: Dictionary, kind: String) -> int:
	var book: Variant = s.get("book")
	if not book is Dictionary:
		return 0
	var n: Variant = book.get(kind, 0)
	return maxi(0, int(n)) if n is int or n is float else 0


static func found(s: Dictionary) -> int:
	var n := 0
	for kind in ENTRIES:
		if kills(s, kind) > 0:
			n += 1
	return n


## Host: one `kind` was killed. True when it is the first ever (FIRST_PAY is then already paid).
static func record(s: Dictionary, kind: String) -> bool:
	if not ENTRIES.has(kind) or SiegeRules.on(s):
		return false
	var n := kills(s, kind)
	if not s.get("book") is Dictionary:
		s["book"] = {}
	s.book[kind] = n + 1
	if n > 0:
		return false
	s["money"] = int(s.get("money", 0)) + FIRST_PAY
	return true
