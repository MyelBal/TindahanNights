class_name CalcRules
extends RefCounted
## The cash register's pocket calculator: whole pesos, + - × (× before + and -). Pure, so it is tested.

const MAX_LEN := 18


## Append a key to the expression: digits, "+", "-", "x", or "back". Returns the new expression.
## Leading operators (except "-") and doubled operators are ignored.
static func press(expr: String, key: String) -> String:
	if key == "back":
		return expr.substr(0, maxi(0, expr.length() - 1))
	if key == "clear":
		return ""
	if expr.length() >= MAX_LEN:
		return expr
	if key.is_valid_int():
		return expr + key
	if key in ["+", "-", "x"]:
		if expr == "" and key != "-":
			return expr
		if expr != "" and expr[expr.length() - 1] in ["+", "-", "x"]:
			return expr.substr(0, expr.length() - 1) + key
		return expr + key
	return expr


## Value of an expression like "100-56" or "2x28+5". A trailing operator is ignored; "" is 0.
static func evaluate(expr: String) -> int:
	var e := expr
	while e != "" and e[e.length() - 1] in ["+", "-", "x"]:
		e = e.substr(0, e.length() - 1)
	if e == "":
		return 0
	# Split into terms by + and - (keeping signs), then multiply within each term.
	var total := 0
	var term := ""
	var sign := 1
	for i in e.length():
		var ch := e[i]
		if (ch == "+" or ch == "-") and i > 0:
			total += sign * _product(term)
			sign = 1 if ch == "+" else -1
			term = ""
		elif ch == "-" and i == 0:
			sign = -1
		else:
			term += ch
	total += sign * _product(term)
	return total


static func _product(term: String) -> int:
	var v := 1
	for part in term.split("x", false):
		v *= int(part)
	return v if term != "" else 0


## How the expression shows on the display (× instead of x).
static func display(expr: String) -> String:
	return expr.replace("x", " × ").replace("+", " + ").replace("-", " − ") if expr != "" else "0"
