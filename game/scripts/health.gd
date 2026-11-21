class_name Health
extends Node
## Hit points for anything that can be damaged. The host applies damage; hp is synced.

signal changed(hp: int)
signal died

@export var max_hp := 100
var hp := 100


func _ready() -> void:
	reset()


func reset() -> void:
	hp = max_hp
	changed.emit(hp)


func is_dead() -> bool:
	return hp <= 0


## Returns true only for the hit that kills. Damage to a dead target is ignored.
func take_damage(amount: int) -> bool:
	if is_dead():
		return false
	hp = maxi(hp - amount, 0)
	changed.emit(hp)
	if hp == 0:
		died.emit()
		return true
	return false


func heal(amount: int) -> void:
	if is_dead():
		return
	hp = mini(hp + amount, max_hp)
	changed.emit(hp)
