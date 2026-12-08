class_name CutsceneSpec
extends RefCounted
## What one cutscene is, as data: its length, its stage, the subtitles, the title card and the sounds. Cutscene
## plays it. Pure rules (line_at, cues_due) are static so tests can reach them without a scene tree.

var id := ""
var length := 6.0                 # seconds; the scene ends by itself here
## Diorama: built by the spec's maker, freed by Cutscene. Must have `var cam: Camera3D` and
## `func scene_time(t: float, delta: float) -> void`, called every frame.
var stage: Node3D
var live := false                 # true: the stage goes into the real world and its cam takes the view
var lines: Array = []             # [[at, seconds, text], ...] subtitles
var title_at := -1.0              # < 0: no title
var title := ""
var subtitle := ""
var title_sec := 2.2
var cues: Array = []              # [[at, sfx name, volume_db, semitones], ...] each played once
var music := ""                   # "" = leave the music alone; else started at 0 and the old choice restored at the end
var tap_hearts := false           # taps pop hearts; skip is a button (and the keys)

const LINE_FADE := 0.35           # a subtitle's fade in and out (seconds)


## The subtitle on screen at `t`: {"text", "alpha"}; text "" (alpha 0) when none. `lines` is [[at, seconds, text]].
static func line_at(lines: Array, t: float) -> Dictionary:
	for l in lines:
		var at := float(l[0])
		var sec := float(l[1])
		if t >= at and t < at + sec:
			var a := minf((t - at) / LINE_FADE, (at + sec - t) / LINE_FADE)
			return {"text": str(l[2]), "alpha": clampf(a, 0.0, 1.0)}
	return {"text": "", "alpha": 0.0}


## The cues with from_t <= at < to_t. Called with each frame's [previous, now) pair, so every cue is due in exactly
## one frame however uneven the steps are.
static func cues_due(cues: Array, from_t: float, to_t: float) -> Array:
	var due: Array = []
	for c in cues:
		var at := float(c[0])
		if at >= from_t and at < to_t:
			due.append(c)
	return due
