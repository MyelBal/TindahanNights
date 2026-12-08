class_name TutorialUI
extends CanvasLayer
## "How to play": illustrated pages built from real screenshots of the game (res://tutorial/*.jpg).
## A contents list on the left, the picture and the explanation on the right, keys drawn as keycaps.
## Opens from the title screen, the pause menu, and once automatically on the first new game.
## Left/Right (or A/D) turn pages, Esc closes. Works while the game is paused.

signal closed

## [title, picture, text]. In the text, {W} becomes a keycap.
const PAGES := [
	["Welcome to Tindahan Nights", "title",
		"Run a little sari-sari store together, then defend it from folklore creatures at night.\n\n"
		+ "[b]Every day goes like this:[/b]\n"
		+ "1. [color=#ffd166]Day[/color]: serve customers in first person.\n"
		+ "2. [color=#ffd166]Closing time[/color]: count the money and shop.\n"
		+ "3. [color=#c9bfff]Night[/color]: build towers and fight in third person.\n"
		+ "4. [color=#ff9ad5]Dawn[/color]: explore the forest beyond the portal, then sleep.\n\n"
		+ "Pick [b]Him[/b] or [b]Her[/b] on the title screen. Play solo, or host and let your partner join."],
	["Moving and the camera", "fight",
		"{W}{A}{S}{D} move.   [b]Mouse[/b] looks and aims.   {Space} jumps; small steps are hopped automatically.   Hold {Shift} to sprint.\n\n"
		+ "[b]Outside (third person):[/b]\n"
		+ "{Q} / {E} rotate the camera around you.\n"
		+ "Hold the [b]right mouse button[/b] (or the middle one) [b]and drag[/b] to turn and tilt the view.\n"
		+ "[b]Mouse wheel[/b] zooms in and out.\n\n"
		+ "{Esc} pauses (settings, campaign, this guide).   {F2} FPS counter.   {F3} graphics quality."],
	["Serving customers", "serve",
		"Customers line up outside the window. The one in front shows their [b]order card[/b] (top right): items, total and how they pay.\n\n"
		+ "The little bar over each head is their [b]patience[/b]. Too slow and they leave angry, and your reputation drops.\n\n"
		+ "Happy customers sometimes leave a tip. Serve the same person happily on 3 different days and they become your [color=#ff9ad5]suki[/color]: a regular who waits longer and tips more."],
	["Picking the order", "shelf",
		"Look at a shelf: the prompt at the center tells you what it holds.\n\n"
		+ "[b]Left click[/b] takes one item and puts it on the tray on the counter. Repeat until every line of the order card is green.\n\n"
		+ "Clicked the wrong thing? Click the [b]tray[/b] to put the last item back.\n\n"
		+ "When the order is complete, click the [b]window[/b] to hand it over. Then the customer pays."],
	["Cash and change", "cash",
		"The cash register shows the [b]Total[/b] and what they [b]Paid[/b].\n\n"
		+ "Change = Paid minus Total. Click the coins and bills to count it out, [b]Undo[/b] fixes a mistake, then press [b]Give change[/b].\n\n"
		+ "[color=#ff8a8a]Too little[/color]: they complain and you count again.\n"
		+ "[color=#ffd166]Too much[/color]: they happily take it, and the extra is your loss.\n"
		+ "Exactly right: ka-ching, and often a tip."],
	["E-wallet receipts", "ewallet",
		"Some customers pay with [b]GPera[/b] or [b]Mayamaya Pay[/b]. Compare their phone with the list on the left:\n"
		+ "amount, sent to [b]Tindahan Natin[/b], the store number, [b]today's date[/b], and a 13-digit reference.\n\n"
		+ "Anything wrong (or a strange logo)? Press [b]It's fake![/b]. Accepting a fake loses the sale; refusing a real one angers the customer.\n\n"
		+ "[b]Utang:[/b] a customer may ask to owe you. Writing it in the listahan counts as a loss today; saying no costs a little reputation."],
	["Restocking", "stock",
		"Empty shelves mean customers cannot get what they want.\n\n"
		+ "Walk to the [b]bodega[/b] (the storeroom at the back), click a [b]box[/b] to carry it, then click the shelf with the same product to fill it.\n\n"
		+ "Cold drinks live in the [b]fridge[/b]: click its door to open it.\n\n"
		+ "Running low on boxes? Buy more from the supplier at closing time."],
	["Closing time: Results", "results",
		"At 6 PM the store closes and the Results board shows sales, tips and losses.\n\n"
		+ "Here you spend your money:\n"
		+ "- [b]Restock[/b]: buy boxes for tomorrow.\n"
		+ "- [b]Upgrade the store[/b]: Dale, then Osev, PureG and SN Save No (needs money and reputation).\n"
		+ "- [b]Staff[/b]: a tindera serves, a restocker fills shelves (they take a daily wage).\n"
		+ "- [b]Armory[/b]: guns, upgrades and armor, shared by both of you.\n\n"
		+ "Press [b]Close the store, Night[/b] when you are ready."],
	["Night: build your defense", "build",
		"Night starts with a [b]build phase[/b] (2:30). Red [color=#ff6b6b]INCOMING[/color] arrows travel each path the creatures will use, and the top line says what is coming. Then the fight, until sunrise: [b]4 waves[/b] at first, more as December goes on, each tougher and stranger than the last.\n\n"
		+ "Press {B} for build mode, then click a glowing [b]pad[/b] beside a path and choose a tower:\n"
		+ "[b]Turret[/b] (fast), [b]Albularyo Tower[/b] (magic splash), [b]Lantaka Cannon[/b] (heavy splash), [b]Asin Shrine[/b] (slows everything near it).\n\n"
		+ "{N} starts the night early; in the fight it calls the next wave once the current one is all out (bonus money). {J} runs the night at 2x (the waves, the clock and the creatures; your towers and you keep your speed). {T} switches first and third person. Every creature you defeat pays a bounty. The NEXT WAVE timer under the night badge counts down to each wave."],
	["The Armory: more towers", "kidlat",
		"You bring [b]five[/b] tower kinds into each night (keys {1} - {5} in build mode). In the closing summary's [b]Armory[/b] you unlock new kinds over the days and choose your loadout:\n\n"
		+ "[b]Bakod[/b] (a bamboo fence across the path), [b]Tanod Outpost[/b] (tanods who block the path), [b]Parol Beacon[/b] (towers in its glow hit harder), [b]Lechon Pit[/b] (sets creatures on fire), [b]Kampanaryo[/b] (a bell that stuns), [b]Jeepney Garage[/b] (vehicles roll out of a hatch by the store and ram), [b]Air Base[/b] (jets loop overhead) and the [b]Kulog Coil[/b] (a thunderbolt tower, the hardest to get).\n\n"
		+ "The Armory also sells the [b]bolo[/b] (a stronger {V}), [b]tsinelas[/b] to throw with {G}, and [b]Kidlat[/b]: {L} shows a target that follows the middle of the screen, left click strikes there. Every skill levels up to 3 there too (wider, longer, more, a new colour)."],
	["Towers: upgrade and evolve", "tower",
		"Click any tower to see its range circle, stats and its own damage numbers.\n\n"
		+ "- [b]Upgrade[/b] to level 2.\n"
		+ "- At level 3 it [b]EVOLVES[/b]: pick one of two forms, each with a different power.\n"
		+ "- [b]Target[/b] chooses who it shoots: first in line, strongest, or nearest.\n"
		+ "- [b]Sell[/b] gives back 70%.\n\n"
		+ "Cannons cannot hit flying creatures, so mix your towers."],
	["Fighting the creatures", "creatures",
		"[b]Left click[/b] shoots.   {R} reloads.   {1} - {4} switch guns.\n"
		+ "Hold [b]Right mouse[/b] to lock on to the creature under your cursor (in first person {Ctrl} toggles it; {Tab} for the next).   {V} Ipo-ipo: spin and hit everything around you, knocking it back.   {C} dash.   {H} heal pulse (heals your partner too).   {G} throws a tsinelas and {L} aims Kidlat (left click strikes, {L} again cancels), once you own them.\n\n"
		+ "[b]Aswang[/b] walk, [b]Tiyanak[/b] run, [b]Kapre[/b] hit hard, the [b]Manananggal[/b] flies straight over the houses. Bosses wear crowns and have a health bar at the top.\n\n"
		+ "If you go down, your partner holds {F} next to you to revive you. Keep the store's hearts above zero until dawn!"],
	["Dawn and the expedition", "expedition",
		"At dawn the store is repaired and a glowing [b]EXPEDITION[/b] portal opens. Walk into it.\n\n"
		+ "In the endless forest:\n"
		+ "- {F} opens glowing [b]chests[/b]. The further out, the more coins.\n"
		+ "- {F} at a [b]LOT FOR SALE[/b] opens a branch store that pays you every morning. {F} at your branch upgrades it.\n"
		+ "- A [b]WARP[/b] stone beside each branch ({F}) hops you to the next branch, and from the last one back to the HOME portal.\n"
		+ "- Lost pets wait in clearings: follow the pink [b]heart[/b] on the map and press {F} to bring them home.\n"
		+ "- Creatures ambush explorers. The forest has three minutes of daylight: at [b]dusk[/b] wisps and duwende come out, and at sunset the portal pulls you home.\n\n"
		+ "Walk into the [b]HOME[/b] portal to sleep and start the next day."],
	["Pets, map and campaign", "campaign",
		"[b]Pets[/b] move into the store over the first days (two get lost in the forest: rescue them!). Click them to pet them (3 times a day) and their bond grows, with perks for the store and help at night. [b]Right click[/b] a pet for its panel: name, accessories, poses, tricks, grooming and coat colors. {K} holds up a treat (buy them in Restock) and the pets come running; {P} picks a pet up and puts it down, even on the counter or a shelf.\n\n"
		+ "{M} (or a click on the round minimap) opens the map: red dots are creatures, the gold square is your store.\n\n"
		+ "The green line under the top bar is your [b]campaign chapter[/b]. Finish its goal for a reward. {Esc} then [b]Campaign[/b] lists them all."],
	["Playing together", "map",
		"One player presses [b]Host a game[/b]; the title screen shows their address. The other types it and presses [b]Join partner[/b].\n\n"
		+ "Over the internet, install the free [b]Tailscale[/b] app on both laptops and use the address it shows (see docs/play-online.md).\n\n"
		+ "You share one wallet, one store and one save. The host's game saves every morning and at closing time; [b]Continue[/b] on the title screen picks it up.\n\n"
		+ "That's everything. Have fun, and look after each other!"],
]

## The same pages on a phone, for those whose PC text names a key, a click or the mouse (page index -> text):
## the same facts and numbers, the buttons named as they read on screen. Change a PAGES entry, change this too.
const TOUCH_TEXT := {
	1: "Push the [b]left stick[/b] to move, all the way to the rim to run.   Drag on the right side to look and aim.   [b]JUMP[/b] jumps; small steps are hopped automatically.\n\n"
		+ "[b]Outside (third person):[/b]\n"
		+ "Drag with one finger to turn and tilt the view.\n"
		+ "[b]Pinch[/b] to zoom in and out; twist two fingers to rotate.\n\n"
		+ "[b]II[/b] pauses (settings, campaign, this guide). In Settings you can move and resize every button.",
	3: "Look at a shelf: the prompt at the center tells you what it holds.\n\n"
		+ "[b]Tap the shelf[/b] to take one item and put it on the tray on the counter. Repeat until every line of the order card is green.\n\n"
		+ "Took the wrong thing? Tap the [b]tray[/b] to put the last item back.\n\n"
		+ "When the order is complete, tap the [b]window[/b] to hand it over. Then the customer pays.",
	4: "The cash register shows the [b]Total[/b] and what they [b]Paid[/b].\n\n"
		+ "Change = Paid minus Total. Tap the coins and bills to count it out, [b]Undo[/b] fixes a mistake, then tap [b]Give change[/b].\n\n"
		+ "[color=#ff8a8a]Too little[/color]: they complain and you count again.\n"
		+ "[color=#ffd166]Too much[/color]: they happily take it, and the extra is your loss.\n"
		+ "Exactly right: ka-ching, and often a tip.",
	6: "Empty shelves mean customers cannot get what they want.\n\n"
		+ "Walk to the [b]bodega[/b] (the storeroom at the back), tap a [b]box[/b] to carry it, then tap the shelf with the same product to fill it.\n\n"
		+ "Cold drinks live in the [b]fridge[/b]: tap its door to open it.\n\n"
		+ "Running low on boxes? Buy more from the supplier at closing time.",
	8: "Night starts with a [b]build phase[/b] (2:30). Red [color=#ff6b6b]INCOMING[/color] arrows travel each path the creatures will use, and the top line says what is coming. Then the fight, until sunrise: [b]4 waves[/b] at first, more as December goes on, each tougher and stranger than the last.\n\n"
		+ "Tap [b]Build mode[/b], then tap a glowing [b]pad[/b] beside a path and choose a tower:\n"
		+ "[b]Turret[/b] (fast), [b]Albularyo Tower[/b] (magic splash), [b]Lantaka Cannon[/b] (heavy splash), [b]Asin Shrine[/b] (slows everything near it).\n\n"
		+ "[b]Skip[/b] starts the night early; in the fight [b]•••[/b] then Call next wave brings the next one once the current one is all out (bonus money). Speed 1x / 2x runs the waves, the clock and the creatures faster; your towers and you keep your speed. [b]VIEW[/b] switches first and third person. Every creature you defeat pays a bounty. The NEXT WAVE timer under the night badge counts down to each wave.",
	9: "You bring [b]five[/b] tower kinds into each night. In the closing summary's [b]Armory[/b] you unlock new kinds over the days and choose your loadout:\n\n"
		+ "[b]Bakod[/b] (a bamboo fence across the path), [b]Tanod Outpost[/b] (tanods who block the path), [b]Parol Beacon[/b] (towers in its glow hit harder), [b]Lechon Pit[/b] (sets creatures on fire), [b]Kampanaryo[/b] (a bell that stuns), [b]Jeepney Garage[/b] (vehicles roll out of a hatch by the store and ram), [b]Air Base[/b] (jets loop overhead) and the [b]Kulog Coil[/b] (a thunderbolt tower, the hardest to get).\n\n"
		+ "The Armory also sells the [b]bolo[/b] (a stronger melee spin), [b]tsinelas[/b] to throw with the slipper button, and [b]Kidlat[/b]: the lightning button shows a target that follows the middle of the screen, [b]FIRE[/b] strikes there. Every skill levels up to 3 there too (wider, longer, more, a new colour).",
	10: "Tap any tower to see its range circle, stats and its own damage numbers.\n\n"
		+ "- [b]Upgrade[/b] to level 2.\n"
		+ "- At level 3 it [b]EVOLVES[/b]: pick one of two forms, each with a different power.\n"
		+ "- [b]Target[/b] chooses who it shoots: first in line, strongest, or nearest.\n"
		+ "- [b]Sell[/b] gives back 70%.\n\n"
		+ "Cannons cannot hit flying creatures, so mix your towers.",
	11: "[b]FIRE[/b] shoots; drag it to aim.   [b]RELOAD[/b] reloads.   The gun button switches guns.\n"
		+ "In first person [b]AIM[/b] raises the sights and [b]LOCK[/b] keeps your view on one creature. Ipo-ipo (the bolo button): spin and hit everything around you, knocking it back.   [b]DASH[/b] dashes.   The heart button is a heal pulse (heals your partner too).   Tsinelas and Kidlat have their own buttons once you own them.\n\n"
		+ "[b]Aswang[/b] walk, [b]Tiyanak[/b] run, [b]Kapre[/b] hit hard, the [b]Manananggal[/b] flies straight over the houses. Bosses wear crowns and have a health bar at the top.\n\n"
		+ "If you go down, your partner holds [b]USE[/b] next to you to revive you. Keep the store's hearts above zero until dawn!",
	12: "At dawn the store is repaired and a glowing [b]EXPEDITION[/b] portal opens. Walk into it.\n\n"
		+ "In the endless forest:\n"
		+ "- [b]USE[/b] opens glowing [b]chests[/b]. The further out, the more coins.\n"
		+ "- [b]USE[/b] at a [b]LOT FOR SALE[/b] opens a branch store that pays you every morning. [b]USE[/b] at your branch upgrades it.\n"
		+ "- A [b]WARP[/b] stone beside each branch ([b]USE[/b]) hops you to the next branch, and from the last one back to the HOME portal.\n"
		+ "- Lost pets wait in clearings: follow the pink [b]heart[/b] on the map and tap [b]USE[/b] to bring them home.\n"
		+ "- Creatures ambush explorers. The forest has three minutes of daylight: at [b]dusk[/b] wisps and duwende come out, and at sunset the portal pulls you home.\n\n"
		+ "Walk into the [b]HOME[/b] portal to sleep and start the next day.",
	13: "[b]Pets[/b] move into the store over the first days (two get lost in the forest: rescue them!). Tap them to pet them (3 times a day) and their bond grows, with perks for the store and help at night. Look at a pet and tap [b]WEAR[/b] for its panel: name, accessories, poses, tricks, grooming and coat colors. [b]•••[/b] then Next treat holds up a treat (buy them in Restock) and the pets come running; [b]CARRY[/b] picks a pet up and puts it down, even on the counter or a shelf.\n\n"
		+ "Tap the round [b]minimap[/b] to open the map: red dots are creatures, the gold square is your store.\n\n"
		+ "The green line under the top bar is your [b]campaign chapter[/b]. Finish its goal for a reward. [b]II[/b] then [b]Campaign[/b] lists them all.",
	14: "Both of you join the [b]same Wi-Fi[/b], or one turns on a phone [b]hotspot[/b] and the other connects to it.\n\n"
		+ "One player taps [b]Host a new game[/b]. The other taps [b]Join partner[/b] and taps the game under [b]GAMES ON THIS WI-FI[/b].\n\n"
		+ "You share one wallet, one store and one save. The host's game saves every morning and at closing time; [b]Continue[/b] on the title screen picks it up.\n\n"
		+ "That's everything. Have fun, and look after each other!",
}

## A swipe turns the page on a phone: this far across, and not much up or down (that is a scroll).
const SWIPE_X := 160.0
const SWIPE_Y := 90.0

const KEYCAP :="[bgcolor=#ffd166][color=#2b1d2e][b] %s [/b][/color][/bgcolor]"

var page := 0
var _root: Control
var _title: Label
var _pic: TextureRect
var _body: RichTextLabel
var _count: Label
var _toc: VBoxContainer
var _prev: Button
var _next: Button
var _body_scroll: ScrollContainer   # phones: the finger drags this (a RichTextLabel's own bar cannot be)


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func open(at := 0) -> void:
	visible = true
	_show(at)


func close() -> void:
	visible = false
	closed.emit()


## "{W}" -> keycap BBCode.
static func keycaps(text: String) -> String:
	var out := ""
	var i := 0
	while i < text.length():
		var c := text[i]
		if c == "{":
			var j := text.find("}", i)
			if j > i:
				out += KEYCAP % text.substr(i + 1, j - i - 1)
				i = j + 1
				continue
		out += c
		i += 1
	return out


static func page_text(i: int, touch: bool) -> String:
	return TOUCH_TEXT[i] if touch and TOUCH_TEXT.has(i) else PAGES[i][2]


## The phone controls are on (headless tests have no autoloads).
func _touch() -> bool:
	var t := get_node_or_null("/root/Touch")
	return t != null and t.active


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.07, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16 if _touch() else 40)
	_root.add_child(margin)
	var panel := UiKit.panel(UiKit.GOLD, UiKit.PLUM, 24)
	margin.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	panel.add_child(outer)
	# Header
	var head := HBoxContainer.new()
	outer.add_child(head)
	head.add_child(UiKit.label("HOW TO PLAY", 30, UiKit.GOLD, false))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_count = UiKit.label("", 18, UiKit.CREAM.darkened(0.2), false)
	head.add_child(_count)
	var x := UiKit.button("Close", UiKit.CREAM, "sm")
	x.pressed.connect(close)
	head.add_child(x)
	# Body: contents list + page
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 22)
	outer.add_child(mid)
	var toc_scroll := ScrollContainer.new()
	toc_scroll.custom_minimum_size = Vector2(270, 0)
	toc_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(toc_scroll)
	_toc = VBoxContainer.new()
	_toc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toc.add_theme_constant_override("separation", 4)
	toc_scroll.add_child(_toc)
	for i in PAGES.size():
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, PAGES[i][0]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_show.bind(i))
		_toc.add_child(b)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	mid.add_child(right)
	_title = UiKit.label("", 28, UiKit.CREAM, false)
	right.add_child(_title)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 22)
	right.add_child(row)
	var frame := PanelContainer.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color("140d16")
	fs.set_corner_radius_all(8)
	fs.set_border_width_all(3)
	fs.border_color = UiKit.GOLD.darkened(0.3)
	fs.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", fs)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 16.0 / 9.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_WIDTH_CONTROLS_HEIGHT
	aspect.alignment_vertical = AspectRatioContainer.ALIGNMENT_BEGIN
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect.size_flags_stretch_ratio = 1.7
	row.add_child(aspect)
	aspect.add_child(frame)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pic.custom_minimum_size = Vector2(400, 300)
	frame.add_child(_pic)
	if _touch():   # fingertip-high buttons leave less height: the picture shrinks instead of running under them
		aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
		aspect.size_flags_stretch_ratio = 1.1
		_pic.custom_minimum_size = Vector2(320, 180)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = false
	_body.scroll_active = true
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body_size := 22 if _touch() else 18
	_body.add_theme_font_size_override("normal_font_size", body_size)
	_body.add_theme_font_size_override("bold_font_size", body_size)
	_body.add_theme_color_override("default_color", UiKit.CREAM)
	_body.add_theme_constant_override("line_separation", 5)
	if _touch():
		_body_scroll = ScrollContainer.new()
		_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_body.fit_content = true
		_body.scroll_active = false
		row.add_child(_body_scroll)
		_body_scroll.add_child(_body)
	else:
		row.add_child(_body)
	# Footer
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	outer.add_child(foot)
	_prev = UiKit.button("< Back", UiKit.CREAM, "md")
	_prev.custom_minimum_size.x = 180
	_prev.pressed.connect(func() -> void: _show(page - 1))
	foot.add_child(_prev)
	_next = UiKit.button("Next >", UiKit.GOLD, "md")
	_next.custom_minimum_size.x = 220
	_next.pressed.connect(func() -> void:
		if page >= PAGES.size() - 1:
			close()
		else:
			_show(page + 1))
	foot.add_child(_next)
	foot.add_child(UiKit.label("Swipe or tap Next" if _touch() else "Arrow keys turn pages, Esc closes",
			15, UiKit.CREAM.darkened(0.35), false))
	if _touch():
		for b: Button in [x, _prev, _next] + _toc.get_children():
			b.custom_minimum_size.y = 64   # a fingertip


func _show(i: int) -> void:
	page = clampi(i, 0, PAGES.size() - 1)
	var p: Array = PAGES[page]
	_title.text = p[0]
	var path := "res://tutorial/%s.jpg" % p[1]
	_pic.texture = load(path) if ResourceLoader.exists(path) else null
	_body.text = keycaps(page_text(page, _touch()))
	if _body_scroll:
		_body_scroll.scroll_vertical = 0
	else:
		_body.scroll_to_line(0)
	_count.text = "Page %d of %d   " % [page + 1, PAGES.size()]
	_prev.disabled = page == 0
	_next.text = "Got it!" if page == PAGES.size() - 1 else "Next >"
	for j in _toc.get_child_count():
		var b := _toc.get_child(j) as Button
		var on := j == page
		b.add_theme_color_override("font_color", UiKit.GOLD if on else UiKit.CREAM.darkened(0.3))
		b.add_theme_color_override("font_hover_color", UiKit.GOLD.lightened(0.2))


var _swipe_from := Vector2.INF


## The phone's finger reaches the game as the left mouse button (Touch), so a swipe is a press and a release.
func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT or not _touch():
		return
	if event.pressed:
		_swipe_from = event.position
		return
	var d: Vector2 = event.position - _swipe_from
	_swipe_from = Vector2.INF
	if d.is_finite() and not event.canceled and absf(d.x) > SWIPE_X and absf(d.y) < SWIPE_Y:
		_show(page - signi(int(d.x)))


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed:
		return
	match event.keycode:
		KEY_ESCAPE:
			close()
		KEY_RIGHT, KEY_D:
			if page < PAGES.size() - 1:
				_show(page + 1)
		KEY_LEFT, KEY_A:
			_show(page - 1)
		_:
			return
	get_viewport().set_input_as_handled()
