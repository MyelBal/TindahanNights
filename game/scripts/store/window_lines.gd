class_name WindowLines
extends RefCounted
## The extra serving windows of a grown store (StoreLayout: Dale 2, Osev 4, PureG 6, SN Save No 8). Window 0 is the
## main one (s.queue: you and Ate Lorna serve it). Window k >= 1 opens when its own tindera is hired
## (EXTRA[k - 1]) and has its own line, s.lines[str(k)]. She serves it alone: picks every unit from the
## shelves (StaffRules.PICK_SEC each), walks to her window (WALK_SEC), takes the payment (cash, e-wallet she
## checks like Ate Lorna, utang she writes on the listahan), and the customer may tip. New customers join the
## shortest line; a disguised aswang always goes to the main window.

const EXTRA := ["tindera2", "tindera3", "tindera4", "tindera5", "tindera6", "tindera7", "tindera8"]   # window 1..7


## The extra windows open now (their tindera is hired and the store has that many windows).
static func open(s: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var nw := StoreLayout.windows(int(s.get("store_tier", 1)))
	for k in range(1, nw):
		if k - 1 < EXTRA.size() and StaffRules.working(s, EXTRA[k - 1]):
			out.append(k)
	return out


static func line(s: Dictionary, k: int) -> Array:
	if not s.has("lines"):
		s["lines"] = {}
	if not s.lines.has(str(k)):
		s.lines[str(k)] = []
	return s.lines[str(k)]


## Customers waiting at the extra windows.
static func total(s: Dictionary) -> int:
	var n := 0
	for key in s.get("lines", {}):
		n += (s.lines[key] as Array).size()
	return n


## Every customer in every extra line.
static func all(s: Dictionary) -> Array:
	var out: Array = []
	for key in s.get("lines", {}):
		out.append_array(s.lines[key])
	return out


## The window a new customer `c` joins: the shortest line (the main one on a tie); an aswang, the main one.
static func pick(s: Dictionary, c: Dictionary) -> int:
	if c.get("disguised", false):
		return 0
	var best := 0
	var bn: int = (s.get("queue", []) as Array).size()
	for k in open(s):
		var n := line(s, k).size()
		if n < bn:
			best = k
			bn = n
	return best


## Patience in the extra lines (real time, like the main line's). A customer being served waits happily.
## A line whose window closed sends its customers to the main line (or home when it is full).
static func patience(s: Dictionary, dt: float, max_main: int) -> Array[String]:
	var ev: Array[String] = []
	var opened := open(s)
	for key in s.get("lines", {}).keys():
		var k := int(key)
		var ln: Array = s.lines[key]
		if not opened.has(k):
			while not ln.is_empty():
				var c: Dictionary = ln.pop_front()
				c.erase("job")
				if (s.queue as Array).size() < max_main:
					s.queue.append(c)
				else:
					_gone(s, c, false)
			continue
		for i in range(ln.size() - 1, -1, -1):
			var c: Dictionary = ln[i]
			if float(c.get("walk", 0.0)) > 0.0:
				c.walk = float(c.walk) - dt
				continue
			if c.has("job"):
				continue
			c.patience -= dt * (1.0 if i == 0 else 0.5)
			if c.patience <= 0.0:
				leave(s, k, i, false)
				s.log.angry = int(s.log.get("angry", 0)) + 1
				_rep(s, -5)
				ev.append("angry")
	return ev


## The extra tinderas at work (dt already scaled by the manager's speed).
static func serve(s: Dictionary, dt: float, rng: RandomNumberGenerator) -> Array[String]:
	var ev: Array[String] = []
	for k in open(s):
		var ln := line(s, k)
		if ln.is_empty():
			continue
		var c: Dictionary = ln[0]
		if float(c.get("walk", 0.0)) > 0.0:
			continue
		if not c.has("job"):
			var plan := []
			for pid in c.order:
				for u in int(c.order[pid]):
					plan.append(pid)
			c.job = {"plan": plan, "got": {}, "t": 0.0, "wait": 0.0}
			continue
		var job: Dictionary = c.job
		job.t = float(job.t) + dt
		if not (job.plan as Array).is_empty():
			if float(job.t) < StaffRules.PICK_SEC:
				continue
			var pid: String = job.plan[0]
			if int(s.shelf.get(pid, 0)) > 0:
				s.shelf[pid] = int(s.shelf[pid]) - 1
				job.got[pid] = int(job.got.get(pid, 0)) + 1
				job.plan.pop_front()
				job.t = 0.0
				job.wait = 0.0
			else:
				job.wait = float(job.wait) + dt
				if float(job.wait) > StaffRules.GIVE_UP:   # sold out: she puts it back, says sorry
					_give_back(s, job)
					leave(s, k, 0, false)
					_rep(s, -1)
					ev.append("staff_stuck")
			continue
		if float(job.t) < StaffRules.WALK_SEC:
			continue
		ev.append_array(_pay(s, k, c, rng))
	return ev


## Where window k's tindera is headed: a product id (its shelf), "window", or "" (beside her window).
static func goal(s: Dictionary, k: int) -> String:
	var ln: Array = s.get("lines", {}).get(str(k), [])
	if ln.is_empty() or not (ln[0] as Dictionary).has("job"):
		return ""
	var plan: Array = ln[0].job.plan
	return str(plan[0]) if not plan.is_empty() else "window"


static func _pay(s: Dictionary, k: int, c: Dictionary, rng: RandomNumberGenerator) -> Array[String]:
	var total := int(c.total)
	var happy := true
	match str(c.pay):
		"ewallet":
			var legit := Receipts.is_legit(c.receipt, total, s.date)
			var accepted := legit if rng.randf() < StaffRules.FAKE_SPOT else not legit
			if accepted and legit:
				s.money += total
				s.log.sales += total
			elif accepted:
				s.log.lost_fake = int(s.log.get("lost_fake", 0)) + total
				_rep(s, -1)
				happy = false
			else:
				_give_back(s, c.job)
				if legit:
					_rep(s, -6)
				else:
					s.log.caught = int(s.log.get("caught", 0)) + 1
					_rep(s, 3)
				leave(s, k, 0, false)
				return _served()
		"utang":
			s.listahan.append({"name": c.name, "amount": total, "day": s.day})
			s.log.utang = int(s.log.get("utang", 0)) + total
		_:
			s.money += total
			s.log.sales += total
	if happy:
		s.log.served += 1
		var mood := float(c.patience) / maxf(1.0, float(c.max_patience))
		if mood > 0.5:
			var tip: int = [1, 2, 5, 5, 10][int(c.seed) % 5] + PetRules.tip_bonus(s) + (CustomerTalk.SUKI_TIP if c.get("suki", false) else 0)
			s.money += tip
			s.log.tips += tip
		_rep(s, 2 if mood > 0.5 else 1)
		if mood > 0.25 and CustomerTalk.visit(s, c.name):
			if not s.log.has("new_suki"):
				s.log.new_suki = []
			s.log.new_suki.append(c.name)
	leave(s, k, 0, happy)
	return _served()


static func _give_back(s: Dictionary, job: Dictionary) -> void:
	for pid in job.get("got", {}):
		s.shelf[pid] = int(s.shelf.get(pid, 0)) + int(job.got[pid])
	job.got = {}


## Removes line k's customer i, remembering how they left (s.gone) for the farewell line.
static func leave(s: Dictionary, k: int, i: int, happy: bool) -> void:
	var ln := line(s, k)
	if i < 0 or i >= ln.size():
		return
	var c: Dictionary = ln[i]
	ln.remove_at(i)
	_gone(s, c, happy)


static func _gone(s: Dictionary, c: Dictionary, happy: bool) -> void:
	if not s.has("gone"):
		s["gone"] = {}
	s.gone[int(c.id)] = happy
	while s.gone.size() > 10:
		s.gone.erase(s.gone.keys()[0])


static func _rep(s: Dictionary, d: int) -> void:
	s.rep = clampi(int(s.rep) + d, 0, 100)


static func _served() -> Array[String]:
	var r: Array[String] = ["staff_served"]
	return r
