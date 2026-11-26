class_name NameRules
extends RefCounted
## The name each player types on the Host or Join screen (user: "in joining and hosting you must ask for the
## name of the user so it will display that name rather than partner only"). Shown over their head to the
## other player and in the messages about them. A name arrives over the network too, so every peer cleans it
## the same way before showing it.

const MAX_LEN := 16


## The name as it may be shown: control characters and line breaks dropped, runs of spaces collapsed, trimmed,
## cut to MAX_LEN. "" when nothing usable is left.
static func clean(raw: String) -> String:
	var out := ""
	var space := false
	for ch in raw:
		var code := ch.unicode_at(0)
		if code < 32 or code == 127:
			continue
		if ch == " ":
			space = out != ""
			continue
		if space:
			out += " "
			space = false
		out += ch
	return out.substr(0, MAX_LEN).strip_edges()


## True when `raw` leaves a usable name.
static func ok(raw: String) -> bool:
	return clean(raw) != ""


## What to call a player: their cleaned name, or `fallback` ("Partner") when they never gave one.
static func shown(raw: String, fallback := "Partner") -> String:
	var n := clean(raw)
	return n if n != "" else fallback
