class_name TierNews
extends RefCounted
## "What's new" at a store tier, read from the same tables the game plays by, so the card can never promise
## something the store does not have.

const MAX_LINES := 3


## Up to three lines for the step from `tier - 1` to `tier` (empty for the sari-sari store).
static func lines(tier: int) -> Array[String]:
	var out: Array[String] = []
	if tier < 2 or tier > StoreTiers.TIERS.size():
		return out
	var windows := StoreLayout.windows(tier)
	if windows > StoreLayout.windows(tier - 1):
		out.append("%d serving windows, up from %d" % [windows, StoreLayout.windows(tier - 1)])
	var goods := Catalog.new_at(tier)
	if not goods.is_empty():
		var names: Array[String] = []
		for pid in goods.slice(0, 2):
			names.append(str(Catalog.info(pid).name))
		var more := " and more" if goods.size() > names.size() else ""
		out.append("%d new goods: %s%s" % [goods.size(), ", ".join(names), more])
	if StoreLayout.restockers(tier) > StoreLayout.restockers(tier - 1):
		out.append("Room for a second restocker")
	var deeper := StoreTiers.shelf_max({"store_tier": tier}) - StoreTiers.shelf_max({"store_tier": tier - 1})
	if deeper > 0:
		out.append("Every shelf holds %d more" % deeper)
	var dearer := roundi((float(StoreTiers.TIERS[tier - 1].price) / float(StoreTiers.TIERS[tier - 2].price) - 1.0) * 100.0)
	if dearer > 0:
		out.append("Everything sells for %d%% more" % dearer)
	return out.slice(0, MAX_LINES)
