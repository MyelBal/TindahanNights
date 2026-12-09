class_name WindowLines
extends RefCounted
## The serving windows of a store (StoreLayout: sari-sari 1, Dale 2, Osev 4, PureG 6, SN Save No 8).
## Open windows = the players in the game + the cashiers at work, never more than the store has; the rest
## stay shuttered. plan() says who serves each: window 0 (the main one, s.queue) is the host's, the other
## players get the next windows, then the cashiers in StaffRules order. A player's window k >= 1 has its own
## line (s.lines[str(k)]) and its own tray (s.trays[str(k)]): as_window() runs the usual StoreRules serving
## on it. A cashier's window is served by her alone: she picks every unit from the shelves
## (StaffRules.PICK_SEC each), walks to her window (WALK_SEC), takes the payment (cash, e-wallet she checks,
## utang she writes on the listahan), and the customer may tip. Ate Lorna without a window of her own helps
## at the main one (StaffRules). New customers join the shortest open line; an aswang always the main one.
## A player can shutter their own window for a moment (set_shut): window 0's is s.shutter (the aswang
## mechanic), the others' s.win_shut[str(k)]. Its waiting customers move to the shortest other open line, and new
## customers skip it until it opens again.

## Seconds a customer sent to another window walks over (no patience lost on the way).
const REHOME_WALK := 1.5

const EXTRA := ["tindera2", "tindera3", "tindera4", "tindera5", "tindera6", "tindera7", "tindera8"]
const CASHIERS := ["tindera", "tindera2", "tindera3", "tindera4", "tindera5", "tindera6", "tindera7", "tindera8"]


## The players in the game (peer ids, host first). The host keeps s.peers current.
static func peers(s: Dictionary) -> Array:
	var p: Array = s.get("peers", [1])
	return p if not p.is_empty() else [1]


## Who serves each open window: {k: "p<peer>" for a player, or a cashier id}. Windows not in it are shut.
## Window 0, the main one, is the host's; Ate Lorna serves it with them unless they take charge
## (StaffRules.toggle_tindera), so she never has a window of her own. The other cashiers come before the
## players (user, 2026-12-09: "by default cashiers take priority to having their window"): a hired cashier has a
## window of her own, and a partner serves it only after clicking her and taking charge (take_charge,
## s.took[who] = peer). A window no cashier has goes to the next player; a partner without one shares the main.
static func plan(s: Dictionary) -> Dictionary:
	var nw := StoreLayout.windows(int(s.get("store_tier", 1)))
	var ps := peers(s)
	var out := {0: "p%d" % int(ps[0])}
	var placed := [int(ps[0])]
	var took: Dictionary = s.get("took", {})
	var k := 1
	for who in CASHIERS:
		if who == "tindera" or k >= nw or not StaffRules.working(s, who):
			continue
		var by := int(took.get(who, 0))
		if by != 0 and ps.has(by) and not placed.has(by):
			out[k] = "p%d" % by
			placed.append(by)
		else:
			out[k] = who
		k += 1
	for p in ps:
		if k < nw and not placed.has(int(p)):
			out[k] = "p%d" % int(p)
			placed.append(int(p))
			k += 1
	if k < nw and StaffRules.working(s, "tindera") and not StaffRules.tindera_on(s):
		out[k] = "tindera"   # the host took the main window from her: she opens a free one
	return out


## A partner clicks a cashier (not Ate Lorna: StaffRules.toggle_tindera): take her window and serve it, or give it
## back. `seen_mine` is what the clicker saw (true: they were serving it), so a double click is one change.
## Taking it puts her half-picked order back on the shelves; giving it back puts the partner's tray back; a window
## the partner leaves sends its line to the shortest other one. Returns "took", "gave", "host" (the host's window
## is the main one), "busy" (the other player has it), "none" (she has no window) or "stale".
static func take_charge(s: Dictionary, who: String, peer: int, seen_mine: bool) -> String:
	if not CASHIERS.has(who) or who == "tindera" or not StaffRules.working(s, who):
		return "none"
	if int(peers(s)[0]) == peer:
		return "host"
	var took: Dictionary = s.get("took", {})
	var now := int(took.get(who, 0))
	if (now == peer) != seen_mine:
		return "stale"
	if now == peer:
		var mine := own_window(s, peer)
		_tray_back(s, mine)
		took.erase(who)
		s["took"] = took
		return "gave"
	if now != 0 and peers(s).has(now):
		return "busy"
	var k := window_of(s, who)
	if k < 0:
		return "none"
	var ln := line(s, k)
	if not ln.is_empty() and (ln[0] as Dictionary).has("job"):
		_give_back(s, ln[0].job)
		(ln[0] as Dictionary).erase("job")
	var before := own_window(s, peer)
	_tray_back(s, before)
	for w in took.keys():   # one window per player
		if int(took[w]) == peer:
			took.erase(w)
	took[who] = peer
	s["took"] = took
	if before > 0 and not plan(s).has(before):
		rehome(s, before)
	return "took"


static func _tray_back(s: Dictionary, k: int) -> void:
	if k <= 0:
		return
	var t := tray(s, k)
	for pid in t:
		s.shelf[pid] = int(s.shelf.get(pid, 0)) + int(t[pid])
	t.clear()


## The open windows besides the main one.
static func open(s: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var pl := plan(s)
	for k in pl:
		if int(k) > 0:
			out.append(int(k))
	out.sort()
	return out


## The windows a cashier serves on her own.
static func cashier_windows(s: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var pl := plan(s)
	for k in pl:
		if int(k) > 0 and not str(pl[k]).begins_with("p"):
			out.append(int(k))
	out.sort()
	return out


## The window `who` (a cashier id) serves, or -1 (no window free for her).
static func window_of(s: Dictionary, who: String) -> int:
	var pl := plan(s)
	for k in pl:
		if str(pl[k]) == who:
			return int(k)
	return -1


## The window a player serves (the host's is 0; one without a window shares the main one).
static func player_window(s: Dictionary, peer: int) -> int:
	var k := window_of(s, "p%d" % peer)
	return maxi(k, 0)


## The window that is the player's own, or -1: a partner without one (the sari-sari store has a single window)
## serves at the host's window but it is not theirs, so its shutter is not theirs to pull (user: "in
## multiplayer shutter (g) should work on your windows only").
static func own_window(s: Dictionary, peer: int) -> int:
	return window_of(s, "p%d" % peer)


static func tray(s: Dictionary, k: int) -> Dictionary:
	if not s.has("trays"):
		s["trays"] = {}
	if not s.trays.has(str(k)):
		s.trays[str(k)] = {}
	return s.trays[str(k)]


## Run `f` (StoreRules serving on s.queue / s.tray / s.cashier) on window k's line and tray instead.
static func as_window(s: Dictionary, k: int, f: Callable) -> Variant:
	if k <= 0:
		return f.call()
	var mq: Array = s.queue
	var mt: Dictionary = s.tray
	var mc := int(s.get("cashier", 0))
	var ms := bool(s.get("shutter", false))
	if not s.has("cashiers"):
		s["cashiers"] = {}
	s.queue = line(s, k)
	s.tray = tray(s, k)
	s.cashier = int(s.cashiers.get(str(k), 0))
	s.shutter = is_shut(s, k)   # serving at window k sees k's own shutter, not the main window's
	var r: Variant = f.call()
	s.lines[str(k)] = s.queue
	s.trays[str(k)] = s.tray
	s.cashiers[str(k)] = int(s.cashier)
	s.queue = mq
	s.tray = mt
	s.cashier = mc
	s.shutter = ms
	return r


## What a player sees at their window: the state with that window's line, tray and cashier in place
## (a shallow copy; read only).
static func view(s: Dictionary, peer: int) -> Dictionary:
	var k := player_window(s, peer)
	if k <= 0:
		return s
	var v := s.duplicate()
	v.queue = s.get("lines", {}).get(str(k), [])
	v.tray = s.get("trays", {}).get(str(k), {})
	v.cashier = int(s.get("cashiers", {}).get(str(k), 0))
	return v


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
## A shuttered window is skipped while another is open (with every window shut, the main line as before).
static func pick(s: Dictionary, c: Dictionary) -> int:
	if c.get("disguised", false):
		return 0
	var best := -1
	var bn := 1 << 30
	if not is_shut(s, 0):
		best = 0
		bn = (s.get("queue", []) as Array).size()
	for k in open(s):
		var n := line(s, k).size()
		if not is_shut(s, k) and n < bn:
			best = k
			bn = n
	return maxi(best, 0)


## Whether window k's shutter is down (window 0: s.shutter).
static func is_shut(s: Dictionary, k: int) -> bool:
	if k <= 0:
		return bool(s.get("shutter", false))
	return bool(s.get("win_shut", {}).get(str(k), false))


## Host, a player's shutter request for their own window k (user test 2026-11-27 round 6: "shutter my window
## and the customers move"). `seen_down` is the state the player saw when they pressed: the request toggles
## only from that state, so a double press or a resent request never toggles twice. Returns "down", "up" or
## "stale" (the state had already changed: nothing done).
static func set_shut(s: Dictionary, k: int, seen_down: bool) -> String:
	if is_shut(s, k) != seen_down:
		return "stale"
	var down := not seen_down
	if k <= 0:
		StoreRules.toggle_shutter(s)   # the main window keeps the aswang rules (StoreRules.tick)
	else:
		if not s.has("win_shut"):
			s["win_shut"] = {}
		s.win_shut[str(k)] = down
	if down:
		rehome(s, k)
	return "down" if down else "up"


## Window k just shut: its waiting customers walk to the shortest other open line, in their order, keeping
## their patience (fair: nobody jumps ahead of someone who was already ahead of them). Stays: an aswang (always
## the main window), and a front customer already being served (paying, items on the tray, a cashier's job).
## With no other open window everyone stays. Returns how many moved.
static func rehome(s: Dictionary, k: int) -> int:
	var ln: Array = s.queue if k <= 0 else line(s, k)
	var tray_k: Dictionary = s.get("tray", {}) if k <= 0 else s.get("trays", {}).get(str(k), {})
	var moved := 0
	var i := 0
	while i < ln.size():
		var c: Dictionary = ln[i]
		var busy: bool = i == 0 and (str(c.get("state", "")) == "paying" or c.has("job") or c.get("claimed", false) or not tray_k.is_empty())
		if c.get("disguised", false) or busy:
			i += 1
			continue
		var to := _shortest_other(s, k)
		if to < 0:
			break
		ln.remove_at(i)
		c.state = "waiting"
		c.erase("claimed")
		c.walk = REHOME_WALK
		if to == 0:
			c.erase("win")
			s.queue.append(c)
		else:
			c.win = to
			line(s, to).append(c)
		moved += 1
	return moved


## The shortest open, unshuttered line other than k with room (StoreRules.QUEUE_HOLD), or -1.
static func _shortest_other(s: Dictionary, k: int) -> int:
	var best := -1
	var bn := StoreRules.QUEUE_HOLD
	if k != 0 and not is_shut(s, 0) and (s.queue as Array).size() < bn:
		best = 0
		bn = (s.queue as Array).size()
	for w in open(s):
		if w != k and not is_shut(s, w) and line(s, w).size() < bn:
			best = w
			bn = line(s, w).size()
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
			var tr: Dictionary = s.get("trays", {}).get(key, {})
			for pid in tr:   # a player's window shut with things on its tray: back on the shelf
				s.shelf[pid] = int(s.shelf.get(pid, 0)) + int(tr[pid])
			tr.clear()
			while not ln.is_empty():
				var c: Dictionary = ln.pop_front()
				c.erase("job")
				c.state = "waiting"
				c.erase("claimed")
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
			if c.has("job") or str(c.get("state", "")) == "paying":
				continue   # being served: waits happily
			c.patience -= dt * (1.0 if i == 0 else 0.5) * EventRules.patience_rate(s)
			if c.patience <= 0.0:
				leave(s, k, i, false)
				s.log.angry = int(s.log.get("angry", 0)) + 1
				_rep(s, -5)
				ev.append("angry")
	return ev


## The extra tinderas at work (dt already scaled by the manager's speed).
static func serve(s: Dictionary, dt: float, rng: RandomNumberGenerator) -> Array[String]:
	var ev: Array[String] = []
	for k in cashier_windows(s):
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
			var tip: int = [1, 2, 5, 5, 10][int(c.seed) % 5] + PetRules.tip_bonus(s) + StoreUpgrades.tip_bonus(s) + int(CampaignRules.bonus(s, "tip")) + (CustomerTalk.SUKI_TIP if c.get("suki", false) else 0)
			s.money += tip
			s.log.tips += tip
		_rep(s, 2 if mood > 0.5 else 1)
		if mood > 0.25:
			NeighbourRules.served(s, c.name)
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


## Shelf markers (from Osev up): the products the customer at `peer`'s window still needs on the tray,
## {pid: units still missing}. Empty below Osev, outside the day, or with nobody waiting at that window.
static func wanted(s: Dictionary, peer: int) -> Dictionary:
	var out := {}
	if int(s.get("store_tier", 1)) < 3 or s.get("phase", "day") != "day":
		return out
	var ws := view(s, peer)
	var c := StoreRules.front(ws)
	if c.is_empty() or c.get("state", "") != "waiting":
		return out
	for pid in c.order:
		var miss := int(c.order[pid]) - int(ws.tray.get(pid, 0))
		if miss > 0:
			out[pid] = miss
	return out


## True when window k is the one `peer` serves (WindowLines.plan; a player without a window of their own shares
## the main one). The host routes every serving request to the sender's own window anyway; this check lets the
## client refuse a click on someone else's window with a hint instead of acting on the wrong one.
static func owns(s: Dictionary, peer: int, k: int) -> bool:
	return k == player_window(s, peer)


## The one window whose customer `peer` hears, or -1 (silence). Each player hears their own window only: two
## voices at once drown each other, and a window staff serve is not the player's conversation.
static func talk_window(s: Dictionary, peer: int) -> int:
	var k := player_window(s, peer)
	return -1 if k == 0 and StaffRules.serves_main(s) else k


## Below this share of its patience, a customer waiting at a window nobody is serving gets the red marker.
const UNATTENDED_FRAC := 0.6


## The open windows whose front customer is left waiting and running out of patience: {k: patience share
## 0..1}. A customer still walking up, being served (a cashier's job, the tindera's claim) or paying is not
## left waiting, so a cashier's own window never shows here while she works it.
static func unattended(s: Dictionary) -> Dictionary:
	var out := {}
	if s.get("phase", "day") != "day":
		return out
	for k in plan(s):
		var ln: Array = s.get("queue", []) if int(k) == 0 else s.get("lines", {}).get(str(k), [])
		if ln.is_empty() or is_shut(s, int(k)):
			continue
		var c: Dictionary = ln[0]
		if float(c.get("walk", 0.0)) > 0.0 or c.has("job") or c.get("claimed", false) or str(c.get("state", "")) != "waiting":
			continue
		var share := float(c.get("patience", 0.0)) / maxf(1.0, float(c.get("max_patience", 1.0)))
		if share < UNATTENDED_FRAC:
			out[int(k)] = share
	return out
