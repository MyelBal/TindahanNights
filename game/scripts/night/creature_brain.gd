class_name CreatureBrain
extends RefCounted
## A special creature's own behaviour, on every peer. Zombie calls it; the host's copy decides, fx() shows.
## Scripts here must not name an autoload: tests load them without the game's singletons.

var z: Zombie

## The kinds whose debut card has been shown this session (once per machine).
static var _met := {}
const DEBUT := {
	"sigbin": ["SIGBIN", "It hides in the dark. Look for the eyes."],
	"bungisngis": ["BUNGISNGIS", "It laughs, then it throws. Shoot the eye!"],
	"nuno": ["NUNO SA PUNSO", "It heals the others. Keep your distance."],
	"batibat": ["BATIBAT", "She sits a tower to sleep. Shoot her while she rests!"],
	"balbal": ["BAL-BAL", "It feeds on the fallen. Take it down first!"],
}
var _debut_done := false


## The brain for `owner`'s kind, or null for an ordinary creature.
static func make(owner: Zombie) -> CreatureBrain:
	var b: CreatureBrain = null
	match owner.type:
		"sigbin": b = SigbinBrain.new()
		"bungisngis": b = BungisngisBrain.new()
		"nuno": b = NunoBrain.new()
		"batibat": b = BatibatBrain.new()
		"balbal": b = BalbalBrain.new()
		"bakunawa": b = BakunawaBrain.new()
	if b:
		b.z = owner
	return b


## Host: true = rooted this tick (the creature neither walks nor attacks).
func host_step(_delta: float) -> bool:
	return false


## Host: the damage to deal.
func on_hit(amount: int, _zone: String) -> int:
	return amount


## Every peer, once, when it is killed.
func died() -> void:
	pass


## Every peer, after the normal pose.
func animate(_delta: float) -> void:
	_debut()


## Every peer, from the host (Zombie.brain_fx).
func fx(_kind: String, _at: Vector3) -> void:
	pass


## The first time this machine sees the kind: a gold card that says what it does. `make` runs before the
## creature is in the tree, so this waits for the first animate.
func _debut() -> void:
	if _debut_done or z == null or not z.is_inside_tree():
		return
	_debut_done = true
	if _met.has(z.type) or not DEBUT.has(z.type):
		return
	_met[z.type] = true
	var card: Array = DEBUT[z.type]
	z.get_tree().call_group("action_feel", "announce", card[0], card[1], Color("ffd166"), 3.5)


## The players alive and standing, from the world's Players node (empty with no world).
func living_players() -> Array[Player]:
	var out: Array[Player] = []
	var scene := z.get_tree().current_scene if z.is_inside_tree() else null
	var root := scene.get_node_or_null("Players") if scene else null
	if root == null:
		return out
	for p in root.get_children():
		if p is Player and p.hp > 0 and not p.downed:
			out.append(p)
	return out


## The towers (a TowerManager's valid Towers) within lo..hi flat metres of `at`, nearest first. Null manager = [].
func towers_within(at: Vector3, lo: float, hi: float) -> Array:
	var scene := z.get_tree().current_scene if z.is_inside_tree() else null
	var nd := scene.get_node_or_null("NightDirector") if scene else null
	var tm: Node = nd.get("towers") if nd else null
	if tm == null or not tm.has_method("towers_within"):
		return []
	return tm.towers_within(at, lo, hi)
