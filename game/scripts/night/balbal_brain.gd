class_name BalbalBrain
extends CreatureBrain
## The Bal-bal smells the dead: when another creature falls near it, it gulps and heals a quarter of itself,
## a few times a night at most. Kill it first, or fight away from it.

const SMELL_R := 5.0       # m, flat
const HEAL_FRAC := 0.25
const MEALS := 3

var _eaten := 0


## Whether it eats a `kind` that died `d` flat metres off, with `eaten` meals behind it. Not its own kind, not a
## boss or the serpent; and not at full health, so a meal is never wasted.
static func can_gulp(kind: String, d: float, eaten: int, hp: int, max_hp: int) -> bool:
	return kind != "balbal" and kind != "bakunawa" and not kind.begins_with("boss") \
		and d <= SMELL_R and eaten < MEALS and hp > 0 and hp < max_hp


## Host, from Zombie.apply_hit: `dead` was just killed; every Bal-bal beside it may eat.
static func smell(dead: Zombie) -> void:
	var enemies := dead.get_parent()
	if enemies == null:
		return
	for e in enemies.get_children():
		if e is Zombie and e._brain is BalbalBrain:
			(e._brain as BalbalBrain).gulp(dead.type, dead.position)


func gulp(kind: String, at: Vector3) -> void:
	var d := Vector2(at.x - z.position.x, at.z - z.position.z).length()
	if not can_gulp(kind, d, _eaten, z.health.hp, z.health.max_hp):
		return
	_eaten += 1
	z.health.heal(int(ceil(z.health.max_hp * HEAL_FRAC)))
	z.show_hit.rpc(z.health.hp, 0, z.position)   # amount 0 only refreshes the bar
	z.brain_fx.rpc("gulp", z.aim_point())


# --- Every peer ---------------------------------------------------------------------

func fx(kind: String, at: Vector3) -> void:
	if kind != "gulp":
		return
	Snd.play(z, "gulp", at, -2.0)
	var host := z.get_tree().current_scene if z.is_inside_tree() else null
	if host == null:
		return
	var ring := FxKit.ground("blight", Color("7dff8a"), 1.6)
	host.add_child(ring)
	ring.global_position = Vector3(at.x, 0.14, at.z)
	FxKit.play(ring, 0.6)
	var bits := FxKit.bits(Color("7dff8a"), 14)
	host.add_child(bits)
	bits.global_position = at
	FxKit.play(bits, 0.6)
