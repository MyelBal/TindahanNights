class_name StaffRules
extends RefCounted
## Hired help. The tindera serves customers that wait too long; the restocker refills low shelves.
## Hiring costs a fee; wages are paid every morning (staff leave if you can't pay).

const STAFF := {
	"tindera": {"name": "Ate Lorna", "role": "Tindera", "hire": 300, "wage": 80,
		"desc": "Serves customers you leave waiting. Usually spots fake receipts."},
	"restocker": {"name": "Kuya Ramon", "role": "Restocker", "hire": 200, "wage": 60,
		"desc": "Refills low shelves from the bodega."},
}
const ORDER := ["tindera", "restocker"]
const SERVE_AFTER := 6.0
const RESTOCK_EVERY := 8.0
const FAKE_SPOT := 0.85


static func hire(s: Dictionary, who: String) -> String:
	if not STAFF.has(who):
		return "bad"
	if not s.has("staff"):
		s.staff = {}
	if s.staff.get(who, false):
		return "hired"
	if int(s.money) < int(STAFF[who].hire):
		return "money"
	s.money -= int(STAFF[who].hire)
	s.staff[who] = true
	return "ok"


## Morning payroll. Returns the staff who left because the wage could not be paid.
static func pay_wages(s: Dictionary) -> Array[String]:
	var left: Array[String] = []
	for who in s.get("staff", {}).keys():
		if not s.staff[who]:
			continue
		var w := int(STAFF[who].wage)
		if int(s.money) >= w:
			s.money -= w
		else:
			s.staff[who] = false
			left.append(who)
	return left


## Host, every frame during the day. Returns events ("staff_served", "staff_restocked").
static func tick(s: Dictionary, dt: float, rng: RandomNumberGenerator) -> Array[String]:
	var ev: Array[String] = []
	var staff: Dictionary = s.get("staff", {})
	if s.phase != "day" or staff.is_empty():
		return ev
	if staff.get("restocker", false):
		s.restock_t = float(s.get("restock_t", 0.0)) + dt
		if s.restock_t >= RESTOCK_EVERY:
			s.restock_t = 0.0
			for pid in Catalog.unlocked(s.day):
				if int(s.shelf.get(pid, 0)) <= 2 and int(s.bodega.get(pid, 0)) > 0:
					var moved := mini(Catalog.SHELF_MAX - int(s.shelf[pid]), int(s.bodega[pid]))
					s.shelf[pid] = int(s.shelf[pid]) + moved
					s.bodega[pid] = int(s.bodega[pid]) - moved
					ev.append("staff_restocked")
					break
	if staff.get("tindera", false):
		var c := StoreRules.front(s)
		if c.is_empty() or c.state != "waiting" or int(s.cashier) != 0:
			s.serve_t = 0.0
			return ev
		s.serve_t = float(s.get("serve_t", 0.0)) + dt
		if s.serve_t < SERVE_AFTER:
			return ev
		s.serve_t = 0.0
		for pid in c.order:
			while int(s.tray.get(pid, 0)) < int(c.order[pid]):
				if StoreRules.take_item(s, pid) != "ok":
					return ev  # out of stock: she waits for a restock
		if StoreRules.handover(s, -1) != "paying":
			return ev
		match c.pay:
			"cash":
				StoreRules.resolve_cash(s, int(c.paid) - int(c.total))
			"ewallet":
				var legit := Receipts.is_legit(c.receipt, int(c.total), s.date)
				var judged := legit if rng.randf() < FAKE_SPOT else not legit
				StoreRules.resolve_ewallet(s, judged)
			"utang":
				StoreRules.resolve_utang(s, true)
		ev.append("staff_served")
	return ev
