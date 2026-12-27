@tool
extends "res://levels/cave/cave_kit.gd"
## The Fortress underground, thrown together from what came down the rope: a wall of dwarf rubble and
## sharpened logs across the whole width of the rock, one gateway, four tower platforms (the only
## places a tower goes), and behind it the field forge, the fox's pitch and the lift to the surface.
## The wall and its points sit where the arena has them, so the same play fits.

const FLAME := preload("res://levels/cave/cave_flame.gdshader")
const SHAFT := preload("res://levels/cave/cave_shaft.gdshader")
const ROPE_SHADER := preload("res://levels/cave/cave_rope.gdshader")
const VaultScript := preload("res://levels/cave/cave_vault.gd")
const OCCLUDER := "res://levels/cave/cave_occluder.gd"
const KEEPER := preload("res://contents/assets/characters/shopkeeper/shopkeeper.glb")
const KEEPER_SCRIPT := preload("res://levels/menu_room/shopkeeper.gd")
const WEAPONS: Array[String] = ["weapon_frost", "weapon_burn", "weapon_chain", "weapon_rampage", "weapon_swift"]

## The wall slots, W1 to W4, as on the arena's fortress.
const SLOTS: Array[Vector3] = [Vector3(-21.1, 3.89, -9.35), Vector3(-21.1, 6.16, -4.62),
		Vector3(-21.1, 6.16, 4.62), Vector3(-21.1, 3.89, 9.35)]
## Town points, as on the arena.
const SHOP_POINT := Vector3(-39.1, 0.0, -8.4)
const SMITHY_POINT := Vector3(-42.8, 0.0, -5.55)
const REVIVE_POINT := Vector3(-35.4, 0.0, -0.15)

## The line of sharpened logs, the wall's face toward the field.
const WALL_X := -18.2
const WALL_END := 24.5
## The wall's meshes are joined in pieces this long, so the fade's sight test stays close to them.
const WALL_CELL := 12.0
const GATE_HALF := 1.95
## The frame the damage effects and the defeat film work in: +X out toward the enemy.
const MODEL_X := -18.2
const FORGE := Vector3(-45.6, 0.0, -6.0)
const SHOP := Vector3(-39.1, 0.0, -11.2)
const LIFT := Vector3(-48.0, 0.0, 4.5)
## Where the shopkeeper stands: beside the pitch, out from under its tarp.
const KEEPER_AT := Vector3(-35.2, 0.0, -9.2)
const SACK := Color(0.52, 0.42, 0.28)
const RUBBLE := Color(0.27, 0.325, 0.4)
## Stretches of the palisade that come down as the Fortress loses HP: {middle z: damage stage}. All
## are clear of the gate and the platforms. Drawn only: the wall's colliders stay whole.
const BREAKS: Dictionary[float, int] = {-13.0: 1, 14.0: 1, -18.5: 2, 19.0: 2, 22.3: 3, -22.3: 3}
const BREAK_HALF := 1.4

## False in the game, where the shopkeeper is one of CaveFolk and can be talked to.
var with_keeper := true
## The gate's doors, laid out as GateDoors finds them; the level moves it beside the wall.
var fortress_model: Node3D
## {whole, broken, stage} of each stretch of BREAKS.
var _breaks: Array[Dictionary] = []
var _shown_stage := 0


func build() -> void:
	rng.seed = 911
	var first := get_child_count()
	_wall()
	for i in slots().size():
		_platform(slots()[i], "W%d" % (i + 1))
	_gateway()
	_doors()
	_command_deck()
	_break_stretches()
	_join_the_wall(first)
	_lift()
	var before := get_child_count()
	_forge()
	one_building(before, "SmithyStall")
	before = get_child_count()
	_shop()
	one_building(before, "ShopStall")
	_revive()
	_quarters()
	_stores()
	_cook_fire(Vector3(-33.0, 0.0, 7.5))


## The wall slots another camp on the same plan may move.
func slots() -> Array[Vector3]:
	return SLOTS


## The wall, platforms, gateway and deck join the gate's model, so all of it fades as one Fortress
## when it hides a unit. The invisible colliders stay where they are.
func _join_the_wall(first: int) -> void:
	var walls := Node3D.new()
	walls.name = "Walls"
	walls.position = Vector3(-MODEL_X, 0.0, 0.0)
	for child: Node in get_children().slice(first):
		if child is CollisionObject3D:
			continue
		remove_child(child)
		walls.add_child(child)
	join(walls, WALL_CELL)
	fortress_model.add_child(walls)
	# Each stretch is shown or hidden whole, so it joins on its own.
	for entry in _breaks:
		for state: String in ["whole", "broken"]:
			var part := entry[state] as Node3D
			part.position = Vector3(-MODEL_X, 0.0, 0.0)
			join(part, WALL_CELL)
			fortress_model.add_child(part)
	# The wall is joined already, and the fortress's own merger would fix the door leaves shut.
	if fortress_model is FortressOccluder:
		(fortress_model as FortressOccluder).merge_meshes = false
	add_child(fortress_model)


## Logs over a footing of rubble, braced from behind, from one cliff edge to the other.
func _wall() -> void:
	var z := -WALL_END
	while z <= WALL_END:
		if absf(z) > GATE_HALF + 0.3 and not _behind_platform(z) and not _in_a_break(z):
			var at := Vector3(WALL_X + rng.randf_range(-0.15, 0.15), 0.0, z)
			var top := at + Vector3(rng.randf_range(0.05, 0.35), rng.randf_range(2.6, 3.5), rng.randf_range(-0.12, 0.12))
			var wood := toon(TIMBER.darkened(rng.randf_range(0.0, 0.3)), 0.2)
			var thick := rng.randf_range(0.22, 0.3)
			rod(at, top, thick, thick * 0.85, wood)
			rod(top, top + (top - at).normalized() * 0.5, thick * 0.85, 0.02, toon(Color(0.6, 0.45, 0.3)))
		z += 0.52
	var stones := toon(RUBBLE, 0.2, STONE_TEXTURE)
	z = -WALL_END + 0.5
	while z <= WALL_END:
		if absf(z) > GATE_HALF + 0.9:
			stone("Stone_mid_%03d" % rng.randi_range(1, 10), Vector3(WALL_X + 0.55, 0.0, z), rng.randf_range(1.2, 1.7),
					rng.randf_range(0.8, 1.5), stones, rng.randf() * TAU)
		z += 1.25
	for side: float in [-1.0, 1.0]:
		for height: float in [1.0, 2.2]:
			rod(Vector3(WALL_X - 0.35, height, side * GATE_HALF), Vector3(WALL_X - 0.35, height, side * WALL_END), 0.16, 0.16,
					toon(TIMBER, 0.2))
		for z_brace: float in [13.5, 17.5, 21.5]:
			rod(Vector3(WALL_X - 2.6, 0.0, side * z_brace), Vector3(WALL_X - 0.4, 2.4, side * z_brace), 0.14, 0.12,
					toon(TIMBER.darkened(0.15), 0.2))
			_sandbags(Vector3(WALL_X - 2.9, 0.0, side * (z_brace - 2.0)), PI / 2.0)
		# The wall's end hangs over the drop.
		stone("Stone_big_002", Vector3(WALL_X, -3.0, side * (WALL_END + 0.8)), 3.0, 7.0, stones, side)
		block(Vector3(5.6, 8.0, WALL_END - GATE_HALF), Vector3(-20.4, 4.0, side * (GATE_HALF + (WALL_END - GATE_HALF) * 0.5)))


## Shows the palisade as it stands at a damage stage of the Fortress (FortressDamageFx.stage).
func set_damage(stage: int) -> void:
	_shown_stage = stage
	for entry in _breaks:
		var down := stage >= int(entry["stage"])
		(entry["whole"] as Node3D).visible = not down
		(entry["broken"] as Node3D).visible = down


func _process(_delta: float) -> void:
	var damage := get_tree().get_first_node_in_group(&"fortress_damage_fx") as FortressDamageFx
	if damage != null and damage.stage != _shown_stage:
		set_damage(damage.stage)


func _in_a_break(z: float) -> bool:
	return BREAKS.keys().any(func(middle: float) -> bool: return absf(z - middle) <= BREAK_HALF)


## Each stretch of BREAKS twice: its logs standing, and snapped to stumps with the rest thrown out
## toward the field among rubble.
func _break_stretches() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5521
	var pale := toon(Color(0.6, 0.45, 0.3))
	for middle: float in BREAKS:
		var whole := Node3D.new()
		var broken := Node3D.new()
		broken.visible = false
		var z := middle - BREAK_HALF
		while z <= middle + BREAK_HALF:
			var wood := toon(TIMBER.darkened(random.randf_range(0.0, 0.3)), 0.2)
			var thick := random.randf_range(0.22, 0.3)
			var at := Vector3(WALL_X + random.randf_range(-0.15, 0.15), 0.0, z)
			var top := at + Vector3(random.randf_range(0.05, 0.35), random.randf_range(2.6, 3.5), 0.0)
			_log(whole, at, top, thick, wood)
			_log(whole, top, top + Vector3.UP * 0.5, thick * 0.85, pale, 0.02)
			# The middle of the stretch snaps lowest.
			var height := 0.25 + absf(z - middle) / BREAK_HALF * random.randf_range(0.6, 1.3)
			var stump := at + Vector3(random.randf_range(-0.1, 0.25), height, random.randf_range(-0.1, 0.1))
			_log(broken, at, stump, thick, wood)
			_log(broken, stump, stump + Vector3(random.randf_range(-0.2, 0.2), 0.3, 0.0), thick * 0.8, pale, 0.02)
			var fall := Vector3(random.randf_range(0.9, 2.8), 0.2, z + random.randf_range(-0.5, 0.5))
			var lie := Vector3(random.randf_range(0.6, 1.0), random.randf_range(0.0, 0.25),
					random.randf_range(-0.8, 0.8)).normalized() * random.randf_range(1.2, 2.2)
			_log(broken, Vector3(WALL_X, 0.0, 0.0) + fall, Vector3(WALL_X, 0.0, 0.0) + fall + lie, thick * 0.8, wood)
			z += 0.52
		# Split ends of logs driven into the ground and lying about.
		for i in 9:
			var at := Vector3(WALL_X + random.randf_range(0.4, 2.8), 0.06, middle + random.randf_range(-BREAK_HALF, BREAK_HALF))
			var lie := Vector3(random.randf_range(-1.0, 1.0), random.randf_range(0.0, 0.5),
					random.randf_range(-1.0, 1.0)).normalized() * random.randf_range(0.35, 0.8)
			_log(broken, at, at + lie, random.randf_range(0.05, 0.1), pale if i % 3 == 0 else toon(TIMBER, 0.2), 0.01)
		_breaks.append({"whole": whole, "broken": broken, "stage": BREAKS[middle]})


func _log(holder: Node3D, from: Vector3, to: Vector3, thick: float, material: Material, tip := -1.0) -> void:
	rod(from, to, thick, thick * 0.85 if tip < 0.0 else tip, material, holder)


func _behind_platform(z: float) -> bool:
	for slot in slots():
		if absf(z - slot.z) < 1.9:
			return true
	return false


## A tower platform: a rough stone foot, lashed timbers, a plank deck at the slot's height.
func _platform(slot: Vector3, id: String) -> void:
	var mark := Marker3D.new()
	mark.name = id
	mark.position = slot
	add_child(mark)
	var centre := Vector3(-20.6, 0.0, slot.z)
	var deck := slot.y - 0.1
	var wood := toon(TIMBER, 0.2)
	var stones := toon(RUBBLE.darkened(0.08), 0.2, STONE_TEXTURE)
	for i in 14:
		var around := Vector2.from_angle(TAU * i / 14.0)
		stone("Stone_mid_%03d" % rng.randi_range(1, 10), centre + Vector3(around.x * 1.7, 0.0, around.y * 1.6),
				rng.randf_range(1.3, 1.8), rng.randf_range(1.0, 1.9) + (slot.y - 3.89) * 0.5, stones, rng.randf() * TAU)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			rod(centre + Vector3(x * 2.0, 0.0, z * 1.8), centre + Vector3(x * 1.7, deck + 0.7, z * 1.6), 0.24, 0.18, wood)
	for side: float in [-1.0, 1.0]:
		rod(centre + Vector3(side * 1.95, 1.2, -1.75), centre + Vector3(side * 1.75, deck - 0.3, 1.65), 0.1, 0.1, wood)
		rod(centre + Vector3(-1.95, 1.2, side * 1.75), centre + Vector3(1.75, deck - 0.3, side * 1.65), 0.1, 0.1, wood)
	for i in 8:
		box(Vector3(0.47, 0.2, 3.4 + rng.randf_range(-0.2, 0.2)), centre + Vector3(-1.72 + i * 0.49, deck, 0.0),
				toon(TIMBER.lightened(rng.randf_range(0.0, 0.18)), 0.15))
	# A toothed parapet toward the field.
	for i in 6:
		var at := centre + Vector3(1.85, deck - 0.5, -1.5 + i * 0.6)
		var top := at + Vector3(0.1, rng.randf_range(0.6, 0.8), 0.0)
		rod(at, top, 0.17, 0.14, toon(TIMBER.darkened(0.2), 0.2))
		rod(top, top + Vector3(0.03, 0.2, 0.0), 0.14, 0.01, toon(Color(0.6, 0.45, 0.3)))


## The way through: two heavy posts, a lintel, the raised portcullis, a torn banner.
func _gateway() -> void:
	var wood := toon(TIMBER.darkened(0.1), 0.25)
	var iron := toon(IRON, 0.45)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(WALL_X, 0.0, side * (GATE_HALF + 0.35))
		rod(at, at + Vector3.UP * 5.2, 0.42, 0.34, wood)
		kit("dungeon/torch_lit", at + Vector3(0.55, 2.6, 0.0), 1.1, 0.0)
		_flame(at + Vector3(0.55, 3.25, 0.0), 0.17, 0.6)
		glow(at + Vector3(1.0, 0.0, 0.0), 4.0, AMBER, 0.55)
		kit("halloween/post_skull", Vector3(WALL_X + 2.2, 0.0, side * 3.8), 0.8, side * 0.4)
	rod(Vector3(WALL_X, 4.9, -3.4), Vector3(WALL_X, 4.9, 3.4), 0.34, 0.34, wood)
	for i in 8:
		var z := -1.75 + i * 0.5
		rod(Vector3(WALL_X - 0.2, 3.7, z), Vector3(WALL_X - 0.2, 4.9, z), 0.07, 0.07, iron)
		rod(Vector3(WALL_X - 0.2, 3.7, z), Vector3(WALL_X - 0.2, 3.45, z), 0.07, 0.01, iron)
	rod(Vector3(WALL_X - 0.2, 4.2, -2.1), Vector3(WALL_X - 0.2, 4.2, 2.1), 0.07, 0.07, iron)
	kit("dungeon/banner_patternA_brown", Vector3(WALL_X + 0.4, 4.3, 0.0), 0.8, PI / 2.0, self, Color(1.0, 0.75, 0.7))


## Two plank leaves in the gateway, hinged where GateDoors expects them.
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
			var plank := box(Vector3(0.18, 3.2 + rng.randf_range(-0.1, 0.15), 0.4), Vector3(GateDoors.LEAF_X, 1.65, z),
					toon(TIMBER.lightened(rng.randf_range(0.0, 0.14)), 0.15), 0.0, leaf)
			plank.name = "Plank%d" % (i + 1)
		for height: float in [0.7, 2.6]:
			box(Vector3(0.06, 0.16, 1.66), Vector3(GateDoors.LEAF_X + 0.12, height, side * 0.87), toon(IRON, 0.45), 0.0, leaf)


## A plank deck over the gateway, where the commander stands in commander mode.
func _command_deck() -> void:
	for i in 7:
		box(Vector3(0.5, 0.16, 5.4), Vector3(-23.0 + i * 0.52, 5.45, 0.0),
				toon(TIMBER.lightened(rng.randf_range(0.0, 0.16)), 0.15))
	for x: float in [-23.1, -19.9]:
		for side: float in [-1.0, 1.0]:
			rod(Vector3(x, 0.0, side * 2.75), Vector3(x, 5.45, side * 2.6), 0.2, 0.16, toon(TIMBER, 0.2))


func _sandbags(at: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	for row in 2:
		for i in 3 - row:
			var bag := SphereMesh.new()
			bag.radius = 0.34
			bag.height = 0.36
			bag.radial_segments = 8
			bag.rings = 3
			var offset := Vector3((i - (2 - row) * 0.5) * 0.66, 0.17 + row * 0.3, rng.randf_range(-0.06, 0.06))
			var shape := turn * Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3(1.15, 1.0, 0.8))
			add(bag, toon(SACK.darkened(rng.randf_range(0.0, 0.3)), 0.15), Transform3D(shape, at + turn * offset))


func _flame(at: Vector3, radius: float, height: float) -> void:
	var tongues: Array[Vector3] = [Vector3.ZERO, Vector3(radius * 0.5, 0.0, 0.2 * radius),
			Vector3(-radius * 0.45, 0.0, -0.3 * radius)]
	for i in tongues.size():
		var tall := height * (1.0 if i == 0 else 0.62)
		var wide := radius * (1.0 if i == 0 else 0.6)
		var material := ShaderMaterial.new()
		material.shader = FLAME
		material.set_shader_parameter(&"height", tall)
		material.set_shader_parameter(&"sway", radius * 0.3)
		add(prism(7, wide * 0.7, wide, tall * 0.3, tall * 0.7), material, Transform3D(Basis(), at + tongues[i]))


## The way home: a plank lift on four ropes up to a gantry wedged into the roof under the shaft's
## mouth, and its winch.
func _lift() -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit("dungeon/floor_wood_large_dark", LIFT + Vector3(x * 0.85, 0.12, z * 0.85), 0.42, 0.0)
			var corner := LIFT + Vector3(x * 1.55, 0.2, z * 1.55)
			post(6, 0.16, 0.13, 0.7, corner, toon(TIMBER, 0.2))
	for side: float in [-1.0, 1.0]:
		var foot := LIFT + Vector3(side * 2.5, 0.0, -0.4)
		rod(foot + Vector3(0.0, 0.0, -0.6), foot + Vector3(0.0, 1.5, 0.0), 0.14, 0.11, toon(TIMBER))
		rod(foot + Vector3(0.0, 0.0, 0.6), foot + Vector3(0.0, 1.5, 0.0), 0.14, 0.11, toon(TIMBER))
	rod(LIFT + Vector3(2.7, 1.25, -0.4), LIFT + Vector3(2.3, 1.25, -0.4), 0.45, 0.45, toon(ROPE, 0.15))
	rod(LIFT + Vector3(2.85, 1.25, -0.4), LIFT + Vector3(3.15, 1.6, -0.4), 0.05, 0.05, toon(IRON, 0.3))

	_hang_lift()

	var cone := CylinderMesh.new()
	cone.top_radius = 2.2
	cone.bottom_radius = 4.4
	cone.height = 26.0
	cone.radial_segments = 32
	cone.rings = 8
	cone.cap_top = false
	cone.cap_bottom = false
	var shaft := ShaderMaterial.new()
	shaft.shader = SHAFT
	# The shader reads heights from the mesh's foot.
	var surface := SurfaceTool.new()
	surface.append_from(cone, 0, Transform3D(Basis(), Vector3(0.0, cone.height * 0.5, 0.0)))
	add(surface.commit(), shaft, Transform3D(Basis(), LIFT))
	glow(LIFT, 7.5, Color(1.0, 0.82, 0.55), 0.5)
	lamp(LIFT + Vector3(0.0, 6.0, 1.0), Color(1.0, 0.86, 0.62), 1.6, 13.0)
	motes(LIFT + Vector3.UP * 4.0, Vector3(2.2, 3.5, 2.2), 60, Color(1.0, 0.88, 0.62), 0.25, 0.06)
	block(Vector3(4.2, 4.0, 3.6), LIFT + Vector3.UP * 2.0)


## The lift's four ropes and what they hang from: two crossed beams and a sheave just under the roof,
## braced by struts driven into the rock.
func _hang_lift() -> void:
	var roof := VaultScript.height_at(LIFT.x, LIFT.z)
	var top := roof - 1.2
	var rope := ShaderMaterial.new()
	rope.shader = ROPE_SHADER
	var timber := ShaderMaterial.new()
	timber.shader = ROPE_SHADER
	timber.set_shader_parameter(&"color", TIMBER)
	var first := get_child_count()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			rod(LIFT + Vector3(x * 1.55, 0.8, z * 1.55), LIFT + Vector3(x * 0.45, top, z * 0.45), 0.06, 0.06, rope)
	for side: float in [-1.0, 1.0]:
		rod(LIFT + Vector3(side * 0.55, top, -2.2), LIFT + Vector3(side * 0.55, top, 2.2), 0.24, 0.24, timber)
		rod(LIFT + Vector3(-2.2, top + 0.3, side * 0.55), LIFT + Vector3(2.2, top + 0.3, side * 0.55), 0.24, 0.24, timber)
		for other: float in [-1.0, 1.0]:
			rod(LIFT + Vector3(side * 1.7, top, other * 1.7), LIFT + Vector3(side * 3.0, roof + 2.0, other * 3.0), 0.2, 0.16, timber)
	rod(LIFT + Vector3(-0.3, top - 0.35, 0.0), LIFT + Vector3(0.3, top - 0.35, 0.0), 0.7, 0.7, timber)
	for part: Node in get_children().slice(first):
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A field forge: a kiln of piled stone, an anvil on a stump, and the blades waiting on a rack.
func _forge() -> void:
	var kiln := toon(Color(0.26, 0.276, 0.36), 0.2, STONE_TEXTURE)
	var iron := toon(IRON, 0.45)
	var wood := toon(TIMBER, 0.2)
	var hearth := FORGE + Vector3(-1.7, 0.0, -1.5)
	var facing := atan2(FORGE.x - hearth.x, FORGE.z - hearth.z)
	var turn := Basis(Vector3.UP, facing)
	for ring in 4:
		var count := 9 - ring
		var radius := 1.05 - ring * 0.2
		for i in count:
			var angle := TAU * (i + ring * 0.5) / count
			var offset := Vector3(sin(angle), 0.0, cos(angle)) * radius
			# The mouth stays open.
			if ring < 2 and absf(angle_difference(angle, facing)) < 0.55:
				continue
			stone("Stone_mid_%03d" % rng.randi_range(1, 10), hearth + offset + Vector3.UP * ring * 0.42,
					0.75, 0.55, kiln, rng.randf() * TAU)
	add(prism(7, 0.55, 0.55, 0.35), shine(Color(1.0, 0.4, 0.06), 1.8), Transform3D(Basis(), hearth + Vector3.UP * 0.15))
	_flame(hearth + Vector3.UP * 0.4, 0.45, 1.1)
	rod(hearth + Vector3.UP * 1.6, hearth + Vector3(0.0, 3.1, -0.1), 0.26, 0.2, iron)
	# Leather bellows on its frame.
	var bellows := hearth + turn * Vector3(1.5, 0.0, -0.1)
	post(4, 0.6, 0.28, 0.5, bellows, toon(Color(0.3, 0.16, 0.12), 0.2))
	rod(bellows + Vector3.UP * 0.25, hearth + Vector3.UP * 0.35, 0.09, 0.06, iron)
	motes(hearth + Vector3.UP * 3.2, Vector3(0.3, 0.2, 0.3), 16, Color(1.0, 0.55, 0.2), 1.3, 0.09)
	lamp(hearth + turn * Vector3(0.0, 1.5, 1.6), Color(1.0, 0.48, 0.16), 1.9, 7.5)
	glow(hearth + turn * Vector3(0.0, 0.0, 1.4), 4.5, Color(1.0, 0.42, 0.08), 0.85)
	block(Vector3(2.3, 4.0, 2.3), hearth + Vector3.UP * 2.0)

	var anvil := FORGE + Vector3(0.1, 0.0, -0.1)
	post(7, 0.46, 0.4, 0.55, anvil, wood)
	box(Vector3(0.6, 0.14, 0.36), anvil + Vector3.UP * 0.62, iron, facing)
	box(Vector3(0.28, 0.24, 0.24), anvil + Vector3.UP * 0.8, iron, facing)
	box(Vector3(0.9, 0.22, 0.4), anvil + Vector3.UP * 1.02, iron, facing)
	rod(anvil + turn * Vector3(0.42, 1.03, 0.0), anvil + turn * Vector3(0.95, 1.06, 0.0), 0.13, 0.02, iron)
	box(Vector3(0.34, 0.07, 0.09), anvil + Vector3.UP * 1.17, shine(Color(1.0, 0.5, 0.12), 1.4), facing + 0.5)
	block(Vector3(1.0, 4.0, 0.9), anvil + Vector3.UP * 2.0, facing)

	kit("dungeon/barrel_large", FORGE + Vector3(-3.0, 0.0, 0.6), 0.6, 0.3)
	box(Vector3(0.95, 0.05, 0.95), FORGE + Vector3(-3.0, 1.18, 0.6), shine(Color(0.16, 0.45, 0.7), 0.45), 0.3)
	kit("hexagon/bucket_water", FORGE + Vector3(-1.2, 0.0, 1.0), 6.0, 0.6)
	kit("hexagon/resource_stone", FORGE + Vector3(-3.6, 0.0, -2.2), 3.2, 1.2)
	var rack := FORGE + Vector3(1.6, 0.0, -2.9)
	for end: float in [-1.0, 1.0]:
		rod(rack + Vector3(end * 1.55, 0.0, 0.0), rack + Vector3(end * 1.55, 1.6, 0.0), 0.1, 0.08, wood)
	rod(rack + Vector3(-1.65, 1.15, 0.0), rack + Vector3(1.65, 1.15, 0.0), 0.07, 0.07, wood)
	for i in WEAPONS.size():
		_weapon(WEAPONS[i], rack + Vector3(-1.2 + i * 0.6, 0.15, 0.15), 1.45)
	block(Vector3(3.4, 4.0, 0.5), rack + Vector3.UP * 2.0)
	block(Vector3(1.2, 4.0, 1.2), FORGE + Vector3(-3.0, 2.0, 0.6))


## A blade standing against the rack, resized so its longest side is length metres and upright.
func _weapon(id: String, at: Vector3, length: float) -> void:
	var model := (load("res://contents/assets/weapons/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	var bounds := _bounds(model)
	var longest := bounds.get_longest_axis_index()
	var upright := Basis()
	if longest == Vector3.AXIS_X:
		upright = Basis(Vector3.FORWARD, -PI / 2.0)
	elif longest == Vector3.AXIS_Z:
		upright = Basis(Vector3.RIGHT, -PI / 2.0)
	var factor := length / maxf(bounds.get_longest_axis_size(), 0.01)
	var place := Transform3D(upright.scaled(Vector3.ONE * factor), Vector3.ZERO)
	var placed := place * bounds
	place.origin = at - Vector3(placed.get_center().x, placed.position.y, placed.get_center().z)
	model.transform = place * model.transform
	add_child(model)


## The box round a model's meshes, in the space of the model's parent.
func _bounds(model: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for mesh: MeshInstance3D in meshes:
		var local := Transform3D()
		var node: Node = mesh
		while node != model:
			local = (node as Node3D).transform * local
			node = node.get_parent()
		var part := local * mesh.get_aabb()
		result = part if first else result.merge(part)
		first = false
	return result


## The fox's pitch: a patched tarp over a counter of crates.
func _shop() -> void:
	var wood := toon(TIMBER, 0.2)
	kit("dungeon/box_large", SHOP + Vector3(-1.0, 0.0, 0.0), 0.7, 0.12)
	kit("dungeon/box_large", SHOP + Vector3(1.0, 0.0, 0.05), 0.7, -0.1)
	for i in 6:
		box(Vector3(0.52, 0.1, 1.15), SHOP + Vector3(-1.35 + i * 0.54, 1.12, 0.0),
				toon(TIMBER.lightened(rng.randf_range(0.05, 0.25))), rng.randf_range(-0.05, 0.05))
	kit("dungeon/bottle_A_brown", SHOP + Vector3(-1.1, 1.18, 0.1), 0.65, 0.0)
	kit("dungeon/bottle_B_green", SHOP + Vector3(-0.7, 1.18, -0.15), 0.6, 1.0)
	kit("dungeon/candle_triple", SHOP + Vector3(1.25, 1.18, 0.0), 0.7, 0.0)
	kit("dungeon/plate_food_A", SHOP + Vector3(0.35, 1.18, 0.1), 0.45, 0.0)
	block(Vector3(3.3, 4.0, 1.2), SHOP + Vector3.UP * 2.0)

	block(Vector3(0.9, 4.0, 0.9), KEEPER_AT + Vector3.UP * 2.0)
	if with_keeper:
		var keeper := KEEPER.instantiate() as Node3D
		keeper.set_script(KEEPER_SCRIPT)
		var size := _bounds(keeper)
		var factor := 2.1 / maxf(size.size.y, 0.01)
		keeper.transform = Transform3D(Basis().scaled(Vector3.ONE * factor),
				KEEPER_AT + Vector3(0.0, -size.position.y * factor, 0.0))
		add_child(keeper)

	# The tarp: uneven strips of sailcloth, sagging between crooked poles.
	var cloths: Array[Color] = [Color(0.13, 0.33, 0.36), Color(0.42, 0.33, 0.22), Color(0.17, 0.4, 0.42),
			Color(0.2, 0.229, 0.3), Color(0.13, 0.33, 0.36), Color(0.46, 0.37, 0.25)]
	for x: float in [-1.75, 1.75]:
		rod(SHOP + Vector3(x, 0.0, 0.6), SHOP + Vector3(x * 1.04, 2.55, 0.55), 0.09, 0.07, wood)
		rod(SHOP + Vector3(x, 0.0, -1.9), SHOP + Vector3(x * 0.98, 3.15, -1.9), 0.1, 0.07, wood)
		rod(SHOP + Vector3(x * 0.98, 3.15, -1.9), SHOP + Vector3(x * 1.9, 0.05, -2.6), 0.025, 0.025, toon(ROPE))
	for i in cloths.size():
		var x := -1.5 + i * 0.6
		var back := SHOP + Vector3(x, 3.1, -1.95)
		var front := SHOP + Vector3(x, 2.5 + rng.randf_range(-0.08, 0.06), 0.65 + rng.randf_range(-0.12, 0.2))
		var middle := back.lerp(front, 0.5) + Vector3.DOWN * (0.14 + rng.randf_range(0.0, 0.12))
		for piece: Array in [[back, middle], [middle, front]]:
			var a: Vector3 = piece[0]
			var b: Vector3 = piece[1]
			var along := (b - a).normalized()
			var shape := Basis(Vector3.RIGHT, along.cross(Vector3.RIGHT).normalized(), along)
			var strip := BoxMesh.new()
			strip.size = Vector3(0.6, 0.05, a.distance_to(b) + 0.04)
			add(strip, toon(cloths[i], 0.15), Transform3D(shape, a.lerp(b, 0.5)))
	for x: float in [-1.75, 1.75]:
		kit("halloween/lantern_hanging", SHOP + Vector3(x, 2.5, 0.75), 0.8, 0.0)
		add(prism(6, 0.09, 0.09, 0.18), shine(AMBER, 1.8), Transform3D(Basis(), SHOP + Vector3(x, 1.63, 0.75)))
	kit("dungeon/chest", SHOP + Vector3(2.5, 0.0, -1.0), 0.75, -0.5)
	kit("dungeon/barrel_small_stack", SHOP + Vector3(-2.6, 0.0, -1.1), 0.75, 0.4)
	kit("hexagon/sack", SHOP + Vector3(2.3, 0.0, 0.3), 6.0, 0.8)
	lamp(SHOP + Vector3(0.0, 2.0, 0.9), Color(1.0, 0.7, 0.36), 1.3, 6.0)
	glow(SHOP + Vector3(0.0, 0.0, 1.0), 4.5, AMBER, 0.55)


## Where the fox gets back up: a ring of stones and candles.
func _revive() -> void:
	for i in 10:
		var around := Vector2.from_angle(TAU * i / 10.0)
		stone("Stone_lit_%03d" % rng.randi_range(1, 20), REVIVE_POINT + Vector3(around.x, 0.0, around.y) * 1.5,
				0.45, 0.3, toon(RUBBLE, 0.2, STONE_TEXTURE), rng.randf() * TAU)
	for side: float in [-1.0, 1.0]:
		kit("halloween/shrine_candles", REVIVE_POINT + Vector3(-1.3, 0.0, side * 1.5), 0.8, PI / 2.0)
	glow(REVIVE_POINT, 3.2, Color(0.4, 0.9, 0.85), 0.55)


## Where they sleep: tents, bedrolls and a plank table.
func _quarters() -> void:
	kit("hexagon/tent", Vector3(-43.0, 0.0, 13.5), 5.2, 0.9)
	kit("hexagon/tent", Vector3(-36.5, 0.0, 16.0), 4.6, 2.4)
	kit("hexagon/tent", Vector3(-30.0, 0.0, 13.0), 4.8, 3.4)
	kit("dungeon/bed_floor", Vector3(-39.6, 0.0, 12.0), 0.75, -0.9)
	kit("dungeon/bed_floor", Vector3(-38.0, 0.0, 12.6), 0.75, -0.6)
	kit("dungeon/table_medium", Vector3(-30.5, 0.0, 5.0), 0.8, 0.2)
	kit("dungeon/plate_food_A", Vector3(-30.7, 0.8, 4.9), 0.5, 0.0)
	kit("dungeon/bottle_A_brown", Vector3(-30.1, 0.8, 5.3), 0.55, 0.0)
	for spot: Vector3 in [Vector3(-35.0, 0.0, 8.2), Vector3(-31.2, 0.0, 9.2), Vector3(-32.6, 0.0, 5.4), Vector3(-29.0, 0.0, 4.6)]:
		kit("dungeon/stool", spot, 0.9, rng.randf() * TAU)
	for spot: Vector3 in [Vector3(-43.0, 0.0, 13.5), Vector3(-36.5, 0.0, 16.0), Vector3(-30.0, 0.0, 13.0)]:
		block(Vector3(2.2, 4.0, 2.2), spot + Vector3.UP * 2.0)
	block(Vector3(1.6, 4.0, 1.6), Vector3(-30.5, 2.0, 5.0))


## What came down the rope: barrels, crates, timber, a barrow.
func _stores() -> void:
	kit("dungeon/crates_stacked", Vector3(-28.0, 0.0, -14.0), 0.8, 0.3)
	kit("dungeon/keg", Vector3(-30.4, 0.0, -15.4), 0.65, 1.1)
	kit("dungeon/barrel_large", Vector3(-26.0, 0.0, -16.4), 0.6, 0.0)
	kit("dungeon/barrel_small", Vector3(-31.6, 0.0, -11.6), 0.75, 0.0)
	kit("dungeon/box_small", Vector3(-25.6, 0.0, -13.4), 0.8, 0.5)
	kit("hexagon/wheelbarrow", Vector3(-27.0, 0.0, -8.0), 4.5, -0.9)
	kit("hexagon/resource_lumber", Vector3(-25.4, 0.0, 13.6), 3.0, PI / 2.0 + 0.1)
	kit("hexagon/resource_lumber", Vector3(-25.2, 0.0, 16.4), 3.0, PI / 2.0 - 0.15)
	kit("hexagon/pallet", Vector3(-26.0, 0.0, 9.5), 5.0, 0.3)
	kit("hexagon/sack", Vector3(-26.2, 0.2, 9.4), 6.0, 0.2)
	kit("hexagon/sack", Vector3(-25.7, 0.2, 9.8), 6.0, 1.7)
	kit("dungeon/trunk_large_B", Vector3(-47.0, 0.0, 10.0), 0.9, 1.3)
	kit("dungeon/crates_stacked", Vector3(-49.0, 0.0, -0.8), 0.75, 1.2)
	for spot: Vector3 in [Vector3(-28.0, 0.0, -14.0), Vector3(-26.0, 0.0, -16.4), Vector3(-49.0, 0.0, -0.8)]:
		block(Vector3(2.0, 4.0, 2.0), spot + Vector3.UP * 2.0)


func _cook_fire(at: Vector3) -> void:
	for i in 9:
		var around := Vector2.from_angle(TAU * i / 9.0)
		stone("Stone_lit_%03d" % rng.randi_range(1, 20), at + Vector3(around.x, 0.0, around.y) * 0.8,
				0.42, 0.26, toon(Color(0.28, 0.332, 0.4), 0.2, STONE_TEXTURE), rng.randf() * TAU)
	for i in 4:
		var around := Vector2.from_angle(TAU * i / 4.0 + 0.4)
		rod(at + Vector3(around.x * 0.65, 0.1, around.y * 0.65), at + Vector3(-around.x * 0.1, 0.45, -around.y * 0.1),
				0.11, 0.09, toon(TIMBER.darkened(0.3)))
	_flame(at + Vector3.UP * 0.2, 0.42, 1.3)
	# A pot slung over it.
	for side: float in [-1.0, 1.0]:
		rod(at + Vector3(side * 1.1, 0.0, 0.0), at + Vector3(side * 0.75, 1.75, 0.0), 0.07, 0.05, toon(IRON))
	rod(at + Vector3(-0.8, 1.7, 0.0), at + Vector3(0.8, 1.7, 0.0), 0.045, 0.045, toon(IRON))
	post(8, 0.24, 0.34, 0.4, at + Vector3.UP * 1.12, toon(IRON, 0.4))
	motes(at + Vector3.UP * 1.6, Vector3(0.3, 0.2, 0.3), 14, Color(1.0, 0.6, 0.25), 1.0, 0.07)
	glow(at, 5.0, AMBER, 0.65)
	lamp(at + Vector3.UP * 1.3, Color(1.0, 0.58, 0.22), 1.4, 7.0)
	block(Vector3(1.8, 4.0, 1.8), at + Vector3.UP * 2.0)
