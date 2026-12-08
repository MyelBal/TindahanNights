class_name TouchRules
extends RefCounted
## The phone controls' arithmetic (Touch, TouchHud), kept pure so it is tested headless: the sticks, the
## two-finger pinch and twist, how big the UI draws on a given screen, which buttons a moment needs, and how
## the keyboard hints ("[F] Talk") read on a phone.

## A stick's knob stops at `radius`; inside DEAD (share of the radius) it reads zero, and pushed past SPRINT
## it also runs (the move stick: no separate run button, like most phone shooters).
const DEAD := 0.14
const SPRINT := 0.92
## A press on the fire stick that never travels this far (share of its radius) is a tap: it fires at the
## nearest creature (auto-aim) instead of where the stick points.
const AIM_TRAVEL := 0.4

## UI size settings (Touch.ui_size): how many UI pixels one inch of screen height holds. Fewer = bigger UI.
const UI_PER_INCH := [250.0, 222.0, 196.0]   # small, medium, large
## The smallest canvas any screen is laid out for (--fit-check runs there): the UI never grows so big that the
## canvas drops below it, so every panel fits and a smaller phone draws everything proportionally smaller.
## (520 high let a 20:9 phone's canvas shrink to about 1150x520: the closing screen and the armory ran off the
## right edge, user report 2026-12-03.)
const UI_MIN_H := 720.0
const UI_MIN_W := 1280.0
const DESIGN_H := 900.0     # project.godot viewport height


## The stick's value for a finger at `pos` on a stick centred at `origin`: x right, y down, length 0..1,
## zero inside the dead zone and rescaled past it so the first movement is gentle, not a jump.
static func stick(origin: Vector2, pos: Vector2, radius: float) -> Vector2:
	if radius <= 0.0:
		return Vector2.ZERO
	var v := (pos - origin) / radius
	var l := v.length()
	if l <= DEAD:
		return Vector2.ZERO
	return v / l * clampf((l - DEAD) / (1.0 - DEAD), 0.0, 1.0)


## Where the knob draws: the finger, kept within the ring.
static func knob(origin: Vector2, pos: Vector2, radius: float) -> Vector2:
	return origin + (pos - origin).limit_length(radius)


## Pushed to the rim: run.
static func sprinting(v: Vector2) -> bool:
	return v.length() >= SPRINT


## Two fingers moved from (a0, b0) to (a1, b1): zoom (distance ratio, >1 = spread), twist (radians,
## positive = clockwise on screen) and the midpoint's travel.
static func pinch(a0: Vector2, b0: Vector2, a1: Vector2, b1: Vector2) -> Dictionary:
	var d0 := a0.distance_to(b0)
	var d1 := a1.distance_to(b1)
	var zoom := 1.0 if d0 < 1.0 or d1 < 1.0 else d1 / d0
	var twist := 0.0 if d0 < 1.0 or d1 < 1.0 else wrapf((b1 - a1).angle() - (b0 - a0).angle(), -PI, PI)
	return {"zoom": zoom, "twist": twist, "pan": (a1 + b1) * 0.5 - (a0 + b0) * 0.5}


## The content scale factor that makes the UI a comfortable physical size: `window` in screen pixels, `dpi`
## its density, `size_pref` 0..2 (small, medium, large). The 1600x900 design is drawn into a canvas
## UI_PER_INCH[size] pixels per inch high, but never smaller than UI_MIN_W x UI_MIN_H (and never bigger than
## the design itself), so the text and buttons grow on a phone only as far as every screen still fits; a tablet
## or PC stays as designed (1.0).
static func ui_scale(window: Vector2, dpi: float, size_pref: int) -> float:
	if window.x <= 0.0 or window.y <= 0.0 or dpi <= 0.0:
		return 1.0
	# The canvas height Godot uses without a factor (stretch "canvas_items", aspect "expand").
	var base_h := maxf(DESIGN_H, 1600.0 * window.y / window.x)
	var floor_h := maxf(UI_MIN_H, UI_MIN_W * window.y / window.x)   # the canvas height that keeps both minimums
	var inches := window.y / dpi
	var want := maxf(floor_h, minf(inches * float(UI_PER_INCH[clampi(size_pref, 0, UI_PER_INCH.size() - 1)]), DESIGN_H))
	return maxf(1.0, base_h / want)


## The buttons a moment shows, from World.touch_context(): `ctx.mode` is "tp" (overhead fight), "fp" (first
## person fight), "store" (first person by day), "walk" (overhead, no fight), "build", "memory", "down"
## (knocked down) or "" (no controls: a menu or panel is open). "gun" opens the half-circle gun wheel (the
## phone has no hotbar). In the store a tap on the thing itself uses it, so USE shows only at a town shop's door
## (`ctx.door`; user 2026-12-08: "The stores cant be entered at morning in mobile"). What the game's own screen already offers as something to tap is left to it: Build /
## Fight mode (its button), the towers (a tap on a pad opens their cards), the big map (tap the minimap), the
## build phase's Skip.
static func buttons(ctx: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var mode := str(ctx.get("mode", ""))
	if mode == "":
		return out
	out.append("pause")
	match mode:
		"down":
			pass   # knocked down: wait for the partner (pause only)
		"walk":
			out.append_array(["use", "jump", "bag", "more"])
		"memory":
			pass   # the phone plays its part of a memory by itself (MemPilot): pause only
		"build":
			out.append("more")
		"store":
			# A tap on a shelf, box or the window uses it (TouchHud, World.tap_use): USE only at a shop's door.
			out.append_array(["jump", "bag", "more"])
			if ctx.get("door", false):
				out.append("use")
			if ctx.get("pet", false):
				out.append_array(["carry", "wear"])
			elif ctx.get("carrying", false):
				out.append("carry")
		"tp", "fp":
			out.append_array(["fire", "reload", "jump", "dash", "more", "gun"])
			if ctx.get("use", true):
				out.append("use")
			if mode == "fp":
				out.append_array(["ads", "lock"])
			if ctx.get("can_view", false):
				out.append("view")
			for k in ["heal", "melee", "throw", "kidlat"]:
				if ctx.get(k, false):
					out.append(k)
	return out


## What each button presses (Game.KEYS actions; "fire" is held, "ads" toggles the sights (TouchHud), the rest
## are taps).
const ACTIONS := {
	"fire": "shoot", "ads": "aim", "reload": "reload", "jump": "jump", "dash": "dash", "use": "interact",
	"heal": "heal", "melee": "melee", "throw": "throw", "kidlat": "kidlat", "lock": "lock", "view": "view",
	"bag": "bag", "carry": "pet_carry", "wear": "aim", "q": "cam_left", "e": "cam_right",
}
## Held while the finger is down (released with it); every other button is one press. AIM is not held: a tap
## puts the sights up and the next tap takes them down (user 2026-12-03: holding it beside the fire button and
## the look pad took a third thumb).
const HELD := ["fire", "use", "q", "e", "jump"]

## The keyboard hints in the game's text, as they read on a phone ("[F] Talk" -> "[USE] Talk"). In order: the
## longer names first ("[Click]" before "Click"), whole sentences before the words inside them. No value may
## hold a key of this table: the relabel pass reads its own output again on the next frame.
const HINTS := {
	"First person: look with the mouse, click to shoot. T to go back.":
		"First person: drag to look, FIRE to shoot, VIEW to go back.",
	"[Right-click]": "[WEAR]", "Press B to place": "Tap Build mode to place",
	"Press G to open it": "Tap ••• then Shutter to open it",
	"Shut the window!\" (G)": "Shut the window!\" (••• then Shutter)", " (keys 1-5)": "",
	"Ipo-ipo (V)": "Ipo-ipo", "Throw (G)": "Throw", "Dash (C)": "Dash", "Heal pulse (H)": "Heal pulse",
	"Press X outside to ride": "Outside, tap ••• then Ride", "with G at night": "with the throw button at night",
	"L aims the lightning and left click strikes": "KIDLAT aims the lightning and FIRE strikes",
	"the walis (V)": "the walis", "first (P).": "first (CARRY).", "Hold one up (K)": "Hold one up (••• then Next treat)",
	"[Click]": "[Tap]","[Right mouse]": "[AIM]", "[Left mouse]": "[FIRE]",
	"[F]": "[USE]", "[B]": "[BUILD]", "[T]": "[VIEW]", "[M]": "[MAP]", "[I]": "[BAG]", "[O]": "[LOADOUT]",
	"[R]": "[RELOAD]", "[C]": "[DASH]", "[H]": "[HEAL]", "[V]": "[MELEE]", "[L]": "[KIDLAT]", "[X]": "[RIDE]",
	"[N]": "[SKIP]", "[J]": "[SPEED]", "[K]": "[TREAT]", "[Z]": "[BALL]", "[Y]": "[PETS]", "[P]": "[CARRY]",
	"[Space]": "[JUMP]", "[Shift]": "[stick to the edge]", "[Tab]": "[NEXT]", "[Ctrl]": "[LOCK]",
	"[Esc]": "[Back]", "[G]": "[THROW]", "[1-5]": "[the bar]", "[WASD]": "[the stick]", "WASD": "the stick",
	"Hold F ": "Hold USE ", "Press F ": "Press USE ",
	"Right-click": "Hold AIM", "right-click": "hold AIM", "Right click": "Hold AIM", "right click": "hold AIM",
	"Left-click": "Tap", "left-click": "tap", "Click": "Tap", "click": "tap", "the mouse": "your finger",
	"mouse wheel": "pinch", "Scroll": "Pinch", "scroll": "pinch",
}
## The key names a button's label drops on a phone: the button is what you press ("Skip build phase  [N]").
static var _key_tag: RegEx


## A button the player moved (the layout editor) is kept in inches (times the control size) from the screen
## corner nearest to it, or from the middle of the bottom or top edge, so the same layout fits a narrower or
## wider phone and a button never ends up off the screen. `c`: its centre on a screen whose safe area is
## `safe`, `u` UI pixels per inch; `s` its size (1 = as designed).
static func layout_entry(c: Vector2, safe: Rect2, u: float, s := 1.0) -> Dictionary:
	var fx := (c.x - safe.position.x) / maxf(1.0, safe.size.x)
	var ax := 0.0 if fx < 0.34 else (0.5 if fx < 0.66 else 1.0)
	var ay := 0.0 if c.y < safe.get_center().y else 1.0
	var d := (c - _anchor(safe, ax, ay)) / maxf(u, 1.0)
	return {"ax": ax, "ay": ay, "dx": d.x, "dy": d.y, "s": clampf(s, LAYOUT_MIN_S, LAYOUT_MAX_S)}


## Where a moved button's centre is now (inside the safe area).
static func layout_pos(e: Dictionary, safe: Rect2, u: float) -> Vector2:
	var c := _anchor(safe, float(e.get("ax", 0.0)), float(e.get("ay", 0.0))) \
		+ Vector2(float(e.get("dx", 0.0)), float(e.get("dy", 0.0))) * u
	return c.clamp(safe.position, safe.end)


const LAYOUT_MIN_S := 0.6
const LAYOUT_MAX_S := 1.6


static func _anchor(safe: Rect2, ax: float, ay: float) -> Vector2:
	return safe.position + safe.size * Vector2(ax, ay)


## Test flag --touch-script: "T:down:I:X,Y;T:drag:I:X,Y;T:up:I:X,Y;..." (seconds, finger, window share
## 0..1) -> [{t, kind, i, at}] sorted by time. Bad parts are skipped.
static func parse_script(spec: String) -> Array:
	var out: Array = []
	for part in spec.split(";", false):
		var f := part.split(":")
		if f.size() < 4 or not (f[1] in ["down", "drag", "up"]):
			continue
		var xy := f[3].split(",")
		if xy.size() != 2:
			continue
		out.append({"t": float(f[0]), "kind": f[1], "i": int(f[2]), "at": Vector2(float(xy[0]), float(xy[1]))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	return out


## `text` as it should read with the phone controls on: key names become the buttons' names.
static func touchify(text: String) -> String:
	# Cached: the relabel pass asks for every visible label every frame.
	var done: Variant = _touchified.get(text)
	if done != null:
		return done
	var out := text
	for k: String in HINTS:
		out = out.replace(k, HINTS[k])
	if _touchified.size() >= TOUCHIFY_CACHE:
		_touchified.clear()   # counters and timers make new strings all the time: start over, never grow
	_touchified[text] = out
	return out
const TOUCHIFY_CACHE := 512
static var _touchified := {}


## The memory scenes' prompts say what to press ("Hold F... she's kind of cute.", "Walk home together. Both hold
## W and stay close.", "[F] next"). A phone plays its part by itself (MemPilot), so it shows only the sentences
## that name no key, the first letter made a capital: "She's kind of cute.", "Walk home together.". A prompt that
## is all instruction becomes "". Keys are bare F, W, Q, E, "A and D" / "A or D" (a bare A is a word) or [bracketed].
static func pilot_prompt(text: String) -> String:
	if _sentence == null:
		_sentence = RegEx.create_from_string("[^.!?]+(?:\\.\\.\\.|[.!?])*")
		_key = RegEx.create_from_string("(?<![\\w'])[FWQE](?![\\w'])|\\bA (?:and|or) D\\b|\\[[^\\]]+\\]")
	var kept: Array[String] = []
	for part in _sentence.search_all(text):
		var piece := part.get_string().strip_edges()
		if piece != "" and _key.search(piece) == null:
			kept.append(piece)
	var out := " ".join(kept)
	return out.left(1).to_upper() + out.substr(1)
static var _sentence: RegEx
static var _key: RegEx


## First person with FIRE held: a creature within ASSIST_CONE degrees of the crosshair pulls the view its way,
## harder the closer it already is; within FRICTION_CONE the finger's own look slows so it does not overshoot.
const ASSIST_CONE := 7.0
const ASSIST_RATE := 70.0     # degrees a second at the crosshair
const ASSIST_RANGE := 26.0    # metres
const FRICTION_CONE := 3.5
const FRICTION := 0.6


## `angles`: Vector2(yaw, pitch) in degrees from the crosshair to each creature in range. Returns the degrees
## to turn this frame, toward the nearest by angle and never past it.
static func aim_assist(angles: Array, dt: float) -> Vector2:
	var best := Vector2.ZERO
	var off := ASSIST_CONE
	for a: Vector2 in angles:
		if a.length() < off:
			off = a.length()
			best = a
	return best.limit_length(ASSIST_RATE * (1.0 - off / ASSIST_CONE) * dt) if off < ASSIST_CONE else Vector2.ZERO


static func look_friction(angles: Array) -> float:
	for a: Vector2 in angles:
		if a.length() < FRICTION_CONE:
			return FRICTION
	return 1.0


## Whether the move stick is there: not while knocked down (pause only) or in a memory (the phone plays it).
static func has_stick(mode: String) -> bool:
	return mode not in ["down", "memory"]


## A button's `text` on a phone: its key hint dropped ("Shutter  [G]" -> "Shutter").
static func strip_keys(text: String) -> String:
	if text.find("[") < 0:
		return text
	if _key_tag == null:
		_key_tag = RegEx.create_from_string("\\s*\\[(?:[A-Z0-9]|Esc|Tab|Ctrl|Shift|Space|Enter|1-5|Click|Right mouse|Left mouse)\\]")
	return _key_tag.sub(text, "", true).strip_edges()


## Left-handed play is the right-handed layout seen in a mirror: nothing is laid out twice. `p`, `r` as
## designed (right-handed); applying it again gives the original back, so the layout editor stores the
## right-handed place and a moved button changes sides with the rest.
static func hand(p: Vector2, safe: Rect2, left: bool) -> Vector2:
	return Vector2(safe.position.x + safe.end.x - p.x, p.y) if left else p


static func hand_rect(r: Rect2, safe: Rect2, left: bool) -> Rect2:
	if left:
		r.position.x = safe.position.x + safe.end.x - r.end.x
	return r


## The smallest target a fingertip hits reliably, in UI pixels.
const TAP_MIN := 64.0


## Grow a button to a fingertip, never shrink one.
static func fit_tap(b: BaseButton) -> void:
	b.custom_minimum_size = b.custom_minimum_size.max(Vector2(TAP_MIN, TAP_MIN))
