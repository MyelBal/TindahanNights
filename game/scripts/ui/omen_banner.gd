class_name OmenBanner
extends Control
## The dawn screen's voice from below (OmenRules): the screen darkens, his line comes word by word in his
## voice (Sfx.omen), then it fades and the dawn report is back. It never takes input: the report's buttons
## work under it, so a player who wants to move on is never held.

const FADE_IN := 0.6
const FADE_OUT := 1.2
const WORDS_FROM := 0.4   # the first word comes a moment after the dark

var text := ""
var _t := 0.0
var _line: Label


func _init(line := "") -> void:
	text = line


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := ColorRect.new()
	shade.color = Color(Color("0c0303"), 0.97)   # the report must not read through his words
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 80
	v.offset_right = -80
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var who := Label.new()
	who.text = OmenRules.SPEAKER.to_upper()
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.add_theme_font_size_override("font_size", 16)
	who.add_theme_color_override("font_color", Color("a33a3a"))
	v.add_child(who)
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_size_override("font_size", 34)
	_line.add_theme_color_override("font_color", Color("e9c6bb"))   # the finale's subtitle colors (FinalScene)
	_line.add_theme_color_override("font_outline_color", Color("1a0606"))
	_line.add_theme_constant_override("outline_size", 10)
	v.add_child(_line)
	modulate.a = 0.0
	Sfx.omen(text, OmenRules.VOICE_SEC)


func _process(delta: float) -> void:
	_t += delta
	modulate.a = minf(clampf(_t / FADE_IN, 0.0, 1.0), clampf((OmenRules.SHOW_SEC - _t) / FADE_OUT, 0.0, 1.0))
	var words := text.split(" ")
	var k := clampf((_t - WORDS_FROM) / (OmenRules.VOICE_SEC * 0.8), 0.0, 1.0)
	_line.text = " ".join(words.slice(0, int(ceil(k * words.size()))))
	if _t >= OmenRules.SHOW_SEC:
		queue_free()
