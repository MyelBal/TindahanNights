class_name VitalsNotch
extends RefCounted
## The fight's vitals at the bottom centre (user 2026-12-03: "put the character's health bar and bullets at the
## bottom ... notch type design connected to the border of the screen"): a dark tab rising from the screen's
## bottom edge, health on its left wing, the rounds on its right, and the gun in hand as a round medallion in
## the middle that sits over the tab's top edge. On a phone the medallion is the gun button itself (TouchHud
## draws it there), so the tab leaves a gap for it.
##
## The rounds count down from white to red as the magazine empties, and a reload ends with a pump: the number
## swells and settles and the pips pop back in, left to right.
##
## CombatHud owns the state (the hit trail, the pump clock) and calls `draw` with a dictionary each frame; the
## arithmetic here is pure so it is tested headless.

const INK := Color("1e1a2e")
const LINE := Color("f1e4c4")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const WHITE := Color(1, 1, 1)
const EMPTY_RED := Color("ff3b30")
const HP_RED := Color("e8433d")

const PC := {"h": 58.0, "wing": 280.0, "slant": 30.0, "medal": 30.0}
const PHONE := {"h": 62.0, "wing": 210.0, "slant": 24.0}
const RADIUS := 14.0          # the tab's rounded top corners
const PUMP_SEC := 0.5         # how long the reload's pump lasts
const HURT_SEC := 0.35        # how long the health wing flashes after a hit


## The rounds' colour: white with a full magazine, warming through orange to red as it empties.
static func ammo_color(ammo: int, mag: int) -> Color:
	if mag <= 0:
		return WHITE
	var spent := 1.0 - clampf(float(ammo) / float(mag), 0.0, 1.0)
	return WHITE.lerp(EMPTY_RED, smoothstep(0.0, 1.0, spent))


## The ammo number's size `t` seconds into the pump (1.0 before and after it): swells fast, settles slower.
static func pump_scale(t: float) -> float:
	if t < 0.0 or t >= PUMP_SEC:
		return 1.0
	var k := t / PUMP_SEC
	return 1.0 + 0.5 * sin(PI * minf(1.0, k * 1.6)) * (1.0 - k)


## How many pips show `t` seconds into the pump (they fill left to right over its first 60%).
static func pump_pips(t: float, ammo: int) -> int:
	if t < 0.0 or t >= PUMP_SEC:
		return ammo
	return mini(ammo, int(ceil(float(ammo) * clampf(t / (PUMP_SEC * 0.6), 0.0, 1.0))))


## The tab's outline: a trapezoid standing on the bottom edge `bottom`, its top `top_w` wide at `top`, sides
## slanting out `slant` to the edge, top corners rounded. With `bump` > 0 the top edge rises in an arch of that
## radius round `bump_c` (the gun's cradle), so the medallion is part of the tab's own shape.
static func shape(cx: float, top: float, bottom: float, top_w: float, slant: float, bump := 0.0,
		bump_c := Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var l := cx - top_w * 0.5
	var r := cx + top_w * 0.5
	pts.append(Vector2(l - slant, bottom))
	_corner(pts, Vector2(l, top), Vector2(l - slant, bottom), Vector2(r, top))
	var dy := top - bump_c.y
	if bump > absf(dy):
		# From where the arch leaves the top edge on the left, up over the circle, down to the right foot (angles
		# grow clockwise on screen, so the way over the top is from a0 up to a1).
		var foot := sqrt(bump * bump - dy * dy)
		var a0 := fposmod(atan2(dy, -foot), TAU)
		var a1 := fposmod(atan2(dy, foot), TAU)
		if a1 < a0:
			a1 += TAU
		for i in 25:
			pts.append(bump_c + Vector2.from_angle(lerpf(a0, a1, float(i) / 24.0)) * bump)
	_corner(pts, Vector2(r, top), Vector2(l, top), Vector2(r + slant, bottom))
	pts.append(Vector2(r + slant, bottom))
	return pts


static func _corner(pts: PackedVector2Array, p: Vector2, from: Vector2, to: Vector2) -> void:
	var a := p + (from - p).normalized() * RADIUS
	var b := p + (to - p).normalized() * RADIUS
	for i in 6:   # a quadratic curve from a to b with p as its control point
		var t := float(i) / 5.0
		pts.append(a.lerp(p, t).lerp(p.lerp(b, t), t))


## Where the tab is: {cx, top, bottom, wing, gap, h} for a canvas `size`. `phone`: {center, r} of the gun
## button (TouchHud), or {} on a PC.
static func layout(size: Vector2, phone: Dictionary) -> Dictionary:
	if phone.is_empty():
		var h: float = PC.h
		return {"cx": size.x * 0.5, "top": size.y - h, "bottom": size.y, "wing": PC.wing, "gap": PC.medal * 2.0 + 18.0,
			"h": h, "slant": PC.slant, "medal": PC.medal}
	var c: Vector2 = phone.center
	var r := float(phone.r)
	# The tab's top a little under the button's centre: the button sits in it like the medallion does on a PC,
	# and the round buttons of the fire cluster (their lowest one) stay clear above the wings.
	var top := c.y + r * 0.35
	# The gun button is drawn here as the notch's medallion (TouchHud keeps only its touch area), so it reads as
	# part of the HUD (user 2026-12-03: "integrate the gun selection button to it").
	return {"cx": c.x, "top": top, "bottom": size.y, "wing": PHONE.wing, "gap": r * 2.0 + 16.0, "h": size.y - top,
		"slant": PHONE.slant, "medal": r - 3.0, "medal_c": c, "wheel": true}


## Draw it. `d`: layout() plus hp (0..100), trail (0..100), hurt_t, gun, ammo, mag, reload (0..1 while
## reloading, else -1), pump_t (seconds since the reload ended, -1 none), key (the reload key's name, "" on a
## phone), font.
static func draw(ci: CanvasItem, d: Dictionary) -> void:
	var f: Font = d.font
	var cx: float = d.cx
	var top: float = d.top
	var bottom: float = d.bottom
	var wing: float = d.wing
	var gap: float = d.gap
	var top_w := wing * 2.0 + gap
	var now := Time.get_ticks_msec() / 1000.0
	# --- the tab
	var medal := float(d.medal)
	var mc: Vector2 = d.get("medal_c", Vector2(cx, top + 4.0))
	var bump := medal + 9.0 if medal > 0.0 else 0.0
	var pts := shape(cx, top, bottom + 2.0, top_w, float(d.slant), bump, mc)
	ci.draw_colored_polygon(pts, Color(INK, 0.9))
	var inner := shape(cx, top + 5.0, bottom + 2.0, top_w - 10.0, float(d.slant), maxf(0.0, bump - 5.0), mc)
	ci.draw_colored_polygon(inner, Color(1, 1, 1, 0.03))
	var rim := pts.slice(1, pts.size() - 1)   # the sides and the top: the bottom edge is the screen's
	ci.draw_polyline(rim, Color(LINE, 0.85), 1.8, true)
	ci.draw_polyline(inner.slice(1, inner.size() - 1), Color(GOLD, 0.22), 1.0, true)
	var mid := (top + minf(bottom, top + float(d.h))) * 0.5   # the wings' centre line
	# --- left wing: health
	var hp := clampf(float(d.hp) / 100.0, 0.0, 1.0)
	var low := hp <= 0.3
	var lx := cx - gap * 0.5 - wing + 18.0
	var heart := 26.0
	var pulse := (1.0 + 0.12 * sin(now * 9.0)) if low else 1.0
	Icons.draw(ci, "heart", Rect2(Vector2(lx, mid - heart * 0.5 * pulse), Vector2(heart, heart) * pulse), HP_RED)
	var num_w := 44.0
	var bar := Rect2(lx + heart + 10.0, mid - 8.0, wing - heart - 10.0 - num_w - 26.0, 16.0)
	var fill := Color("ff2d2d").lerp(HP_RED, absf(sin(now * 8.0))) if low else HP_RED
	Ornate.bar(ci, bar, hp, fill, clampf(float(d.trail) / 100.0, 0.0, 1.0))
	var hurt := clampf(1.0 - float(d.hurt_t) / HURT_SEC, 0.0, 1.0) if float(d.hurt_t) >= 0.0 else 0.0
	if hurt > 0.0:
		ci.draw_rect(bar.grow(3.0), Color(EMPTY_RED, 0.55 * hurt), false, 2.0)
	var hp_col := CREAM.lerp(Color("ff8a7a"), hurt) if not low else Color("ff8a7a")
	_text(ci, f, Vector2(bar.end.x + 8.0, mid + 8.0), str(int(d.hp)), 22, hp_col, HORIZONTAL_ALIGNMENT_LEFT, num_w + 10.0)
	# --- the medallion (a PC: the gun in hand; a phone's is the gun button)
	var reload := float(d.reload)
	if medal > 0.0:
		var mr := medal
		var press := float(d.get("press", 0.0))   # a phone: the finger on it (TouchHud's press animation)
		mr *= 1.0 - 0.06 * press
		ci.draw_circle(mc, mr + 3.0, Color(INK, 0.95).lerp(Color("3a2a10"), press))
		ci.draw_arc(mc, mr + 3.0, 0, TAU, 40, Color(LINE, 0.85).lerp(GOLD, press), 1.8, true)
		ci.draw_arc(mc, mr - 2.0, 0, TAU, 40, Color(GOLD, 0.35), 1.0, true)
		# The gun in hand, plain white.
		Icons.draw(ci, str(d.gun), Rect2(mc - Vector2(mr, mr) * 0.6, Vector2(mr, mr) * 1.2), WHITE)
		if bool(d.get("wheel", false)):   # a phone: a small gold caret says a tap opens the gun wheel
			var tip := mc + Vector2(0, -mr * 0.8)
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-mr * 0.15, mr * 0.1), tip + Vector2(0, -mr * 0.06),
				tip + Vector2(mr * 0.15, mr * 0.1)]), GOLD)
		if reload >= 0.0:
			ci.draw_arc(mc, mr + 7.0, -PI * 0.5, -PI * 0.5 + TAU * reload, 40, GOLD, 3.0, true)
		var pk := pump_scale(float(d.pump_t))
		if pk > 1.0:
			ci.draw_arc(mc, mr + 7.0 + (pk - 1.0) * 30.0, 0, TAU, 40, Color(GOLD, (pk - 1.0) * 1.6), 2.5, true)
	# --- right wing: the rounds
	var rx := cx + gap * 0.5 + 16.0
	var rw := wing - 30.0
	var mag := int(d.mag)
	var ammo := maxi(int(d.ammo), 0)
	var col := ammo_color(ammo, mag)
	if ammo == 0 and reload < 0.0:
		col = EMPTY_RED.lerp(WHITE, 0.25 * absf(sin(now * 7.0)))
	var pip_y := mid + 9.0
	if reload >= 0.0:
		_text(ci, f, Vector2(rx, mid + 2.0), "RELOADING", 15, GOLD, HORIZONTAL_ALIGNMENT_LEFT, rw)
		var track := Rect2(rx, pip_y, rw, 7.0)
		ci.draw_rect(track, Color(0, 0, 0, 0.45))
		ci.draw_rect(Rect2(track.position, Vector2(track.size.x * reload, track.size.y)), GOLD)
		return
	# The count: big, in the rounds' colour, swelling on the pump; the magazine small beside it.
	var scale := pump_scale(float(d.pump_t))
	var big := 26
	var count := str(ammo)
	var cw := f.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var anchor := Vector2(rx + cw * 0.5, mid - 4.0)
	ci.draw_set_transform(anchor, 0.0, Vector2(scale, scale))
	_text(ci, f, Vector2(-cw * 0.5, 9.0), count, big, col, HORIZONTAL_ALIGNMENT_LEFT, cw + 4.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_text(ci, f, Vector2(rx + cw + 4.0, mid + 4.0), "/%d" % mag, 15, Color(CREAM, 0.6), HORIZONTAL_ALIGNMENT_LEFT, 60.0)
	if ammo == 0:
		var hint := "[%s] RELOAD" % d.key if str(d.key) != "" else "RELOAD"
		_text(ci, f, Vector2(rx + cw + 40.0, mid + 4.0), hint, 13, col, HORIZONTAL_ALIGNMENT_LEFT, rw - cw - 40.0)
	# The pips: one per round, in the rounds' colour; spent ones a faint outline.
	if mag <= 0:
		return
	var shown := pump_pips(float(d.pump_t), ammo)
	var step := rw / float(mag)
	var pw := clampf(step - 2.0, 2.0, 9.0)
	for i in mag:
		var px := rx + i * step
		var r := Rect2(px, pip_y + 3.0, pw, 8.0)
		if i < shown:
			if float(d.pump_t) >= 0.0 and i == shown - 1 and scale > 1.0:
				r = r.grow(1.5)   # the pip just popped in
			ci.draw_rect(r, col)
		else:
			ci.draw_rect(r, Color(CREAM, 0.16), false, 1.0)


static func _text(ci: CanvasItem, f: Font, at: Vector2, text: String, size: int, col: Color, align: int, width: float) -> void:
	ci.draw_string_outline(f, at, text, align, width, size, 5, Color(INK, 0.9))
	ci.draw_string(f, at, text, align, width, size, col)
