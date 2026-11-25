class_name LightBudget
extends RefCounted
## How many lamps the store may have at a graphics level, and which of its light spots to keep. Pure rules, kept
## out of StoreInterior so they can be tested without the game's autoloads.


## Lamps allowed inside: four on Smooth, eight on Medium, no limit above. Each lamp lights every object in its
## range, so on integrated graphics every one costs; the glowing fixture meshes stay either way, so the store
## still looks lit.
static func budget(level: int) -> int:
	if level <= GraphicsQuality.SMOOTH:
		return 4
	if level == GraphicsQuality.MEDIUM:
		return 8
	return 999


## Which of `n` light spots (in order along the store) to keep for `budget` lamps: evenly spread, so the room
## stays evenly lit. All of them when the budget covers them; none for a budget of 0.
static func pick_spread(n: int, budget_: int) -> Array[int]:
	var out: Array[int] = []
	if n <= 0 or budget_ <= 0:
		return out
	if budget_ >= n:
		for i in n:
			out.append(i)
		return out
	for i in budget_:
		out.append(int(floor((i + 0.5) * n / budget_)))
	return out
