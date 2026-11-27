class_name VehicleModels
extends RefCounted
## Voxel rides (1/16 m voxels), facing +Z like the player model: a pink city bike with a front basket, a
## red scooter-style motorbike (with a back seat for an angkas), a blue sportbike, and a yellow convertible
## (driver and passenger seats). Wheels (and the bike's pedals) are their own nodes so they can spin.
##
## The root carries metadata for the rider pose (all in meters, model space):
##   seat_y        hip height of the driver        bars    where the hands go (x = half width)
##   back          passenger hip spot (Vector3; absent = no passenger seat)
##   pose          "pedal", "ride", "tuck" (sportbike, leaning in), "sit" (car)
##   lean          true for two-wheelers (they bank into turns)
##   wheel_r       wheel radius (for the spin rate)
##   horn          "bikebell" or "horn"

const V := 0.0625
const TIRE := Color("1c1c22")
const RIM := Color("c9ccd1")


static func _fill(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				m.add(Vector3i(x, y, z), c)


## A voxel line from a to b (inclusive), `w` voxels thick across x.
static func _line(m: VoxelMesher, a: Vector3, b: Vector3, c: Color, w := 0) -> void:
	var n := int(ceil(a.distance_to(b))) + 1
	for i in n:
		var p := a.lerp(b, float(i) / maxf(1.0, n - 1))
		for x in range(-w, w + 1):
			m.add(Vector3i(int(round(p.x)) + x, int(round(p.y)), int(round(p.z))), c)


## A wheel node centered on its axle (x is the axle): tire ring, rim, spokes, hub.
static func _wheel(r: float, w: int, spokes := true, rim_c := RIM) -> Node3D:
	var m := VoxelMesher.new()
	var ri := int(ceil(r))
	for y in range(-ri, ri + 1):
		for z in range(-ri, ri + 1):
			var d := Vector2(z, y).length()
			if d > r + 0.35:
				continue
			var c := Color()
			if d > r - 1.15:
				c = TIRE
			elif d > r - 1.9:
				c = rim_c
			elif d < 1.2:
				c = rim_c.darkened(0.3)   # hub
			elif spokes and (absi(y) == 0 or absi(z) == 0 or absi(absi(y) - absi(z)) == 0):
				c = rim_c.lightened(0.1)
			elif not spokes:
				c = rim_c.darkened(0.15)   # solid disc wheel
			else:
				continue
			for x in range(-w, w + 1):
				m.add(Vector3i(x, y, z), c)
	var n := Node3D.new()
	n.name = "Wheel"
	_mesh(n, m, Vector3(0, 0, 0))
	return n


static func _mesh(parent: Node3D, m: VoxelMesher, offset: Vector3) -> void:
	for mesh in m.build_chunks(V, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = offset
		parent.add_child(mi)


static func _add_wheel(root: Node3D, z: float, r: float, w: int, spokes := true, rim_c := RIM, x := 0.0) -> void:
	var wh := _wheel(r, w, spokes, rim_c)
	wh.set_meta("wheel", true)
	wh.position = Vector3(x, r + 0.5, z) * V
	root.add_child(wh)


## The bike's frame by its rider: hers pink, his blue (user 2026-11-27: "her bike should be pink mine is blue"),
## grey with no rider.
const BIKE_COLORS := {"her": Color("ff6fa3"), "him": Color("3f8fe0")}
const BIKE_GREY := Color("9aa0aa")


static func bike_color(rider_look: String) -> Color:
	return BIKE_COLORS.get(rider_look, BIKE_GREY)


static func build(id: String, rider_look := "") -> Node3D:
	var root := Node3D.new()
	root.name = "Ride"
	var m := VoxelMesher.new()
	match id:
		"bike":
			# Step-through city bike: low frame, upright bars, a wicker basket with a flower.
			var pink := bike_color(rider_look)
			_add_wheel(root, -9.0, 5.5, 0)
			_add_wheel(root, 9.0, 5.5, 0)
			_line(m, Vector3(0, 6, -9), Vector3(0, 6, -2), pink)          # chainstay
			_line(m, Vector3(0, 6, -9), Vector3(0, 12, -4), pink)         # seat stay
			_line(m, Vector3(0, 6, -2), Vector3(0, 13, -4), pink)         # seat tube
			_line(m, Vector3(0, 6, -2), Vector3(0, 13, 7), pink)          # low step-through down tube
			_line(m, Vector3(0, 13, 7), Vector3(0, 6, 9), RIM)            # fork
			_line(m, Vector3(0, 13, 7), Vector3(0, 16, 6), RIM)           # stem
			_fill(m, Vector3i(-4, 16, 5), Vector3i(4, 16, 6), Color("3a3138"))   # handlebar
			_fill(m, Vector3i(-5, 16, 5), Vector3i(-5, 16, 6), Color("f4efe6"))  # grips
			_fill(m, Vector3i(5, 16, 5), Vector3i(5, 16, 6), Color("f4efe6"))
			_fill(m, Vector3i(-2, 14, -6), Vector3i(2, 14, -3), Color("5a3b2e"))  # saddle
			_fill(m, Vector3i(-1, 13, -5), Vector3i(1, 13, -4), Color("5a3b2e"))
			_fill(m, Vector3i(-1, 9, -11), Vector3i(1, 9, -7), pink.darkened(0.25))   # rear rack
			# Wicker basket on the front with a little flower.
			for x in range(-3, 4):
				for y in range(11, 15):
					for z in range(8, 13):
						if x == -3 or x == 3 or z == 8 or z == 12 or y == 11:
							m.add(Vector3i(x, y, z), Color("c79a5a") if (x + y + z) % 2 == 0 else Color("a87c42"))
			m.add(Vector3i(1, 15, 10), Color("ffd166"))
			m.add(Vector3i(1, 16, 10), Color("ff5c93"))
			m.add(Vector3i(-1, 15, 11), Color("7ee081"))
			m.add(Vector3i(4, 16, 6), Color("ffd166"))   # the bell
			# Pedals on a crank that turns.
			var crank := Node3D.new()
			crank.name = "Crank"
			crank.position = Vector3(0, 6, -2) * V
			var cm := VoxelMesher.new()
			_fill(cm, Vector3i(-2, -3, 0), Vector3i(-2, 3, 0), RIM)
			_fill(cm, Vector3i(-4, 3, -1), Vector3i(-3, 3, 1), Color("2b2b30"))
			_fill(cm, Vector3i(2, -3, 0), Vector3i(2, 3, 0), RIM)
			_fill(cm, Vector3i(3, -3, -1), Vector3i(4, -3, 1), Color("2b2b30"))
			_mesh(crank, cm, Vector3(0, 0, 0))
			root.add_child(crank)
			root.set_meta("seat_y", 14.6 * V)
			root.set_meta("seat_z", -4.5 * V)
			root.set_meta("bars", Vector3(4, 16, 5.5) * V)
			root.set_meta("pose", "pedal")
			root.set_meta("wheel_r", 6.0 * V)
			root.set_meta("horn", "bikebell")
			root.set_meta("back", Vector3(0, 10.5, -9) * V)   # on the rear rack, sidesaddle
		"motor":
			# Red scooter-style motorbike: step-through body, long seat for two, round headlight.
			var red := Color("d8352f")
			_add_wheel(root, -10.0, 5.0, 1, false, Color("3a3a40"))
			_add_wheel(root, 10.0, 5.0, 1, false, Color("3a3a40"))
			_fill(m, Vector3i(-3, 5, -14), Vector3i(3, 11, -4), red)           # rear body
			_fill(m, Vector3i(-2, 4, -4), Vector3i(2, 6, 6), Color("2b2b30"))  # floorboard
			_fill(m, Vector3i(-3, 6, 5), Vector3i(3, 17, 8), red)              # leg shield
			_fill(m, Vector3i(-2, 7, 8), Vector3i(2, 10, 11), red.darkened(0.15))   # front fender
			_line(m, Vector3(0, 17, 8), Vector3(0, 19, 7), RIM, 1)             # steering column
			_fill(m, Vector3i(-6, 19, 6), Vector3i(6, 19, 7), Color("2b2b30")) # handlebar
			_fill(m, Vector3i(-1, 17, 9), Vector3i(1, 19, 9), Color("fff4b0")) # headlight
			_fill(m, Vector3i(-3, 12, -14), Vector3i(3, 12, -3), Color("1f1a22"))   # long seat
			_fill(m, Vector3i(-1, 10, -15), Vector3i(1, 11, -15), Color("ff3b3b"))  # tail light
			_fill(m, Vector3i(-4, 13, -15), Vector3i(4, 13, -14), RIM)        # back grab bar
			root.set_meta("seat_y", 13.0 * V)
			root.set_meta("seat_z", -5.5 * V)
			root.set_meta("bars", Vector3(5.5, 19, 6.5) * V)
			root.set_meta("pose", "ride")
			root.set_meta("wheel_r", 5.5 * V)
			root.set_meta("horn", "horn")
			root.set_meta("back", Vector3(0, 13.0, -11.5) * V)
		"sportbike":
			var blue := Color("3fd0ff")
			_add_wheel(root, -11.0, 5.5, 1, false, Color("2f3440"))
			_add_wheel(root, 11.0, 5.5, 1, false, Color("2f3440"))
			_fill(m, Vector3i(-3, 7, -6), Vector3i(3, 12, 8), blue)               # tank and body
			_fill(m, Vector3i(-2, 13, 3), Vector3i(2, 15, 8), blue.darkened(0.15)) # tank top
			_fill(m, Vector3i(-3, 10, 8), Vector3i(3, 17, 12), blue)              # fairing
			_fill(m, Vector3i(-2, 17, 9), Vector3i(2, 19, 10), Color("8fd3ff"))   # windscreen
			_fill(m, Vector3i(-1, 12, 13), Vector3i(1, 13, 13), Color("fff4b0"))  # headlights
			_fill(m, Vector3i(-2, 12, -12), Vector3i(2, 13, -2), Color("1f1a22")) # seat, stepped up behind
			_fill(m, Vector3i(-2, 14, -12), Vector3i(2, 14, -8), blue.darkened(0.3))
			_line(m, Vector3(0, 9, -11), Vector3(0, 9, -4), Color("6a6f7a"), 1)   # swingarm
			_fill(m, Vector3i(-5, 16, 7), Vector3i(5, 16, 8), Color("2b2b30"))    # clip-on bars
			_fill(m, Vector3i(2, 6, -10), Vector3i(3, 8, -5), Color("9aa0aa"))    # exhaust
			_fill(m, Vector3i(-1, 11, -13), Vector3i(1, 12, -13), Color("ff3b3b"))
			root.set_meta("seat_y", 14.0 * V)
			root.set_meta("seat_z", -4.0 * V)
			root.set_meta("bars", Vector3(4.5, 16, 7.5) * V)
			root.set_meta("pose", "tuck")
			root.set_meta("wheel_r", 6.0 * V)
			root.set_meta("horn", "horn")
			root.set_meta("back", Vector3(0, 15.0, -10.0) * V)
		_:
			# Yellow convertible: open top, two seats, windshield, chrome bumpers.
			var y := Color("ffd166")
			for wz in [-13.0, 13.0]:
				for wx in [-10.0, 10.0]:
					_add_wheel(root, wz, 5.0, 1, false, Color("c9ccd1"), wx)
			_fill(m, Vector3i(-11, 4, -19), Vector3i(10, 9, 19), y)                 # body
			_fill(m, Vector3i(-11, 10, -19), Vector3i(10, 11, -9), y.darkened(0.08)) # rear deck
			_fill(m, Vector3i(-11, 10, 6), Vector3i(10, 11, 19), y.darkened(0.08))   # hood
			_fill(m, Vector3i(-9, 5, -8), Vector3i(8, 9, 5), Color("7a2b2b"))       # cabin floor (red leather)
			for sx in [-5, 4]:
				_fill(m, Vector3i(sx - 3, 6, -7), Vector3i(sx + 3, 8, -2), Color("8f3434"))   # seats
				_fill(m, Vector3i(sx - 3, 9, -8), Vector3i(sx + 3, 14, -7), Color("8f3434"))  # seat backs
			_fill(m, Vector3i(-10, 12, 5), Vector3i(9, 16, 5), Color(0.7, 0.9, 1.0))  # windshield
			_fill(m, Vector3i(-10, 12, 5), Vector3i(-10, 16, 5), RIM)
			_fill(m, Vector3i(9, 12, 5), Vector3i(9, 16, 5), RIM)
			_line(m, Vector3(-5, 10, 3), Vector3(-5, 13, 1), Color("2b2b30"))        # steering column
			_fill(m, Vector3i(-7, 13, 1), Vector3i(-3, 13, 1), Color("2b2b30"))      # steering wheel
			_fill(m, Vector3i(-12, 5, 20), Vector3i(11, 6, 20), RIM)                 # bumpers
			_fill(m, Vector3i(-12, 5, -20), Vector3i(11, 6, -20), RIM)
			for lx in [-9, 7]:
				_fill(m, Vector3i(lx, 8, 20), Vector3i(lx + 2, 9, 20), Color("fff4b0"))  # headlights
				_fill(m, Vector3i(lx, 8, -20), Vector3i(lx + 2, 9, -20), Color("ff3b3b"))  # tail lights
			root.set_meta("seat_y", 8.6 * V)
			root.set_meta("seat_z", -4.5 * V)
			root.set_meta("seat_x", -5.0 * V)   # the driver sits left
			root.set_meta("bars", Vector3(2.5, 13, 1.0) * V)
			root.set_meta("pose", "sit")
			root.set_meta("wheel_r", 5.5 * V)
			root.set_meta("horn", "horn")
			root.set_meta("back", Vector3(4.0, 8.6, -4.5) * V)   # the passenger seat, beside the driver
	_mesh(root, m, Vector3.ZERO)
	root.set_meta("lean", id != "sportscar")
	return root


## Every spinning wheel of a ride built by build().
static func wheels(ride: Node3D) -> Array:
	return ride.get_children().filter(func(c): return c.has_meta("wheel"))
