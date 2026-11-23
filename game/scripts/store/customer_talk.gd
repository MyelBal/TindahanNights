class_name CustomerTalk
extends RefCounted
## What customers say (speech bubbles), and suki: regulars who come back. After SUKI_VISITS happy visits a
## customer (one visit per day) becomes your suki: they wait longer, tip more, and greet you like family.
## s.suki = {name: happy visits}. Lines are picked by the customer's seed, so every peer shows the same text.

## Who each regular is: [sex, age]. Looks and voices follow it (a lola looks and sounds like a lola).
## sex: "f" or "m"; age: "kid", "young", "adult" or "elder".
const PEOPLE := {
	"Aling Nena": ["f", "adult"], "Mang Kanor": ["m", "adult"], "Ate Joy": ["f", "young"], "Kuya Ben": ["m", "young"],
	"Lola Pilar": ["f", "elder"], "Tita Baby": ["f", "adult"], "Totoy": ["m", "kid"], "Inday": ["f", "young"],
	"Mang Isko": ["m", "adult"], "Aling Rosa": ["f", "adult"], "Bunso": ["m", "kid"], "Kuya Jun": ["m", "young"],
	"Lolo Ambo": ["m", "elder"], "Neneng": ["f", "kid"],
}

const SUKI_VISITS := 3
const SUKI_PATIENCE := 1.3
const SUKI_TIP := 3

const LINES := {
	"order": [
		"Good morning! I'd like to buy.", "Hello, is anyone there?", "Quick one, please!",
		"Do you have this today?", "For my kids' merienda.", "Is the pandesal still warm?",
		"Sorry, I only have a big bill.", "Busy day, huh?", "My mother sent me.",
	],
	"order_suki": [
		"It's me again! The usual.", "Hello, my favorite store!", "Back again, hehe.",
		"Your store is the best in the barangay.", "I told my neighbors about you!",
	],
	"cash": ["Here's my payment.", "Keep the change? Just kidding.", "Exact change is hard, sorry."],
	"ewallet": ["I'll pay by e-wallet.", "Can I just send it?", "Check my phone, it's paid."],
	"utang": ["Can I owe you? (utang)", "List it first, I'll pay Friday.", "Put it on my tab, please?"],
	"thanks": ["Thank you!", "See you tomorrow!", "You're so fast!", "Take care!"],
	"thanks_suki": ["See you, suki!", "Love this store!", "Same time tomorrow!"],
	"sorry_suki": ["Okay lang, suki! Next time.", "No problem, I'll come back tomorrow!", "Sold out? Then I'll be first in line tomorrow."],
	"sorry": ["Sayang naman...", "Tsk. Stock up next time, ha?", "Ay, wala? I'll try the other store."],
	"angry": ["Too slow!", "I'll buy somewhere else.", "Hmph.", "I waited forever..."],
	"aswang": ["I'm sooo hungry...", "Do you sell... raw meat?", "Is anyone else home tonight?",
		"Such warm hands you have...", "Hehe. Hehehe.", "Let me in... just for a moment..."],
}


## [sex, age] for a name (unknown names: an adult, sex from the seed).
static func person(name: String, seed_value := 0) -> Array:
	return PEOPLE.get(name, ["f" if seed_value % 2 == 0 else "m", "adult"])


## Voice profile for Babble: "kid", "f_young", "m_elder", ...
static func voice_of(name: String, seed_value := 0) -> String:
	var p := person(name, seed_value)
	return "kid" if p[1] == "kid" else "%s_%s" % [p[0], p[1]]


static func line(kind: String, seed_value: int, suki := false) -> String:
	var key := kind + "_suki" if suki and LINES.has(kind + "_suki") else kind
	var l: Array = LINES.get(key, [""])
	return l[absi(seed_value) % l.size()]


static func visits(s: Dictionary, name: String) -> int:
	return int(s.get("suki", {}).get(name, 0))


static func is_suki(s: Dictionary, name: String) -> bool:
	return visits(s, name) >= SUKI_VISITS


## Host: a happy visit (counted once per customer per day). Returns true when this visit made them a suki.
static func visit(s: Dictionary, name: String) -> bool:
	if not s.has("suki"):
		s.suki = {}
	if not s.has("suki_day"):
		s.suki_day = {}
	var day := int(s.get("day", 0))
	if int(s.suki_day.get(name, -1)) == day:
		return false
	s.suki_day[name] = day
	var before := visits(s, name)
	s.suki[name] = before + 1
	return before + 1 == SUKI_VISITS


static func suki_count(s: Dictionary) -> int:
	var n := 0
	for k in s.get("suki", {}):
		if int(s.suki[k]) >= SUKI_VISITS:
			n += 1
	return n
