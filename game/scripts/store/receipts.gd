class_name Receipts
extends RefCounted
## Parody e-wallet receipts ("GPera", "Mayamaya Pay"). Fakes carry one or more "tells" the player can spot.
## Fictional brands on purpose: no real GCash/Maya names or logos.

const STORE_NAME := "Tindahan Natin"
const STORE_NUMBER := "0917 482 1225"
const WALLETS := ["GPera", "Mayamaya Pay"]
const TELLS := ["amount", "recipient_name", "recipient_number", "ref_length", "date", "font", "logo"]
const NAMES := ["J*** D.", "M**A S.", "R**O C.", "A**A L.", "K***N P.", "B***Y T.", "L**A M."]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## `today` = {"y","m","d"}. `tell_count` 0 = genuine receipt.
static func make(rng: RandomNumberGenerator, amount: int, today: Dictionary, tell_count: int) -> Dictionary:
	var r := {
		"wallet": WALLETS[rng.randi() % WALLETS.size()],
		"amount": amount,
		"recipient_name": STORE_NAME,
		"recipient_number": STORE_NUMBER,
		"sender": NAMES[rng.randi() % NAMES.size()],
		"ref": _digits(rng, 13),
		"date": _date_str(today.y, today.m, today.d),
		"time": "%d:%02d %s" % [rng.randi_range(7, 11), rng.randi_range(0, 59), "AM"],
		"font_ok": true,
		"logo_ok": true,
		"tells": [],
	}
	var pool := TELLS.duplicate()
	for i in tell_count:
		var t: String = pool.pop_at(rng.randi() % pool.size())
		r.tells.append(t)
		match t:
			"amount":
				r.amount = maxi(1, amount - [10, 20, 50, amount / 2][rng.randi() % 4])
			"recipient_name":
				r.recipient_name = ["Tindahan Naten", "Tindahan Natin Store", "Tyndahan Natin"][rng.randi() % 3]
			"recipient_number":
				r.recipient_number = ["0917 482 1252", "0918 482 1225", "0917 428 1225"][rng.randi() % 3]
			"ref_length":
				r.ref = _digits(rng, [10, 11, 15][rng.randi() % 3])
			"date":
				var shift: int = [-3, -1, 2][rng.randi() % 3]
				r.date = _date_str(today.y, today.m, today.d + shift)
			"font":
				r.font_ok = false
			"logo":
				r.logo_ok = false
	return r


## True when the receipt matches everything the store expects.
static func is_legit(r: Dictionary, expected_amount: int, today: Dictionary) -> bool:
	return r.amount == expected_amount \
		and r.recipient_name == STORE_NAME \
		and r.recipient_number == STORE_NUMBER \
		and String(r.ref).replace(" ", "").length() == 13 \
		and r.date == _date_str(today.y, today.m, today.d) \
		and r.font_ok and r.logo_ok


static func _digits(rng: RandomNumberGenerator, n: int) -> String:
	var s := ""
	for i in n:
		s += str(rng.randi() % 10)
		if i == 3 or i == 6:
			s += " "
	return s


static func _date_str(y: int, m: int, d: int) -> String:
	var base := Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": 1, "hour": 12})
	var dt := Time.get_datetime_dict_from_unix_time(base + (d - 1) * 86400)
	return "%s %d, %d" % [MONTHS[dt.month - 1], dt.day, dt.year]
