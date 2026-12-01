class_name Credits
extends RefCounted
## The credits and every license the game must carry: the engine (Godot, MIT) and the two fonts (SIL Open
## Font License 1.1, full texts shipped in res://fonts), the MIT shader code, and the CC0 music tracks in res://music (MUSIC; the
## same list as game/music/CREDITS.md). Everything else (voxel models, effects, sounds, the other music) is made
## in code for this game. Shown from the pause menu (Credits).

const FONT_LICENSES := ["res://fonts/OFL-Fredoka.txt", "res://fonts/OFL-Nunito.txt"]
## Shader code by others (MIT): the full texts must travel with the game.
const SHADER_LICENSE := "res://licenses/glsl-studies.txt"
## The music that is not made in code: [where it plays, title, author, license]. CC0 needs no credit; they are
## named anyway, as thanks.
const MUSIC := [
	["Night", "Post Apocalyptic Wastelands (Horror Atmosphere)", "Juhani Junkala (SubspaceAudio)", "CC0"],
	["Boss", "Heavy Boss Battle 1", "MintoDog", "CC0"],
	["Final night and final boss", "Epic Boss Battle", "Juhani Junkala (SubspaceAudio)", "CC0"],
	["Forest", "Cathedral in the forest (ambient loop)", "congusbongus", "CC0"],
]


## The opening lines: who made it and for whom.
static func header() -> String:
	return "\n".join([
		"TINDAHAN NIGHTS",
		"A little store, two of us, and the long nights.",
		"",
		"Made with love, as a Christmas gift, by him for her.",
		"Queenchie and Queenie play themselves.",
		"",
		"All voxel models, effects and sounds, and the day, dawn and memory music, are made in code for this game.",
		"Store, school, food and movie names are parodies; no real brands.",
	])


## Engine and font credits with their full license texts.
static func licenses() -> String:
	var out := PackedStringArray()
	out.append("MADE WITH GODOT ENGINE")
	out.append("This game uses Godot Engine, available under the following license:")
	out.append(Engine.get_license_text())
	out.append("")
	out.append("MUSIC (from OpenGameArt.org)")
	for m in MUSIC:
		out.append("%s: \"%s\" by %s (%s)" % m)
	out.append("")
	out.append("FONTS")
	out.append("Fredoka and Nunito, licensed under the SIL Open Font License, Version 1.1.")
	for p in FONT_LICENSES:
		if FileAccess.file_exists(p):
			out.append("")
			out.append(FileAccess.get_file_as_string(p).strip_edges())
	out.append("")
	out.append("SHADERS (the portal, the water and the combat effects)")
	if FileAccess.file_exists(SHADER_LICENSE):
		out.append(FileAccess.get_file_as_string(SHADER_LICENSE).strip_edges())
	return "\n".join(out)


static func text() -> String:
	return header() + "\n\n" + licenses()
