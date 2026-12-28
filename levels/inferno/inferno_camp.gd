@tool
extends "res://levels/cave/cave_camp.gd"
## The dwarves' camp in the wreck of their own war engine: its riveted hull fallen across the field
## as the wall, curving forward at both ends round two of the four tower blocks, a ram's bearded head
## over the gate, a wheel taller than the camp, the forge in a boiler. It keeps the cave Fortress's
## working parts (gate doors, town points, stall colliders), so the run plays the same way.

const PACKS := "res://contents/assets/environment/inferno_kenney/"
const FrostGate := preload("res://levels/inferno/inferno_frost_gate.gd")
const ShotAngles := preload("res://entities/enemy/cutscene/shot_angles.gd")
const IRON_HULL := Color(0.25, 0.21, 0.22)
const PLATE := Color(0.33, 0.27, 0.26)
const RUST := Color(0.38, 0.2, 0.12)
const BRASS := Color(0.66, 0.45, 0.18)
const CLOTH := Color(0.46, 0.09, 0.07)
const FROST := Color(0.45, 0.72, 1.0)
## The group of the gate towers' crossbows, how high they sit, how far out from the wall's line, and
## how far before each its bolt leaves.
const BALLISTAE := &"inferno_ballista"
const BALLISTA_HEIGHT := 5.3
const BALLISTA_FORWARD := 0.55
const BALLISTA_REACH := 1.8
## The hull's face as (distance from the middle along z, x), from the gate to the wall's end.
const FACE: Array[Vector2] = [Vector2(1.95, -18.2), Vector2(8.0, -18.2), Vector2(10.5, -16.2), Vector2(15.0, -15.0),
		Vector2(19.0, -15.8), Vector2(22.0, -18.2), Vector2(24.5, -18.6)]
## The tower blocks, W1 to W4: the outer two stand forward on the curve.
const BLOCKS_AT: Array[Vector3] = [Vector3(-16.0, 3.89, -11.6), Vector3(-21.1, 6.16, -4.62),
		Vector3(-21.1, 6.16, 4.62), Vector3(-16.0, 3.89, 11.6)]
## Stretches of hull that are stove in as the Fortress loses HP: {middle z: damage stage}.
const STOVE: Dictionary[float, int] = {-6.6: 1, 6.6: 1, -15.6: 2, 15.6: 2, -19.6: 3, 19.6: 3}
const STOVE_HALF := 1.4


func build() -> void:
	shadow_tint = Color(0.42, 0.16, 0.14)
	prop_tint = Color(0.84, 0.7, 0.62)
	closed = true
	super()
	_deck_plates()
	_guns()
	_ballistae()


## The chase camera stops at anything solid, so nothing here is solid much above what is seen.
func block(size: Vector3, at: Vector3, yaw := 0.0) -> void:
	var high := minf(size.y, 3.4 if size.y >= 8.0 else 2.0)
	super(Vector3(size.x, high, size.z), Vector3(at.x, high * 0.5, at.z), yaw)


## Sheets of hull laid as a floor from the gate to the forge and the shop.
func _deck_plates() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 77
	var holder := Node3D.new()
	add_child(holder)
	for run: Array in [[Vector2(-22.0, 0.0), Vector2(-36.0, -1.0)], [Vector2(-36.0, -1.0), Vector2(-39.0, -8.0)],
			[Vector2(-36.0, -1.0), Vector2(-44.0, -4.0)], [Vector2(-36.0, -1.0), Vector2(-46.0, 4.0)]]:
		var from: Vector2 = run[0]
		var to: Vector2 = run[1]
		var steps := int(from.distance_to(to) / 1.7)
		for i in steps + 1:
			var along := from.lerp(to, float(i) / maxi(steps, 1))
			for side: float in [-0.8, 0.8]:
				var spot := along + (to - from).normalized().orthogonal() * side
				box(Vector3(1.55, 0.05, 1.55), Vector3(spot.x, 0.02 + random.randf() * 0.015, spot.y),
						toon((IRON_HULL if random.randf() < 0.7 else RUST).darkened(random.randf_range(0.0, 0.25)), 0.1),
						-(to - from).angle() + random.randf_range(-0.08, 0.08), holder)
	join(holder, 24.0)


## The engine's own guns, hauled behind the hull and laid on the field.
func _guns() -> void:
	for side: float in [-1.0, 1.0]:
		_prop(PACKS + "pirate/cannon-mobile.glb", Vector3(-20.5, 0.0, side * 15.4), 1.9, PI / 2.0, self,
				Color(0.56, 0.4, 0.35))
		for i in 3:
			_prop(PACKS + "pirate/cannon-ball.glb", Vector3(-21.3 + i * 0.6, 0.2, side * 17.7), 0.8, 0.0, self,
					Color(0.5, 0.42, 0.4))
		block(Vector3(3.0, 2.0, 3.0), Vector3(-20.5, 1.0, side * 15.4))


## A great crossbow on top of each of the gate's two towers, before its mast: what bolts Viêm Long down when it
## falls (bosses/breaks/dragon_fall.gd, which finds them in BALLISTAE and draws each back as it looses).
func _ballistae() -> void:
	var iron := toon(IRON_HULL, 0.45)
	var brass := toon(BRASS, 0.45)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(WALL_X + BALLISTA_FORWARD, BALLISTA_HEIGHT, side * (GATE_HALF + 0.65))
		box(Vector3(0.8, 0.12, 0.6), foot + Vector3(0.1, -0.4, 0.0), toon(PLATE, 0.4))
		rod(foot + Vector3(0.1, -0.45, 0.0), foot + Vector3(0.1, -0.1, 0.0), 0.15, 0.11, iron)
		var bow := Node3D.new()
		bow.add_to_group(BALLISTAE)
		bow.position = foot
		add_child(bow)
		box(Vector3(1.35, 0.17, 0.22), Vector3(0.55, 0.0, 0.0), toon(RUST, 0.3), 0.0, bow)
		box(Vector3(0.22, 0.26, 0.34), Vector3(0.0, -0.02, 0.0), iron, 0.0, bow)
		for wing: float in [-1.0, 1.0]:
			var tip := Vector3(0.82, 0.06, wing * 0.82)
			rod(Vector3(1.12, 0.06, wing * 0.08), Vector3(1.1, 0.06, wing * 0.46), 0.085, 0.07, brass, bow)
			rod(Vector3(1.1, 0.06, wing * 0.46), tip, 0.07, 0.04, brass, bow)
			rod(tip, Vector3(0.2, 0.09, 0.0), 0.014, 0.014, iron, bow)
		join(bow, 100.0)
		# The bolt on it, which is put away when it looses.
		var bolt := Node3D.new()
		bolt.name = "Loaded"
		bow.add_child(bolt)
		rod(Vector3(-0.05, 0.16, 0.0), Vector3(1.3, 0.16, 0.0), 0.05, 0.05, toon(TIMBER, 0.2), bolt)
		rod(Vector3(1.3, 0.16, 0.0), Vector3(1.55, 0.16, 0.0), 0.11, 0.0, toon(Color(0.55, 0.5, 0.52), 0.6), bolt)
		box(Vector3(0.3, 0.22, 0.03), Vector3(0.1, 0.22, 0.0), toon(CLOTH, 0.4), 0.0, bolt)
		bow.scale = Vector3.ONE * 1.35


func slots() -> Array[Vector3]:
	return BLOCKS_AT


## Where the hull's face stands at a distance from the middle.
func face_x(z: float) -> float:
	var out := absf(z)
	for i in FACE.size() - 1:
		if out <= FACE[i + 1].x:
			return lerpf(FACE[i].y, FACE[i + 1].y, clampf((out - FACE[i].x) / (FACE[i + 1].x - FACE[i].x), 0.0, 1.0))
	return FACE[FACE.size() - 1].y


## The ground inside the two curves of the hull: nothing walks there.
func holes() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for side: float in [-1.0, 1.0]:
		var shape := PackedVector2Array([Vector2(-19.0, side * 8.2)])
		for z: float in [8.6, 10.5, 15.0, 19.0, 21.0]:
			shape.append(Vector2(face_x(z) + 0.7, side * z))
		# The wall's end, and the fallen wheel on the south.
		shape.append(Vector2(-14.0, side * 21.6))
		shape.append(Vector2(-14.0, side * 25.4))
		shape.append(Vector2(-19.0, side * 25.4))
		found.append(shape)
	return found


## One panel of hull at z, turned to follow the face, standing `height` tall.
func _panel(holder: Node3D, z: float, height: float, random: RandomNumberGenerator, lean := 0.0) -> void:
	var here := face_x(z)
	var yaw := atan2(face_x(z + 0.5) - face_x(z - 0.5), 1.0)
	var turn := Basis(Vector3.UP, yaw)
	var at := Vector3(here - 0.25, 0.0, z)
	var tilt := turn * Basis(Vector3.BACK, lean)
	var shade := random.randf_range(0.0, 0.25)
	var plate := BoxMesh.new()
	plate.size = Vector3(0.55, height, 1.42)
	add(plate, toon((IRON_HULL if random.randf() < 0.75 else RUST).darkened(shade), 0.35),
			Transform3D(tilt, at + tilt * Vector3(0.0, height * 0.5, 0.0)), holder)
	var lip := BoxMesh.new()
	lip.size = Vector3(0.75, 0.22, 1.46)
	add(lip, toon(BRASS.darkened(shade), 0.4), Transform3D(tilt, at + tilt * Vector3(0.0, height, 0.0)), holder)
	var rib := BoxMesh.new()
	rib.size = Vector3(0.22, height * 0.96, 0.2)
	add(rib, toon(PLATE.darkened(shade), 0.45), Transform3D(tilt, at + tilt * Vector3(0.33, height * 0.48, 0.71)), holder)
	var frame := toon(IRON_HULL.darkened(0.25), 0.3)
	rod(at + tilt * Vector3(-0.34, 0.0, -0.62), at + tilt * Vector3(-0.34, height, -0.62), 0.1, 0.1, frame, holder)
	rod(at + tilt * Vector3(-0.34, 0.15, -0.6), at + tilt * Vector3(-0.34, height * 0.85, 0.6), 0.06, 0.06, frame, holder)
	rod(at + tilt * Vector3(-0.36, height * 0.55, -0.7), at + tilt * Vector3(-0.36, height * 0.55, 0.7), 0.07, 0.07,
			toon(RUST.darkened(0.2), 0.3), holder)
	for y: float in [0.45, height * 0.55, height - 0.4]:
		for dz: float in [-0.45, 0.35]:
			var rivet := BoxMesh.new()
			rivet.size = Vector3(0.1, 0.13, 0.13)
			add(rivet, toon(BRASS, 0.5), Transform3D(tilt, at + tilt * Vector3(0.32, y, dz)), holder)


func _stove_at(z: float) -> bool:
	return STOVE.keys().any(func(middle: float) -> bool: return absf(z - middle) <= STOVE_HALF)


func _wall() -> void:
	var z := GATE_HALF + 1.2
	while z <= WALL_END:
		for side: float in [-1.0, 1.0]:
			var at := side * z
			# Its colliders stop low (block), so a film's camera has to be told how it stands.
			ShotAngles.mark(self, Vector3(face_x(at), 0.0, at), 0.8, ShotAngles.VIEW_WALLS)
			if _stove_at(at) or _behind_platform(at):
				continue
			var high := 3.0 + (0.45 if int(z / 1.4) % 3 == 0 else 0.0) + rng.randf_range(-0.12, 0.12)
			_panel(self, at, high, rng, rng.randf_range(-0.07, 0.07))
			# Spikes of broken strut out of the face.
			if int(z / 1.4) % 3 == 1:
				rod(Vector3(face_x(at), 1.2, at), Vector3(face_x(at) + 1.0, 1.7, at), 0.13, 0.0, toon(PLATE, 0.5))
		z += 1.4
	# The long pipe that ran down the hull.
	for side: float in [-1.0, 1.0]:
		var last := Vector3(face_x(GATE_HALF + 1.0) - 0.75, 2.5, side * (GATE_HALF + 1.0))
		for reach: float in [8.0, 10.5, 15.0, 19.0, 22.0]:
			var next := Vector3(face_x(reach) - 0.75, 2.5, side * reach)
			rod(last, next, 0.28, 0.28, toon(RUST.darkened(0.15), 0.3))
			last = next
		for reach: float in [13.5, 18.0, 21.5]:
			rod(Vector3(face_x(reach) - 3.0, 0.0, side * reach), Vector3(face_x(reach) - 0.5, 2.3, side * reach), 0.2, 0.16,
					toon(IRON_HULL, 0.4))
		# Colliders along the face, the curve in pieces.
		block(Vector3(5.6, 8.0, 8.4 - GATE_HALF), Vector3(-20.4, 4.0, side * (GATE_HALF + (8.4 - GATE_HALF) * 0.5)))
		var from := 8.4
		while from < WALL_END:
			var to := minf(from + 2.0, WALL_END)
			var front := maxf(face_x(from), face_x(to)) + 0.6
			block(Vector3(front + 23.2, 8.0, to - from), Vector3((front - 23.2) * 0.5, 4.0, side * (from + to) * 0.5))
			from = to
	_great_wheel(Vector3(-18.8, 4.6, -24.0), 5.0)
	_fallen_wheel(Vector3(-17.6, 0.35, 23.4), 3.4)
	block(Vector3(3.8, 4.0, 3.8), Vector3(-16.0, 2.0, 23.4))


## The engine's drive wheel, still standing at the north end.
func _great_wheel(centre: Vector3, radius: float) -> void:
	var iron := toon(IRON_HULL, 0.45)
	var teeth := 16
	for i in teeth:
		var a := Vector2.from_angle(TAU * i / teeth) * radius
		var b := Vector2.from_angle(TAU * (i + 1) / teeth) * radius
		for depth: float in [-0.5, 0.5]:
			rod(centre + Vector3(a.x, a.y, depth), centre + Vector3(b.x, b.y, depth), 0.38, 0.38, iron)
			if i % 2 == 0:
				rod(centre + Vector3(0.0, 0.0, depth), centre + Vector3(a.x, a.y, depth), 0.24, 0.18, toon(RUST, 0.3))
		rod(centre + Vector3(a.x, a.y, -0.75), centre + Vector3(a.x, a.y, 0.75), 0.2, 0.2, toon(BRASS, 0.4))
	rod(centre + Vector3(0.0, 0.0, -1.1), centre + Vector3(0.0, 0.0, 1.1), 1.1, 1.1, toon(BRASS, 0.4))
	rod(centre + Vector3(0.0, 0.0, 1.1), centre + Vector3(0.0, 0.0, 1.5), 0.5, 0.2, iron)


func _fallen_wheel(centre: Vector3, radius: float) -> void:
	var iron := toon(IRON_HULL, 0.45)
	for i in 14:
		var a := Vector2.from_angle(TAU * i / 14.0) * radius
		var b := Vector2.from_angle(TAU * (i + 1) / 14.0) * radius
		rod(centre + Vector3(a.x, 0.0, a.y * 0.55), centre + Vector3(b.x, 0.25 if i % 7 == 0 else 0.0, b.y * 0.55), 0.3, 0.3, iron)
		if i % 2 == 0:
			rod(centre, centre + Vector3(a.x, 0.0, a.y * 0.55), 0.18, 0.14, toon(RUST, 0.3))
	rod(centre + Vector3.DOWN * 0.3, centre + Vector3.UP * 0.9, 0.7, 0.55, toon(BRASS, 0.4))


## Each stretch of STOVE twice: whole, and torn open to its frame with the plates thrown out.
func _break_stretches() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 8123
	for middle: float in STOVE:
		var whole := Node3D.new()
		var broken := Node3D.new()
		broken.visible = false
		var z := middle - STOVE_HALF + 0.7
		while z <= middle + STOVE_HALF:
			_panel(whole, z, 3.1, random, random.randf_range(-0.05, 0.05))
			# Stubs of plate, bent outward, and the frame laid bare.
			_panel(broken, z, random.randf_range(0.5, 1.1), random, random.randf_range(-0.5, -0.25))
			var x := face_x(z) - 0.45
			rod(Vector3(x, 0.0, z), Vector3(x + random.randf_range(-0.3, 0.3), random.randf_range(1.6, 2.6), z), 0.1, 0.08,
					toon(PLATE, 0.5), broken)
			z += 1.4
		for i in 9:
			var size := random.randf_range(0.5, 1.1)
			var plate := BoxMesh.new()
			plate.size = Vector3(size, 0.12, size * 0.75)
			var turn := Basis.from_euler(Vector3(random.randf_range(-0.35, 0.35), random.randf() * TAU,
					random.randf_range(-0.35, 0.35)))
			var spot_z := middle + random.randf_range(-STOVE_HALF, STOVE_HALF)
			add(plate, toon((IRON_HULL if i % 3 else RUST).darkened(random.randf_range(0.0, 0.3)), 0.35),
					Transform3D(turn, Vector3(face_x(spot_z) + random.randf_range(0.5, 2.6), 0.2, spot_z)), broken)
		_breaks.append({"whole": whole, "broken": broken, "stage": STOVE[middle]})


## A tower block: an armoured turret of the engine, plated eight ways, its deck at the slot's height.
func _platform(slot: Vector3, id: String) -> void:
	var mark := Marker3D.new()
	mark.name = id
	mark.position = slot
	add_child(mark)
	var centre := Vector3(slot.x + 0.5, 0.0, slot.z)
	ShotAngles.mark(self, centre, 2.2, ShotAngles.VIEW_WALLS)
	var deck := slot.y - 0.1
	var turn := Basis(Vector3.UP, PI / 8.0)
	add(prism(8, 2.15, 1.85, deck - 0.3), toon(IRON_HULL, 0.35), Transform3D(turn, centre))
	for i in 8:
		var around := Vector2.from_angle(TAU * i / 8.0 + PI / 8.0)
		rod(centre + Vector3(around.x * 2.2, 0.0, around.y * 2.2), centre + Vector3(around.x * 1.9, deck - 0.3, around.y * 1.9),
				0.17, 0.15, toon(PLATE, 0.45))
	for height: float in [0.5, deck * 0.55, deck - 0.45]:
		var wide := lerpf(2.15, 1.85, height / deck) + 0.14
		add(prism(8, wide, wide, 0.24), toon(BRASS, 0.4), Transform3D(turn, centre + Vector3.UP * height))
	for i in 8:
		box(Vector3(0.47, 0.22, 3.5 - absf(i - 3.5) * 0.32), centre + Vector3(-1.72 + i * 0.49, deck, 0.0),
				toon(PLATE.darkened(rng.randf_range(0.0, 0.2)), 0.3))
	for i in 3:
		box(Vector3(0.34, 0.62, 0.72), centre + Vector3(1.82, deck + 0.22, -0.9 + i * 0.9), toon(IRON_HULL, 0.4))
		box(Vector3(0.4, 0.14, 0.78), centre + Vector3(1.82, deck + 0.58, -0.9 + i * 0.9), toon(BRASS, 0.4))
	var front := centre.x + 2.14
	box(Vector3(0.08, 0.1, 1.2), Vector3(front, deck - 0.7, slot.z), toon(BRASS, 0.5))
	for i in 3:
		var long := 1.5 if i == 1 else 1.1
		box(Vector3(0.05, long, 0.34), Vector3(front, deck - 0.75 - long * 0.5, slot.z - 0.36 + i * 0.36), toon(CLOTH, 0.2))


## The way through: the engine's ram housing, two piston towers and its bearded head above.
func _gateway() -> void:
	var iron := toon(IRON_HULL, 0.45)
	var plate := toon(PLATE, 0.45)
	var brass := toon(BRASS, 0.45)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(WALL_X, 0.0, side * (GATE_HALF + 0.65))
		add(prism(8, 0.75, 0.66, 4.8), iron, Transform3D(Basis(Vector3.UP, PI / 8.0), at))
		for height: float in [0.3, 2.3, 4.6]:
			add(prism(8, 0.88, 0.88, 0.28), brass, Transform3D(Basis(Vector3.UP, PI / 8.0), at + Vector3.UP * height))
		rod(at + Vector3.UP * 4.8, at + Vector3.UP * 6.1, 0.24, 0.2, plate)
		rod(at + Vector3(-0.6, 0.0, side * 0.7), at + Vector3(-0.6, 5.6, side * 0.7), 0.2, 0.2, toon(RUST, 0.3))
		kit("dungeon/torch_lit", at + Vector3(0.82, 2.6, 0.0), 1.1, 0.0)
		_flame(at + Vector3(0.82, 3.25, 0.0), 0.17, 0.6)
		glow(at + Vector3(1.0, 0.0, 0.0), 4.0, AMBER, 0.55)
	ShotAngles.mark(self, Vector3(WALL_X, 0.0, 0.0), GATE_HALF + 1.2, ShotAngles.VIEW_WALLS)
	box(Vector3(1.0, 0.5, 4.6), Vector3(WALL_X, 4.75, 0.0), iron)
	_ram_head(Vector3(WALL_X + 0.45, 5.45, 0.0))
	for i in 8:
		var z := -1.75 + i * 0.5
		rod(Vector3(WALL_X - 0.2, 3.6, z), Vector3(WALL_X - 0.2, 4.7, z), 0.08, 0.08, plate)
		rod(Vector3(WALL_X - 0.2, 3.6, z), Vector3(WALL_X - 0.2, 3.35, z), 0.08, 0.01, plate)
	rod(Vector3(WALL_X - 0.2, 4.1, -2.1), Vector3(WALL_X - 0.2, 4.1, 2.1), 0.08, 0.08, plate)


## A dwarf's face in iron and brass: helm, brow, burning eyes, nose, braided beard, horns.
func _ram_head(at: Vector3) -> void:
	var iron := toon(PLATE, 0.5)
	var brass := toon(BRASS, 0.5)
	box(Vector3(0.7, 1.0, 1.7), at + Vector3(0.0, 0.35, 0.0), iron)
	box(Vector3(0.85, 0.5, 1.9), at + Vector3(-0.05, 1.05, 0.0), toon(IRON_HULL, 0.45))
	box(Vector3(0.95, 0.22, 2.0), at + Vector3(0.0, 0.78, 0.0), brass)
	box(Vector3(0.3, 0.55, 0.34), at + Vector3(0.45, 0.35, 0.0), brass)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.1, 0.16, 0.34), at + Vector3(0.38, 0.55, side * 0.46), shine(Color(1.0, 0.4, 0.05), 2.2))
		rod(at + Vector3(0.0, 1.05, side * 0.95), at + Vector3(0.05, 1.3, side * 1.8), 0.28, 0.18, brass)
		rod(at + Vector3(0.05, 1.3, side * 1.8), at + Vector3(0.25, 1.95, side * 2.0), 0.18, 0.0, brass)
		rod(at + Vector3(0.45, 0.1, side * 0.08), at + Vector3(0.45, -0.15, side * 0.95), 0.2, 0.08, iron)
	for i in 3:
		var z := (i - 1) * 0.55
		var long := 1.0 if i == 1 else 0.72
		rod(at + Vector3(0.3, -0.05, z), at + Vector3(0.42, -long, z * 1.05), 0.27, 0.14, iron)
		rod(at + Vector3(0.43, -long + 0.14, z * 1.05), at + Vector3(0.45, -long - 0.06, z * 1.05), 0.19, 0.19, brass)


## Two leaves of iron plate, laid out as GateDoors expects them.
func _doors() -> void:
	fortress_model = Node3D.new() if Engine.is_editor_hint() else (load(OCCLUDER) as GDScript).new() as Node3D
	fortress_model.name = "FortressModel"
	fortress_model.position = Vector3(MODEL_X, 0.0, 0.0)
	var gatehouse := Node3D.new()
	gatehouse.name = "Gatehouse"
	fortress_model.add_child(gatehouse)
	var doors := Node3D.new()
	doors.name = "RecessedTimberDoors"
	gatehouse.add_child(doors)
	for side: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.name = "NorthLeaf" if side < 0.0 else "SouthLeaf"
		doors.add_child(leaf)
		for i in 4:
			var z := side * (GateDoors.HINGE_Z - 0.22 - i * 0.43)
			var plank := box(Vector3(0.18, 3.2 + rng.randf_range(-0.05, 0.08), 0.4), Vector3(GateDoors.LEAF_X, 1.65, z),
					toon(PLATE.darkened(rng.randf_range(0.0, 0.2)), 0.4), 0.0, leaf)
			plank.name = "Plank%d" % (i + 1)
		for height: float in [0.7, 2.6]:
			box(Vector3(0.06, 0.18, 1.66), Vector3(GateDoors.LEAF_X + 0.12, height, side * 0.87), toon(BRASS, 0.45), 0.0, leaf)


## The bridge over the gate where the commander stands, and the engine's chimneys at the north.
func _command_deck() -> void:
	for i in 7:
		box(Vector3(0.5, 0.16, 5.4), Vector3(-23.0 + i * 0.52, 5.45, 0.0), toon(PLATE.darkened(rng.randf_range(0.0, 0.2)), 0.3))
	for side: float in [-1.0, 1.0]:
		for x: float in [-23.1, -19.9]:
			rod(Vector3(x, 0.0, side * 2.75), Vector3(x, 5.45, side * 2.6), 0.2, 0.16, toon(IRON_HULL, 0.4))
		rod(Vector3(-23.1, 6.3, side * 2.65), Vector3(-19.9, 6.3, side * 2.65), 0.07, 0.07, toon(BRASS, 0.4))
	for chimney: Array in [[Vector3(-25.0, 0.0, -20.5), 8.0, 0.14], [Vector3(-28.5, 0.0, -21.2), 6.2, -0.22]]:
		var at: Vector3 = chimney[0]
		var top := at + Vector3(chimney[2], 1.0, 0.0).normalized() * float(chimney[1])
		rod(at, top, 0.9, 0.7, toon(IRON_HULL, 0.45))
		block(Vector3(2.0, 4.0, 2.0), at + Vector3.UP * 2.0)
		for t: float in [0.3, 0.65, 0.97]:
			rod(at.lerp(top, t - 0.02), at.lerp(top, t + 0.02), 1.05 - t * 0.2, 1.05 - t * 0.2, toon(BRASS, 0.4))
		motes(top + Vector3.UP * 0.5, Vector3(0.4, 0.3, 0.4), 20, Color(0.3, 0.2, 0.19, 0.8), 1.2, 0.7)


## In the place of the cave's lift: the stair the company came down, climbing to the arch in the rock
## that still breathes the ice cave's cold.
func _lift() -> void:
	var gate := FrostGate.new()
	add_child(gate)
	var face := LIFT + Vector3(-4.2, 0.0, 0.0)
	gate.build(face)
	glows.append_array(gate.glows)
	block(Vector3(6.4, 4.0, 4.4), LIFT + Vector3(-1.0, 2.0, 0.0))
	# The rock is as tall as it looks, so the chase camera stops at its face.
	gate.block(Vector3(3.8, 11.0, 17.0), face + Vector3(-2.1, 5.5, 0.0))


## The forge built into a cracked boiler lying on its side: its firebox is the hearth.
func _forge() -> void:
	var iron := toon(IRON_HULL, 0.45)
	var brass := toon(BRASS, 0.4)
	var hearth := FORGE + Vector3(-1.7, 0.0, -1.5)
	var facing := atan2(FORGE.x - hearth.x, FORGE.z - hearth.z)
	var turn := Basis(Vector3.UP, facing)
	var side := turn.x
	var back := hearth - turn.z * 0.25 + Vector3.UP * 1.05
	rod(back - side * 1.25, back + side * 1.25, 1.05, 1.05, iron)
	for end: float in [-1.25, -0.45, 0.45, 1.25]:
		rod(back + side * (end - 0.09), back + side * (end + 0.09), 1.16, 1.16, brass)
	box(Vector3(1.0, 0.85, 0.3), hearth + turn * Vector3(0.0, 0.75, 0.72), toon(PLATE, 0.45), facing)
	box(Vector3(0.66, 0.55, 0.1), hearth + turn * Vector3(0.0, 0.7, 0.9), shine(Color(1.0, 0.4, 0.06), 2.0), facing)
	_flame(hearth + turn * Vector3(0.0, 0.55, 1.0), 0.22, 0.6)
	rod(back + Vector3.UP * 0.8, back + Vector3.UP * 2.3, 0.3, 0.22, iron)
	motes(back + Vector3.UP * 2.5, Vector3(0.3, 0.2, 0.3), 16, Color(1.0, 0.55, 0.2), 1.3, 0.09)
	lamp(hearth + turn * Vector3(0.0, 1.5, 1.6), Color(1.0, 0.48, 0.16), 1.9, 7.5)
	glow(hearth + turn * Vector3(0.0, 0.0, 1.4), 4.5, Color(1.0, 0.42, 0.08), 0.85)
	block(Vector3(2.3, 4.0, 2.3), hearth + Vector3.UP * 2.0)

	var anvil := FORGE + Vector3(0.1, 0.0, -0.1)
	post(8, 0.55, 0.42, 0.55, anvil, brass)
	box(Vector3(0.6, 0.14, 0.36), anvil + Vector3.UP * 0.62, iron, facing)
	box(Vector3(0.28, 0.24, 0.24), anvil + Vector3.UP * 0.8, iron, facing)
	box(Vector3(0.9, 0.22, 0.4), anvil + Vector3.UP * 1.02, iron, facing)
	rod(anvil + turn * Vector3(0.42, 1.03, 0.0), anvil + turn * Vector3(0.95, 1.06, 0.0), 0.13, 0.02, iron)
	box(Vector3(0.34, 0.07, 0.09), anvil + Vector3.UP * 1.17, shine(Color(1.0, 0.5, 0.12), 1.4), facing + 0.5)
	block(Vector3(1.0, 4.0, 0.9), anvil + Vector3.UP * 2.0, facing)

	kit("dungeon/barrel_large", FORGE + Vector3(-3.0, 0.0, 0.6), 0.6, 0.3)
	box(Vector3(0.95, 0.05, 0.95), FORGE + Vector3(-3.0, 1.18, 0.6), shine(Color(0.7, 0.3, 0.1), 0.45), 0.3)
	var rack := FORGE + Vector3(1.6, 0.0, -2.9)
	for end: float in [-1.0, 1.0]:
		rod(rack + Vector3(end * 1.55, 0.0, 0.0), rack + Vector3(end * 1.55, 1.6, 0.0), 0.12, 0.1, iron)
	rod(rack + Vector3(-1.65, 1.15, 0.0), rack + Vector3(1.65, 1.15, 0.0), 0.08, 0.08, brass)
	for i in WEAPONS.size():
		_weapon(WEAPONS[i], rack + Vector3(-1.2 + i * 0.6, 0.15, 0.15), 1.45)
	block(Vector3(3.4, 4.0, 0.5), rack + Vector3.UP * 2.0)
	block(Vector3(1.2, 4.0, 1.2), FORGE + Vector3(-3.0, 2.0, 0.6))


## The fox's pitch: a counter of crates under a sheet of hull propped on two piston rods.
func _shop() -> void:
	var iron := toon(IRON_HULL, 0.4)
	var brass := toon(BRASS, 0.4)
	kit("dungeon/box_large", SHOP + Vector3(-1.0, 0.0, 0.0), 0.7, 0.12)
	kit("dungeon/box_large", SHOP + Vector3(1.0, 0.0, 0.05), 0.7, -0.1)
	box(Vector3(3.2, 0.12, 1.2), SHOP + Vector3(0.0, 1.12, 0.0), toon(PLATE, 0.4))
	box(Vector3(3.24, 0.1, 0.08), SHOP + Vector3(0.0, 1.1, 0.62), brass)
	kit("dungeon/bottle_A_brown", SHOP + Vector3(-1.1, 1.18, 0.1), 0.65, 0.0)
	kit("dungeon/bottle_B_green", SHOP + Vector3(-0.7, 1.18, -0.15), 0.6, 1.0)
	kit("dungeon/candle_triple", SHOP + Vector3(1.25, 1.18, 0.0), 0.7, 0.0)
	kit("dungeon/plate_food_A", SHOP + Vector3(0.35, 1.18, 0.1), 0.45, 0.0)
	block(Vector3(3.3, 4.0, 1.2), SHOP + Vector3.UP * 2.0)

	var keeper := KEEPER.instantiate() as Node3D
	keeper.set_script(KEEPER_SCRIPT)
	var size := _bounds(keeper)
	var factor := 2.1 / maxf(size.size.y, 0.01)
	keeper.transform = Transform3D(Basis().scaled(Vector3.ONE * factor), SHOP + Vector3(0.0, -size.position.y * factor, -1.1))
	add_child(keeper)

	for x: float in [-1.85, 1.85]:
		rod(SHOP + Vector3(x, 0.0, 0.6), SHOP + Vector3(x, 1.5, 0.58), 0.14, 0.14, iron)
		rod(SHOP + Vector3(x, 1.5, 0.58), SHOP + Vector3(x, 2.6, 0.55), 0.08, 0.08, brass)
		rod(SHOP + Vector3(x, 0.0, -1.9), SHOP + Vector3(x, 3.2, -1.9), 0.14, 0.12, iron)
		kit("halloween/lantern_hanging", SHOP + Vector3(x, 2.5, 0.75), 0.8, 0.0)
		add(prism(6, 0.09, 0.09, 0.18), shine(AMBER, 1.8), Transform3D(Basis(), SHOP + Vector3(x, 1.63, 0.75)))
	var slope := Basis(Vector3.RIGHT, atan2(0.6, 2.45))
	var sheet := BoxMesh.new()
	sheet.size = Vector3(4.1, 0.14, 2.65)
	add(sheet, toon(RUST, 0.3), Transform3D(slope, SHOP + Vector3(0.0, 2.95, -0.68)))
	for i in 4:
		var strip := BoxMesh.new()
		strip.size = Vector3(0.16, 0.08, 2.68)
		add(strip, brass, Transform3D(slope, SHOP + Vector3(-1.8 + i * 1.2, 3.05, -0.68)))
	for i in 7:
		box(Vector3(0.5, 0.42, 0.05), SHOP + Vector3(-1.56 + i * 0.52, 2.4, 0.66), toon(CLOTH.darkened(0.25 * (i % 2)), 0.2))
	kit("dungeon/chest", SHOP + Vector3(2.5, 0.0, -1.0), 0.75, -0.5)
	kit("dungeon/barrel_small_stack", SHOP + Vector3(-2.6, 0.0, -1.1), 0.75, 0.4)
	lamp(SHOP + Vector3(0.0, 2.0, 0.9), Color(1.0, 0.7, 0.36), 1.3, 6.0)
	glow(SHOP + Vector3(0.0, 0.0, 1.0), 4.5, AMBER, 0.55)


## Where they slept: plates of hull propped into lean-tos, the bedrolls still under them.
func _quarters() -> void:
	for spot: Array in [[Vector3(-43.0, 0.0, 13.5), 0.5], [Vector3(-36.5, 0.0, 16.0), -0.2], [Vector3(-30.0, 0.0, 13.0), -0.7]]:
		var at: Vector3 = spot[0]
		var turn := Basis(Vector3.UP, spot[1])
		var sheet := BoxMesh.new()
		sheet.size = Vector3(2.6, 0.14, 3.0)
		add(sheet, toon(IRON_HULL, 0.4), Transform3D(turn * Basis(Vector3.RIGHT, -0.75), at + turn * Vector3(0.0, 1.05, 0.0)))
		for x: float in [-1.15, 1.15]:
			rod(at + turn * Vector3(x, 0.0, -0.9), at + turn * Vector3(x, 1.9, -0.9), 0.11, 0.09, toon(RUST, 0.3))
			rod(at + turn * Vector3(x, 0.15, 1.1), at + turn * Vector3(x, 1.95, -0.95), 0.07, 0.07, toon(BRASS, 0.4))
		kit("dungeon/bed_floor", at + turn * Vector3(0.0, 0.0, 0.1), 0.6, float(spot[1]))
		block(Vector3(2.2, 4.0, 2.2), at + Vector3.UP * 2.0)
	kit("dungeon/table_long_broken", Vector3(-30.5, 0.0, 5.0), 0.7, 0.2)
	for spot: Vector3 in [Vector3(-35.0, 0.0, 8.2), Vector3(-31.2, 0.0, 9.2), Vector3(-29.0, 0.0, 4.6)]:
		kit("dungeon/stool", spot, 0.9, rng.randf() * TAU)
	block(Vector3(1.6, 4.0, 1.6), Vector3(-30.5, 2.0, 5.0))


## What they stripped off the engine and could not carry: gears, pipe, crates and racks of arms.
func _stores() -> void:
	kit("dungeon/crates_stacked", Vector3(-28.0, 0.0, -14.0), 0.8, 0.3)
	kit("dungeon/keg", Vector3(-30.4, 0.0, -15.4), 0.65, 1.1)
	kit("dungeon/barrel_large", Vector3(-26.0, 0.0, -16.4), 0.6, 0.0)
	kit("dungeon/box_small", Vector3(-25.6, 0.0, -13.4), 0.8, 0.5)
	kit("hexagon/weaponrack", Vector3(-27.0, 0.0, -8.0), 5.0, PI / 2.0)
	kit("hexagon/weaponrack", Vector3(-27.0, 0.0, 8.0), 5.0, PI / 2.0 + 0.2)
	kit("dungeon/trunk_large_B", Vector3(-47.0, 0.0, 10.0), 0.9, 1.3)
	kit("dungeon/crates_stacked", Vector3(-49.0, 0.0, -0.8), 0.75, 1.2)
	for gear: Array in [[Vector3(-25.5, 0.2, 13.4), 1.1], [Vector3(-24.9, 0.45, 14.3), 0.75], [Vector3(-31.8, 0.2, -8.6), 0.9]]:
		var at: Vector3 = gear[0]
		var radius: float = gear[1]
		for i in 10:
			var a := Vector2.from_angle(TAU * i / 10.0)
			var b := Vector2.from_angle(TAU * (i + 1) / 10.0)
			rod(at + Vector3(a.x, 0.0, a.y) * radius, at + Vector3(b.x, 0.0, b.y) * radius, 0.15, 0.15, toon(RUST, 0.3))
			rod(at + Vector3(a.x, 0.0, a.y) * radius, at + Vector3(a.x, 0.0, a.y) * radius * 1.3, 0.13, 0.07, toon(RUST, 0.3))
			if i % 2 == 0:
				rod(at, at + Vector3(a.x, 0.0, a.y) * radius, 0.08, 0.06, toon(IRON_HULL, 0.4))
		rod(at + Vector3.DOWN * 0.2, at + Vector3.UP * 0.25, radius * 0.25, radius * 0.25, toon(BRASS, 0.4))
	for i in 3:
		rod(Vector3(-26.6, 0.25 + i * 0.02, 15.4 + i * 0.55), Vector3(-23.9, 0.25, 15.9 + i * 0.55), 0.25, 0.25,
				toon(IRON_HULL if i % 2 == 0 else RUST, 0.4))
	for spot: Vector3 in [Vector3(-28.0, 0.0, -14.0), Vector3(-26.0, 0.0, -16.4), Vector3(-49.0, 0.0, -0.8)]:
		block(Vector3(2.0, 4.0, 2.0), spot + Vector3.UP * 2.0)
