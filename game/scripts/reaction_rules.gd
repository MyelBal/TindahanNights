class_name ReactionRules
extends RefCounted
## How your partner reacts when you pat their head (first person, in the store). The mood depends on the
## moment: hurt or low on health -> worried, many pats in a row -> clingy then lovey, a long quiet day ->
## happy to see you, sometimes excited, and now and then teary-eyed. Lines differ for him and for her.

const PET_REACH := 1.7   # meters: closer than this to pet anyone

const LINES := {
	"her": {
		"happy": ["Hehe ♥", "Hi you ♥", "*smiles*"],
		"excited": ["Oh! Again! ♥", "Yay ♥♥", "*bounces*"],
		"lovey": ["♥♥♥", "I like this...", "*leans in* ♥"],
		"clingy": ["Don't stop...", "*holds your arm*", "Five more minutes ♥"],
		"worried": ["Are you okay?", "Be careful...", "*checks on you*"],
		"teary": ["*teary eyes*", "You're too sweet...", "Sniff... ♥"],
		"resting": ["*sleepy smile*", "Mm... ♥", "*yawns*"],
	},
	"him": {
		"happy": ["Heh ♥", "Hey there", "*grins*"],
		"excited": ["Oh! ♥", "Again? Okay!", "*fist pump*"],
		"lovey": ["♥♥", "...okay this is nice", "*blushes*"],
		"clingy": ["Stay a bit?", "*leans on you*", "Don't go yet"],
		"worried": ["You alright?", "Let's be careful", "*worried look*"],
		"teary": ["*sniff* ...allergies", "You're the best", "*teary grin*"],
		"resting": ["*half asleep*", "Mm... hi", "*stretches*"],
	},
}


## pats_recent: pats in the last 20 s (including this one); hp_frac: their health 0..1;
## idle: seconds since they last moved; roll: 0..1 random.
static func mood(pats_recent: int, hp_frac: float, idle: float, roll: float) -> String:
	if hp_frac < 0.4:
		return "worried"
	if pats_recent >= 6:
		return "lovey"
	if pats_recent >= 4:
		return "clingy"
	if roll < 0.08:
		return "teary"
	if idle > 20.0:
		return "resting"
	if pats_recent >= 2 or roll > 0.75:
		return "excited"
	return "happy"


static func line(look: String, m: String, roll: float) -> String:
	var l: Array = LINES.get(look, LINES.her).get(m, ["♥"])
	return l[clampi(int(roll * l.size()), 0, l.size() - 1)]


static func in_reach(a: Vector3, b: Vector3) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() <= PET_REACH
