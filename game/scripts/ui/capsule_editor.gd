class_name CapsuleEditor
extends Control
## The host's secret memory-capsule setup (Ctrl+Shift+L anywhere): names, month count, the letter (start
## from a template, then write in your own words), photos and videos copied into user://capsule. Videos
## that are not .ogv are converted with ffmpeg if it is installed (Godot only plays Ogg Theora).
## Preview opens the capsule as it will appear in chapter 5.

signal closed

const PLUM := Color("2b1d2e")
const CARD := Color("3a2a3f")
const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")

var data: Dictionary = {}
var _to: LineEdit
var _from: LineEdit
var _months: SpinBox
var _title: LineEdit
var _letter: TextEdit
var _photos: GridContainer
var _videos: VBoxContainer
var _status: Label
var _dialog: FileDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
	data = CapsuleRules.load_data()
	DirAccess.make_dir_recursive_absolute(CapsuleRules.dir)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 48)
	m.add_theme_constant_override("margin_top", 28)
	m.add_theme_constant_override("margin_bottom", 24)
	add_child(m)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 16)
	m.add_child(main)
	var head := HBoxContainer.new()
	var ht := VBoxContainer.new()
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ht.add_child(_l("SECRET  ·  ONLY THE HOST SEES THIS", 14, ROSE))
	ht.add_child(_l("Memory Capsule", 40, GOLD))
	head.add_child(ht)
	_status = _l("", 16, DIM)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status)
	main.add_child(head)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _phone():
		# A phone's screen is short: the letter and the photos scroll (drag) instead of running off the bottom.
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(body)
		main.add_child(sc)
	else:
		main.add_child(body)
	body.add_child(_letter_side())
	body.add_child(_media_side())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	var hint := _l("Saved on this phone. Tap the title's heart three times to open this again." if _phone()
		else "Saved on this computer in user://capsule. Ctrl+Shift+L opens this again.", 14, DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(hint)
	# In a running game the host can open it for both players right now.
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs and gs.is_host() and str(gs.s.get("phase", "menu")) != "menu":
		var now := UiKit.button("Open it now (both)", ROSE, "lg")
		now.pressed.connect(func() -> void:
			_save()
			gs.s.capsule_opened = true
			gs.host_event("capsule_open", {})
			closed.emit()
			queue_free())
		foot.add_child(now)
	# From the title screen: play the whole Monthsarry chapter alone, as she will see it, on a throwaway
	# save (the real one is untouched), then come back here.
	var w := get_tree().current_scene
	if w and w.has_method("watch_chapter") and not bool(w.get("_in_game")) and gs and gs.chapters.has(5):
		var watch := UiKit.button("Watch the Monthsarry scene", Color("ffb3c7"), "lg")
		watch.pressed.connect(func() -> void:
			_save()
			closed.emit()
			queue_free()
			w.watch_chapter(5))
		foot.add_child(watch)
	var prev := UiKit.button("Preview", Color("8fd3c7"), "lg")
	prev.pressed.connect(_preview)
	foot.add_child(prev)
	var done := UiKit.button("Save and close", GOLD, "lg")
	done.pressed.connect(func() -> void:
		_save()
		closed.emit()
		queue_free())
	foot.add_child(done)
	main.add_child(foot)
	_refresh_media()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(PLUM.darkened(0.3), 0.98))


func _letter_side() -> Control:
	var p := _card()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.2
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_to = _field(row, "To", str(data.get("to", "")), "her name")
	_from = _field(row, "From", str(data.get("from", "")), "your name")
	row.add_child(_l("Months", 15, DIM))
	_months = SpinBox.new()
	_months.min_value = 1
	_months.max_value = 600
	_months.value = int(data.get("months", 1))
	row.add_child(_months)
	v.add_child(row)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	_title = _field(trow, "Title", str(data.get("title", "")), "Happy Monthsarry!")
	v.add_child(trow)
	v.add_child(_l("START FROM A TEMPLATE (then make it yours)", 13, DIM))
	var tf := HFlowContainer.new()
	tf.add_theme_constant_override("h_separation", 8)
	tf.add_theme_constant_override("v_separation", 8)
	for name in CapsuleRules.TEMPLATES:
		var b := UiKit.button(name, CREAM, "sm")
		b.pressed.connect(func() -> void:
			_collect()
			_letter.text = CapsuleRules.fill(CapsuleRules.TEMPLATES[name], data)
			_status.text = "Template \"%s\" added: now write it your way." % name)
		tf.add_child(b)
	v.add_child(tf)
	v.add_child(_l("THE LETTER", 13, DIM))
	_letter = TextEdit.new()
	_letter.text = str(data.get("letter", ""))
	_letter.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_letter.placeholder_text = "Write your letter here..."
	_letter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_letter.add_theme_font_size_override("font_size", 18)
	v.add_child(_letter)
	return p


func _media_side() -> Control:
	var p := _card()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var ph := HBoxContainer.new()
	var pl := _l("PHOTOS", 13, DIM)
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pl)
	var add := UiKit.button("Add photos...", ROSE, "sm")
	add.pressed.connect(func() -> void: _pick(true))
	ph.add_child(add)
	v.add_child(ph)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 260)
	_photos = GridContainer.new()
	_photos.columns = 5
	_photos.add_theme_constant_override("h_separation", 8)
	_photos.add_theme_constant_override("v_separation", 8)
	sc.add_child(_photos)
	v.add_child(sc)
	var vh := HBoxContainer.new()
	var vl := _l("VIDEOS", 13, DIM)
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vh.add_child(vl)
	if _phone():
		# A phone video (.mp4) must be converted with ffmpeg, which only the PC has.
		vh.add_child(_l("Add videos on the PC", 13, DIM))
	else:
		var addv := UiKit.button("Add videos...", ROSE, "sm")
		addv.pressed.connect(func() -> void: _pick(false))
		vh.add_child(addv)
	v.add_child(vh)
	_videos = VBoxContainer.new()
	v.add_child(_videos)
	return p


func _pick(photos: bool) -> void:
	if _dialog:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_dialog.use_native_dialog = true
	_dialog.title = "Add photos" if photos else "Add videos"
	var exts: Array = CapsuleRules.IMAGE_EXT if photos else CapsuleRules.VIDEO_EXT
	var pattern := ", ".join(exts.map(func(e: String) -> String: return "*." + e))
	_dialog.filters = PackedStringArray(["%s ; %s" % [pattern, "Photos" if photos else "Videos"]])
	_dialog.files_selected.connect(_add_files)
	add_child(_dialog)
	_dialog.popup_centered(Vector2i(900, 600))


func _add_files(paths: PackedStringArray) -> void:
	var added := 0
	for src in paths:
		if src.begins_with("content://") or CapsuleRules.ext(src) == "":
			added += 1 if _add_picked_photo(src) else 0
			continue
		if CapsuleRules.needs_convert(src):
			_convert_video(src)
			continue
		var name := CapsuleRules.next_name(data, src)
		if DirAccess.copy_absolute(src, ProjectSettings.globalize_path(CapsuleRules.dir + "/" + name)) == OK:
			if CapsuleRules.add_media(data, name) == "ok":
				added += 1
	_status.text = "Added %d file(s)." % added if added > 0 else _status.text
	_save()
	_refresh_media()


## A photo from the Android picker (a content:// address): its bytes are read through Godot's file access
## (which opens those addresses), its type taken from its first bytes, and a copy kept with the capsule.
func _add_picked_photo(src: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(src)
	var e := CapsuleRules.image_ext_from_bytes(bytes.slice(0, 16))
	if e == "":
		_status.text = "That file is not a photo (JPG, PNG or WEBP)."
		return false
	var name := CapsuleRules.next_name(data, "photo." + e)
	var f := FileAccess.open(CapsuleRules.dir + "/" + name, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return CapsuleRules.add_media(data, name) == "ok"


func _phone() -> bool:
	var t := get_node_or_null("/root/Touch")
	return t != null and bool(t.active)


## Convert a phone video (.mp4 ...) to .ogv with ffmpeg in the background, if ffmpeg is installed.
func _convert_video(src: String) -> void:
	var ff := CapsuleSendCopy.ffmpeg()
	if ff == "":
		_status.text = "This video needs ffmpeg to convert it (or add an .ogv file)."
		return
	var name := CapsuleRules.next_name(data, src, "ogv")
	var dst := ProjectSettings.globalize_path(CapsuleRules.dir + "/" + name)
	var pid := OS.create_process(ff, ["-y", "-i", src, "-vf", "scale='min(960,iw)':-2", "-c:v", "libtheora", "-q:v", "7",
		"-c:a", "libvorbis", "-q:a", "4", dst])
	if pid <= 0:
		_status.text = "Could not start ffmpeg."
		return
	# Its poster frame for the memory wall (video_001.ogv.jpg), taken from the source half a second in.
	OS.create_process(ff, ["-y", "-ss", "0.5", "-i", src, "-frames:v", "1", "-vf", "scale=480:-2", dst + ".jpg"])
	CapsuleRules.add_media(data, name)
	_status.text = "Converting %s in the background..." % src.get_file()
	_save()
	_refresh_media()


func _refresh_media() -> void:
	for c in _photos.get_children():
		c.queue_free()
	for name in data.photos:
		var box := VBoxContainer.new()
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(110, 110)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var img := Image.load_from_file(ProjectSettings.globalize_path(CapsuleRules.dir + "/" + name))
		if img:
			tr.texture = ImageTexture.create_from_image(CapsuleRules.pixelate(img, 64))
		box.add_child(tr)
		var x := UiKit.button("Remove", Color("5a4a5f"), "sm")
		x.pressed.connect(func() -> void: _remove(name))
		box.add_child(x)
		_photos.add_child(box)
	for c in _videos.get_children():
		c.queue_free()
	for name in data.videos:
		var row := HBoxContainer.new()
		var l := _l(name, 15, CREAM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var x := UiKit.button("Remove", Color("5a4a5f"), "sm")
		x.pressed.connect(func() -> void: _remove(name))
		row.add_child(x)
		_videos.add_child(row)
	if data.photos.is_empty():
		_photos.add_child(_l("No photos yet.", 15, DIM))


func _remove(name: String) -> void:
	CapsuleRules.remove_media(data, name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CapsuleRules.dir + "/" + name))
	_save()
	_refresh_media()


func _collect() -> void:
	data.to = _to.text.strip_edges()
	data.from = _from.text.strip_edges()
	data.months = int(_months.value)
	data.title = _title.text.strip_edges() if _title.text.strip_edges() != "" else "Happy Monthsarry!"
	data.letter = _letter.text


func _save() -> void:
	_collect()
	if CapsuleRules.save(data):
		_status.text = "Saved."


func _preview() -> void:
	_save()
	var v := CapsuleView.new()
	v.data = data
	add_child(v)


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var b := StyleBoxFlat.new()
	b.bg_color = CARD
	b.set_corner_radius_all(16)
	b.set_content_margin_all(20)
	p.add_theme_stylebox_override("panel", b)
	return p


func _field(row: HBoxContainer, label: String, value: String, placeholder: String) -> LineEdit:
	row.add_child(_l(label, 15, DIM))
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(150, 0)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(e)
	return e


static func _l(text: String, px: int, color: Color, wrap := false) -> Label:
	return SummaryScreen.text_label(text, px, color, wrap)
