@tool
extends "res://levels/inferno/inferno_kit.gd"
## What the dwarves left on the field when they lost it: broken engines and war wagons on the flanks,
## craters, fire vents, fallen banners, spears and axes still standing in the ground, shields, helms and bones.
## Every piece claims its ground first, so none stands in another or in the lava. Only the footings of
## the two stone throwers collide, and what stands tall keeps to the far side, off the road.

const CHAR := Color(0.2, 0.135, 0.105)
const IRON_OLD := Color(0.24, 0.21, 0.21)
const BRASS := Color(0.62, 0.43, 0.18)
const CLOTH := Color(0.46, 0.09, 0.07)
const BONE_TINT := Color(0.72, 0.64, 0.54)
## Ground left bare to each side of a trench's middle.
const CLEAR_OF_LANES := 3.4

var _wreck: PackedVector2Array
var _inside: PackedVector2Array
var _lanes: Array = []

## Where the two stone throwers the run fights over stand, one beyond each trench.
const CATAPULT_SITES: Array[Vector3] = [Vector3(-6.0, 0.0, 11.5), Vector3(-6.0, 0.0, -11.5)]


func build(wreck: PackedVector2Array, rim: PackedVector2Array, lanes: Array) -> void:
	rng.seed = 3391
	_wreck = wreck
	_lanes = lanes
	_inside = Geometry2D.offset_polygon(rim, -3.0)[0]
	# The throwers themselves are siege_director.gd's; here they get their clear ring and their solid
	# footing, which the navigation mesh is baked round.
	for site: Vector3 in CATAPULT_SITES:
		# The thrower brings its own solid body.
		claim(site, 4.8)
	# The big wrecks first: they stand where they were placed, between the trenches and the edge.
	_engine("castle/siege-catapult-demolished", Vector3(-4.0, 0.0, -18.0), 3.2, 0.6)
	_engine("castle/siege-catapult-demolished", Vector3(19.0, 0.0, 21.5), 2.8, 2.5)
	_engine("castle/siege-ram-demolished", Vector3(-7.0, 0.0, 17.5), 2.8, 1.2)
	_engine("castle/siege-tower-demolished", Vector3(14.0, 0.0, -21.5), 2.4, -0.5)
	_engine("castle/siege-trebuchet-demolished", Vector3(31.0, 0.0, -20.8), 2.8, 2.9)
	_engine("castle/siege-ballista-demolished", Vector3(5.0, 0.0, 19.5), 2.8, 1.9)
	_engine("castle/siege-catapult-demolished", Vector3(31.0, 0.0, 20.8), 2.8, 4.1)
	_engine("castle/siege-ballista-demolished", Vector3(5.0, 0.0, -20.0), 2.2, 4.4)
	_engine("castle/siege-ram-demolished", Vector3(-0.5, 0.0, 21.6), 2.0, 2.7)
	_fallen_king(Vector3(23.0, 0.0, -20.5))
	# Sparingly: in a fight the ground has to read at a glance.
	_strew(5, 2.2, _crater)
	_strew(3, 0.9, _vent)
	_strew(7, 1.1, _banner)
	_strew(15, 0.8, _weapons)
	_strew(10, 0.75, _shield)
	_strew(8, 0.6, _helm)
	_strew(13, 0.9, _bones)
	_strew(4, 1.0, _cannon_balls)
	_strew(7, 0.8, _stump)
	_strew(5, 1.2, _fence)
	_strew(10, 0.6, _debris)
	_strew(36, 0.45, _pebble)
	join(self, 24.0)


## How far the spot is from the middle of the nearer trench.
func _off_lanes(point: Vector2) -> float:
	var near := 1000.0
	for lane: Array in _lanes:
		for i in lane.size() - 1:
			near = minf(near, Geometry2D.get_closest_point_to_segment(point, lane[i], lane[i + 1]).distance_to(point))
	return near


## Takes the ground if it is on the field, clear of the fallen boiler, the camp's face, the two
## spawns, the trenches the fight runs down and everything else.
func _take(at: Vector3, radius: float) -> bool:
	var point := Vector2(at.x, at.z)
	if not Geometry2D.is_point_in_polygon(point, _inside) or point.x < -11.5:
		return false
	if point.x > 33.0 and absf(absf(point.y) - 15.0) < 6.0:
		return false
	if Geometry2D.is_point_in_polygon(point, _wreck):
		return false
	for i in _wreck.size():
		if Geometry2D.get_closest_point_to_segment(point, _wreck[i], _wreck[(i + 1) % _wreck.size()]).distance_to(point) < radius + 1.6:
			return false
	if _off_lanes(point) < radius + CLEAR_OF_LANES:
		return false
	return claim(at, radius)


## Sets `count` of a thing down wherever there is room.
func _strew(count: int, radius: float, make: Callable) -> void:
	var made := 0
	for attempt in count * 12:
		if made >= count:
			return
		var at := Vector3(rng.randf_range(-15.0, 43.0), 0.0, rng.randf_range(-24.0, 24.0))
		if _take(at, radius):
			made += 1
			make.call(at)


## One of the siege engines left where it broke. Placed by hand, so its ground is taken even where it
## reaches into a thrower's ring: claim() would take none of it, and the strewn things would pile on it.
func _engine(id: String, at: Vector3, size: float, yaw: float) -> void:
	taken.append(Vector3(at.x, at.z, size * 1.5))
	model(id, at, size, yaw)
	screens(at, size)


## A dwarf king's statue thrown down, its head half sunk in the ash and its columns snapped.
func _fallen_king(at: Vector3) -> void:
	taken.append(Vector3(at.x, at.z, 4.2))
	screens(at, 2.0)
	screens(at + Vector3(3.0, 0.0, 0.8), 0.8)
	screens(at + Vector3(-4.0, 0.0, -0.2), 0.8)
	model("nature/statue_head", at + Vector3.DOWN * 0.7, 3.6, 0.7, Color(0.34, 0.27, 0.25), self, 0.45)
	model("nature/statue_columnDamaged", at + Vector3(3.0, -0.2, 0.8), 4.0, 1.1, Color(0.3, 0.23, 0.22))
	model("nature/statue_obelisk", at + Vector3(-4.0, -0.4, -0.2), 3.4, 2.0, Color(0.3, 0.23, 0.22), self, 1.1)


func _cannon_balls(at: Vector3) -> void:
	for spot: Vector3 in [Vector3(0.0, 0.2, 0.0), Vector3(0.55, 0.2, 0.1), Vector3(0.25, 0.2, 0.5), Vector3(0.27, 0.6, 0.2)]:
		model("pirate/cannon-ball", at + spot, 0.85, rng.randf() * TAU, Color(0.5, 0.42, 0.4))


## What is left of the trees that stood here.
func _stump(at: Vector3) -> void:
	clutters(at, 0.5)
	if rng.randf() < 0.5:
		model("graveyard/trunk-long", at, rng.randf_range(1.2, 2.2), rng.randf() * TAU, Color(0.3, 0.2, 0.18), self,
				rng.randf_range(-0.25, 0.25))
	else:
		model("nature/stump_oldTall", at, rng.randf_range(1.4, 2.4), rng.randf() * TAU, Color(0.16, 0.1, 0.085))


func _fence(at: Vector3) -> void:
	clutters(at, 1.0)
	model("graveyard/iron-fence-damaged", at, rng.randf_range(1.5, 2.1), rng.randf() * TAU, Color(0.55, 0.45, 0.42))


func _debris(at: Vector3) -> void:
	model("graveyard/debris-wood" if rng.randf() < 0.5 else "graveyard/debris", at, rng.randf_range(1.6, 2.6),
			rng.randf() * TAU, CHARRED)


## A crack the fire under the plain breathes out of.
func _vent(at: Vector3) -> void:
	var dark := toon(Color(0.11, 0.08, 0.08), 0.15, STONE_TEXTURE)
	for i in 7:
		var around := Vector2.from_angle(TAU * i / 7.0) * 0.6
		stone("Stone_mid_%03d" % rng.randi_range(1, 10), at + Vector3(around.x, 0.0, around.y), 0.55,
				rng.randf_range(0.25, 0.55), dark, rng.randf() * TAU)
	for i in 3:
		var tall := rng.randf_range(0.6, 1.2)
		var flame := ShaderMaterial.new()
		flame.shader = preload("res://levels/cave/cave_flame.gdshader")
		flame.set_shader_parameter(&"height", tall)
		flame.set_shader_parameter(&"sway", 0.1)
		add(prism(6, 0.14, 0.2, tall * 0.3, tall * 0.7), flame,
				Transform3D(Basis(), at + Vector3(sin(i * 2.1) * 0.2, 0.0, cos(i * 2.1) * 0.2)))
	motes(at + Vector3.UP * 0.8, Vector3(0.2, 0.3, 0.2), 10, Color(1.0, 0.55, 0.15), 1.4, 0.09)
	glow(at, 3.0, Color(1.0, 0.36, 0.05), 0.55)


## A burnt pit with its rim thrown up and embers still in the middle.
func _crater(at: Vector3) -> void:
	var dark := toon(Color(0.11, 0.08, 0.08), 0.15, STONE_TEXTURE)
	var size := rng.randf_range(1.2, 2.0)
	for i in 11:
		var around := Vector2.from_angle(TAU * i / 11.0 + rng.randf_range(-0.15, 0.15)) * size
		stone("Stone_mid_%03d" % rng.randi_range(1, 10), at + Vector3(around.x, 0.0, around.y),
				rng.randf_range(0.5, 0.95), rng.randf_range(0.2, 0.45), dark, rng.randf() * TAU)
	add(prism(9, size * 0.55, size * 0.45, 0.04), shine(Color(1.0, 0.3, 0.04), 0.7), Transform3D(Basis(), at + Vector3.UP * 0.02))
	glow(at, size * 1.8, Color(1.0, 0.36, 0.05), 0.4)


## A dwarf banner, its pole leaning and its cloth torn into tails.
func _banner(at: Vector3) -> void:
	var lean := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, rng.randf_range(0.08, 0.42))
	var head := at + lean * Vector3(0.0, 2.3, 0.0)
	clutters(at, 0.8)
	rod(at, head, 0.07, 0.05, toon(CHAR, 0.2))
	rod(head, head + lean * Vector3(0.0, 0.28, 0.0), 0.1, 0.0, toon(BRASS, 0.5))
	var cloth := toon(CLOTH.darkened(rng.randf_range(0.0, 0.25)), 0.2)
	rod(head + lean * Vector3(-0.05, -0.1, 0.0), head + lean * Vector3(0.95, -0.1, 0.0), 0.04, 0.04, toon(CHAR))
	for i in 4:
		var long := rng.randf_range(0.55, 1.15)
		var strip := BoxMesh.new()
		strip.size = Vector3(0.22, long, 0.035)
		add(strip, cloth, Transform3D(lean, head + lean * Vector3(0.13 + i * 0.23, -0.12 - long * 0.5, 0.0)))
	var mark := BoxMesh.new()
	mark.size = Vector3(0.24, 0.24, 0.05)
	add(mark, toon(BRASS, 0.4), Transform3D(lean * Basis(Vector3.BACK, PI / 4.0), head + lean * Vector3(0.48, -0.5, 0.0)))


## Spears and axes still standing where they fell.
func _weapons(at: Vector3) -> void:
	var wood := toon(CHAR.lightened(0.1), 0.2)
	var iron := toon(Color(0.42, 0.38, 0.37), 0.6)
	clutters(at, 0.6)
	for i in rng.randi_range(1, 3):
		var foot := at + Vector3(rng.randf_range(-0.4, 0.4), -0.1, rng.randf_range(-0.4, 0.4))
		var lean := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, rng.randf_range(0.1, 0.55))
		if rng.randf() < 0.55:
			var top := foot + lean * Vector3(0.0, rng.randf_range(1.0, 1.6), 0.0)
			rod(foot, top, 0.04, 0.035, wood)
			rod(top, top + lean * Vector3(0.0, 0.3, 0.0), 0.08, 0.0, iron)
		else:
			var top := foot + lean * Vector3(0.0, 0.9, 0.0)
			rod(foot, top, 0.055, 0.05, wood)
			var head := BoxMesh.new()
			head.size = Vector3(0.46, 0.3, 0.07)
			add(head, iron, Transform3D(lean, top + lean * Vector3(0.14, -0.05, 0.0)))


## A round dwarf shield lying or half stood up, or the KayKit broken pair.
func _shield(at: Vector3) -> void:
	if rng.randf() < 0.3:
		kit("dungeon/sword_shield_broken", at + Vector3.UP * 0.12, 0.55, rng.randf() * TAU)
		return
	var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.0, 0.7))
	var centre := at + Vector3.UP * 0.14
	var size := rng.randf_range(0.36, 0.52)
	add(prism(8, size, size, 0.09), toon(IRON_OLD, 0.4), Transform3D(turn, centre))
	add(prism(8, size * 0.72, size * 0.72, 0.12), toon(CLOTH.darkened(0.2), 0.2), Transform3D(turn, centre))
	add(prism(6, size * 0.24, size * 0.16, 0.2, 0.05), toon(BRASS, 0.5), Transform3D(turn, centre))


## A horned helm, on its own or by the skull that wore it.
func _helm(at: Vector3) -> void:
	var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, rng.randf_range(-0.4, 0.4))
	var iron := toon(IRON_OLD.lightened(0.1), 0.6)
	var dome := SphereMesh.new()
	dome.radius = 0.28
	dome.height = 0.3
	dome.is_hemisphere = true
	dome.radial_segments = 8
	dome.rings = 3
	add(dome, iron, Transform3D(turn, at + Vector3.UP * 0.04))
	add(prism(8, 0.31, 0.31, 0.07), toon(BRASS, 0.4), Transform3D(turn, at + Vector3.UP * 0.02))
	for side: float in [-1.0, 1.0]:
		var root := at + turn * Vector3(side * 0.24, 0.14, 0.0)
		var bend := at + turn * Vector3(side * 0.46, 0.2, 0.0)
		rod(root, bend, 0.08, 0.055, toon(BONE_TINT, 0.25))
		rod(bend, at + turn * Vector3(side * 0.52, 0.42, 0.0), 0.055, 0.0, toon(BONE_TINT, 0.25))
	if rng.randf() < 0.4:
		kit("halloween/skull", at + turn * Vector3(0.0, 0.0, 0.5), 0.4, rng.randf() * TAU, self, BONE_TINT)


func _bones(at: Vector3) -> void:
	var pick := rng.randi() % 6
	if pick == 0:
		kit("halloween/ribcage", at + Vector3.UP * 0.25, rng.randf_range(0.9, 1.4), rng.randf() * TAU, self, BONE_TINT)
	elif pick == 1:
		kit("halloween/skull", at, rng.randf_range(0.5, 0.75), rng.randf() * TAU, self, BONE_TINT)
	for i in rng.randi_range(1, 3):
		kit("halloween/bone_%s" % "ABC"[rng.randi() % 3],
				at + Vector3(rng.randf_range(-0.5, 0.5), 0.05, rng.randf_range(-0.5, 0.5)),
				rng.randf_range(0.8, 1.3), rng.randf() * TAU, self, BONE_TINT)


func _pebble(at: Vector3) -> void:
	stone("Stone_lit_%03d" % rng.randi_range(1, 20), at, rng.randf_range(0.2, 0.55), rng.randf_range(0.12, 0.3),
			toon(Color(0.22, 0.16, 0.155), 0.2, STONE_TEXTURE), rng.randf() * TAU)
