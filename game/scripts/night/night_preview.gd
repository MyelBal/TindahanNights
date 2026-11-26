class_name NightPreview
extends RefCounted
## The build phase's "what is coming" line. A late night has nine kinds and the full list wrapped to two
## lines mid-name ("... 1 Kapre / Lord"): bosses come first, then the most numerous kinds, MAX_KINDS names
## at most, and the rest summed as "+N more".

const MAX_KINDS := 6


## `counts`: creature type -> how many tonight. "" when nothing comes.
static func line(counts: Dictionary) -> String:
	var kinds := []
	for t in counts:
		if int(counts[t]) > 0:
			kinds.append(str(t))
	kinds.sort_custom(func(a: String, b: String) -> bool:
		var ba := a.begins_with("boss")
		var bb := b.begins_with("boss")
		if ba != bb:
			return ba   # bosses first: the one thing to plan for
		if int(counts[a]) != int(counts[b]):
			return int(counts[a]) > int(counts[b])
		return a < b)   # a steady order for ties
	var parts := []
	var rest := 0
	for i in kinds.size():
		if i < MAX_KINDS:
			parts.append("%d %s" % [int(counts[kinds[i]]), FolkloreModels.display_name(kinds[i])])
		else:
			rest += int(counts[kinds[i]])
	if rest > 0:
		parts.append("+%d more" % rest)
	return ", ".join(parts)
