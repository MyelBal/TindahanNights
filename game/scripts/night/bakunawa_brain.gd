class_name BakunawaBrain
extends CreatureBrain
## The serpent's head. BakunawaEvent moves it and sets `stunned`; this only takes the stun's double damage
## and undoes the flyer's hover (Zombie lifts every flyer 1.5 m and bobs it: the event places the head itself).

var stunned := false


func on_hit(amount: int, _zone: String) -> int:
	return amount * int(BakunawaRules.STUN_MULT) if stunned else amount


func animate(delta: float) -> void:
	super.animate(delta)
	z._model.position.y = 0.0
	var col := z.get_node_or_null("Collision") as CollisionShape3D
	if col:
		col.position.y = z._hit_off
