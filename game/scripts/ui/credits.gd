class_name Credits
extends RefCounted
## The credits and every license the game must carry: the engine (Godot, MIT) and the two fonts (SIL Open
## Font License 1.1, full texts shipped in res://fonts). Everything else (voxel models, effects, sounds,
## music) is made in code for this game. Shown from the pause menu (Credits).

const FONT_LICENSES := ["res://fonts/OFL-Fredoka.txt", "res://fonts/OFL-Nunito.txt"]


## The opening lines: who made it and for whom.
static func header() -> String:
	return "\n".join([
		"TINDAHAN NIGHTS",
		"A little store, two of us, and the long nights.",
		"",
		"Made with love, as a Christmas gift, by him for her.",
		"Queenchie and Queenie play themselves.",
		"",
		"All voxel models, effects, sounds and music are made in code for this game.",
		"Store, school, food and movie names are parodies; no real brands.",
	])


## Engine and font credits with their full license texts.
static func licenses() -> String:
	var out := PackedStringArray()
	out.append("MADE WITH GODOT ENGINE")
	out.append("This game uses Godot Engine, available under the following license:")
	out.append(Engine.get_license_text())
	out.append("")
	out.append("FONTS")
	out.append("Fredoka and Nunito, licensed under the SIL Open Font License, Version 1.1.")
	for p in FONT_LICENSES:
		if FileAccess.file_exists(p):
			out.append("")
			out.append(FileAccess.get_file_as_string(p).strip_edges())
	return "\n".join(out)


static func text() -> String:
	return header() + "\n\n" + licenses()
