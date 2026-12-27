class_name FortressDamageFx
extends Node3D
## The fortress shows how little of it is left: cracks and soot on the wall (fortress_wear.gdshaderinc),
## fallen blocks at its foot, smoke, then fire on the wall and in the quarter behind it, a gate that
## gives way (GateDoors) and the fieldworks before it (OuterDefences). It follows the Fortress HP both ways, so a repair puts fires out. Drawn only:
## nothing here collides or has HP.
## It stands where the fortress model does, beside it: the OcclusionManager fades the model, not this.

const GROUP := &"fortress_damage_fx"
const DITHER_SHADER := preload("res://art/shaders/toon_dither.gdshader")
const CRACKLE := preload("res://audio/sfx/skills/firebomb.ogg")
const WEAR_PARAM := &"fortress_wear"

## HP share at or under which stages 1, 2 and 3 start. Stage 4 is the fortress destroyed.
const STAGE_RATIOS: Array[float] = [0.75, 0.5, 0.25]
const FALLEN := 4
const IRON_SHARD := Color(0.24, 0.2, 0.2)
## No stage reaches it: see raze().
const RAZED := 99
## HP share a repair has to climb above a threshold before that stage is left.
const RECOVERY := 0.03
## fortress_wear of each stage.
const WEAR: Array[float] = [0.0, 0.35, 0.65, 0.95, 1.0]
const WEAR_PER_SECOND := 0.5
## Fallen blocks at the wall foot added by stages 1, 2 and 3.
const BLOCKS: Array[int] = [12, 20, 30]
const CRACKLE_DB: Array[float] = [-80.0, -80.0, -16.0, -11.0, -9.0]
const STONE_FALL_SECONDS := 2.8
## The share of the particle limit the fires and smoke take when every spot burns, and the least
## they thin down to. The rest is the fight's.
const FIRE_SHARE := 0.2
const MIN_DENSITY := 0.2

## Colours of the flames, the smoke and the dust of falling stone, along each one's life.
const FLAME_COLORS: Array[Color] = [Color(1.0, 0.9, 0.45), Color(1.0, 0.52, 0.1),
		Color(0.72, 0.17, 0.05, 0.85), Color(0.2, 0.06, 0.03, 0.0)]
const SMOKE_COLORS: Array[Color] = [Color(0.2, 0.17, 0.15, 0.0), Color(0.2, 0.18, 0.17, 0.72),
		Color(0.36, 0.34, 0.33, 0.0)]
const DUST_COLORS: Array[Color] = [Color(0.62, 0.55, 0.45, 0.6), Color(0.62, 0.55, 0.45, 0.0)]

## Spots in the fortress model's space, +X toward the enemy: from which stage, where, how big.
## Tower pads are left clear.
const SMOKE_SPOTS := [
	[1, Vector3(-1.5, 3.9, -12.0), 0.8],
	[1, Vector3(-1.5, 3.9, 14.0), 0.7],
]
const FIRE_SPOTS := [
	[2, Vector3(-1.2, 3.9, -14.0), 1.0],
	[2, Vector3(0.6, 5.6, 1.6), 0.9],
	[2, Vector3(1.2, 0.1, 15.0), 0.8],
	[3, Vector3(-1.2, 3.9, 13.8), 1.3],
	[3, Vector3(-1.2, 3.9, -7.0), 1.0],
	[3, Vector3(-1.8, 6.6, -17.6), 1.3],
	[3, Vector3(1.3, 0.1, -5.6), 0.9],
	[3, Vector3(-2.0, 8.0, 0.0), 1.5],
	# Along the palisade.
	[2, Vector3(2.4, 0.1, -11.8), 0.9],
	[2, Vector3(2.4, 0.1, 15.4), 0.9],
	[3, Vector3(2.4, 0.1, 10.0), 0.8],
	[3, Vector3(2.4, 0.1, -17.3), 0.8],
]
## Spots of the quarter behind the gate that the invaders set alight, in the model's space.
const RAZE_SPOTS: Array[Vector3] = [
	Vector3(-6.0, 0.9, -2.6),
	Vector3(-6.0, 0.9, 2.6),
	Vector3(-15.5, 1.6, -4.1),
	Vector3(-11.0, 0.1, 6.0),
	Vector3(-13.0, 0.1, -7.5),
	Vector3(-19.0, 0.1, 3.0),
]
const RAZE_EVERY := 0.3
## Houses of the quarter that burn from stage 3.
const BURNING_HOUSES: Array[String] = [
	"Buildings/NorthGateKeeper",
	"Buildings/SouthGateKeeper",
	"NorthWard/NorthWardHall",
	"NorthWard/HighGardenHouse",
	"SouthWard/SouthWardHall",
	"SouthWard/LowerKiosk",
]

var stage := 0
## Where this fortress smokes and burns, and how far out from the wall its blocks fall. A level
## whose wall is shaped differently sets its own before setup().
var smoke_spots: Array = SMOKE_SPOTS
var fire_spots: Array = FIRE_SPOTS
var block_reach := Vector2(0.5, 2.2)
## A wall of logs, not masonry: it sheds planks and splinters, splits along the grain and gives way
## with the sound of timber. Set before setup().
var timber := false
## A wall of iron plate: it sheds bent sheets and its gate bursts into shards. Set before setup().
var metal := false
## Whether the timber fieldworks stand at the wall's foot. Set before setup().
var fieldworks := true
## What the shaders are showing now, on its way to WEAR[stage].
var wear := 0.0
## Null on a model without the gate.
var gate: GateDoors
var defences: OuterDefences

## Each: {emitter, from}. From RAZED, only raze() lights it.
var _emitters: Array[Dictionary] = []
var _blocks: Array[MultiMeshInstance3D] = []
var _stones: CPUParticles3D
var _dust: CPUParticles3D
var _crackle: AudioStreamPlayer
var _breached := false
var _stone_left := STONE_FALL_SECONDS
## Share of the particles the Graphics tab's limit leaves, and the limit it was worked out for.
var _density := 1.0
var _limit_seen := -1
## Radius -> the puff every emitter of that size shares.
var _puffs: Dictionary = {}


## model: the fortress model, already set up by its FortressOccluder. quarter: the houses behind it.
func setup(model: Node3D, quarter: Node3D = null) -> void:
	transform = model.transform
	_show_wear_on(model)
	gate = GateDoors.find(model)
	if gate != null:
		gate.merge.call_deferred()
	if fieldworks:
		defences = OuterDefences.new()
		add_child(defences)
		defences.build()
	for spot: Array in smoke_spots:
		_add_smoke(spot[0], spot[1], spot[2])
	for spot: Array in fire_spots:
		_add_flames(spot[0], spot[1], spot[2])
		_add_smoke(spot[0], spot[1] + Vector3.UP * 0.5, spot[2])
	if quarter != null:
		for path in BURNING_HOUSES:
			var house := quarter.get_node_or_null(path) as Node3D
			if house == null:
				push_warning("FortressDamageFx: no house %s" % path)
				continue
			var at := _roof_of(house)
			_add_flames(3, at, 1.6)
			_add_smoke(3, at + Vector3.UP * 0.6, 1.6)
	for at in RAZE_SPOTS:
		_add_flames(RAZED, at, 1.2)
		_add_smoke(RAZED, at + Vector3.UP * 0.5, 1.2)
	_add_blocks()
	_stones = _burst_emitter(chip_mesh(), 14, 0.85)
	_stones.gravity = Vector3(0.0, -9.8, 0.0)
	_stones.direction = Vector3(1.0, 0.2, 0.0)
	_stones.initial_velocity_min = 0.4
	_stones.initial_velocity_max = 1.8
	_dust = _burst_emitter(_puff_mesh(0.35), 14, 1.2)
	_dust.gravity = Vector3(0.0, 0.3, 0.0)
	_dust.direction = Vector3(1.0, 0.6, 0.0)
	_dust.initial_velocity_min = 0.6
	_dust.initial_velocity_max = 2.2
	_dust.scale_amount_min = 0.8
	_dust.scale_amount_max = 1.8
	_dust.color_ramp = _ramp([0.0, 1.0], DUST_COLORS)
	var stream := CRACKLE.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	_crackle = AudioStreamPlayer.new()
	_crackle.stream = stream
	_crackle.bus = &"SFX"
	add_child(_crackle)
	_apply_density()


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(ParticleBudget.GROUP)
	RenderingServer.global_shader_parameter_set(WEAR_PARAM, wear)
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(WEAR_PARAM, 0.0)


func _notification(what: int) -> void:
	# Hidden with the arena while the Hazard room is in use.
	if what == NOTIFICATION_VISIBILITY_CHANGED and _crackle != null:
		_crackle.stream_paused = not is_visible_in_tree()


func _process(delta: float) -> void:
	if ParticleBudget.limit != _limit_seen:
		_apply_density()
	var target := WEAR[stage]
	if not is_equal_approx(wear, target):
		wear = move_toward(wear, target, WEAR_PER_SECOND * delta)
		RenderingServer.global_shader_parameter_set(WEAR_PARAM, wear)
	if stage != 3 or not is_visible_in_tree():
		return
	_stone_left -= delta
	if _stone_left <= 0.0:
		_stone_left = STONE_FALL_SECONDS
		_drop_stones()


## The stage for an HP share, leaving the current one only once a repair is clear of its threshold.
static func stage_for(ratio: float, current: int) -> int:
	if ratio <= 0.0:
		return FALLEN
	var next := 0
	for i in STAGE_RATIOS.size():
		var edge := STAGE_RATIOS[i] + (RECOVERY if current >= i + 1 else 0.0)
		if ratio <= edge:
			next = i + 1
	return next


## The gate gives way: the last stage, whatever HP an abandoned run left, and no repair from here.
func breach() -> void:
	_breached = true
	_set_stage(FALLEN)


## The invaders reach the quarter: it catches spot by spot.
func raze() -> void:
	var spots := _emitters.filter(func(entry: Dictionary) -> bool: return int(entry["from"]) == RAZED)
	var catching := create_tween().set_ignore_time_scale(true)
	# Flames and smoke of a spot sit next to each other in the list.
	for i in range(0, spots.size(), 2):
		for entry: Dictionary in spots.slice(i, i + 2):
			catching.tween_callback((entry["emitter"] as CPUParticles3D).set_emitting.bind(true))
		catching.tween_interval(RAZE_EVERY)


## Thins every emitter to what the particle limit leaves for the fires, so a low limit keeps its
## room for the fight and a change of the limit during a run is followed.
func _apply_density() -> void:
	_limit_seen = ParticleBudget.limit
	var burning := 0
	for entry in _emitters:
		if int(entry["from"]) < RAZED:
			burning += int((entry["emitter"] as CPUParticles3D).get_meta(&"base"))
	_density = clampf(float(ParticleBudget.limit) * FIRE_SHARE / maxf(1.0, float(burning)), MIN_DENSITY, 1.0)
	var all: Array[CPUParticles3D] = [_stones, _dust]
	for entry in _emitters:
		all.append(entry["emitter"])
	for emitter in all:
		if emitter != null:
			emitter.amount = maxi(1, roundi(int(emitter.get_meta(&"base")) * _density))


func active_particles() -> int:
	var total := 0
	for entry in _emitters:
		var emitter := entry["emitter"] as CPUParticles3D
		if emitter.emitting:
			total += emitter.amount
	for burst: CPUParticles3D in [_stones, _dust]:
		if burst != null and burst.emitting:
			total += burst.amount
	if defences != null:
		total += defences.active_particles()
	return total


func _on_fortress_hp_changed(hp: int, max_hp: int, _delta: int) -> void:
	if max_hp > 0 and not _breached:
		_set_stage(stage_for(float(hp) / float(max_hp), stage))


func _set_stage(next: int) -> void:
	if next == stage:
		return
	var worse := next > stage
	stage = next
	_light()
	if not worse:
		return
	_drop_stones()
	_sound(&"fortress_heavy_hit")
	# The breach has its own film and sounds.
	if stage == FALLEN:
		return
	if stage >= 2:
		_sound(&"table_collapse" if timber else &"wall_crumble")


func _sound(id: StringName) -> void:
	EventBus.sfx_requested.emit(id, Vector3.ZERO, -1)


## Shows what the current stage has.
func _light() -> void:
	for entry in _emitters:
		(entry["emitter"] as CPUParticles3D).emitting = stage >= int(entry["from"])
	if gate != null:
		gate.set_damage(stage)
	if defences != null:
		defences.set_damage(stage)
	for i in _blocks.size():
		_blocks[i].visible = stage >= i + 1
	_crackle.volume_db = CRACKLE_DB[stage]
	if stage < 2:
		_crackle.stop()
	elif not _crackle.playing and is_inside_tree():
		_crackle.play()
		_crackle.stream_paused = not is_visible_in_tree()


func _drop_stones() -> void:
	if _breached or not is_inside_tree() or GameState.get_setting(&"reduced_motion", false) == true:
		return
	# Off the face of a curtain wall, either side of the gate.
	var z := randf_range(6.0, 16.0) * (1.0 if randf() < 0.5 else -1.0)
	_stones.position = Vector3(0.5, 3.6, z)
	_stones.restart()
	_dust.position = Vector3(0.6, 3.0, z)
	_dust.restart()


## What flies off the wall when it is struck or breaks.
func chip_mesh() -> BoxMesh:
	if metal:
		return FortressFxParts.block(Vector3(0.36, 0.05, 0.26), IRON_SHARD)
	if timber:
		return FortressFxParts.block(Vector3(0.5, 0.07, 0.1), FortressFxParts.GATE_TIMBER)
	return FortressFxParts.block(Vector3(0.34, 0.24, 0.3))


## Flags private copies of the model's dither materials, which other models may share the sources of.
## The masonry carries the flag in its own material.
func _show_wear_on(model: Node3D) -> void:
	var copies: Dictionary = {}
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		if geo.material_override != null:
			geo.material_override = _worn(geo.material_override, copies)
			continue
		var mesh_instance := geo as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			var active := mesh_instance.get_active_material(surface)
			var worn := _worn(active, copies)
			if worn != active:
				mesh_instance.set_surface_override_material(surface, worn)


func _worn(material: Material, copies: Dictionary) -> Material:
	var shader_material := material as ShaderMaterial
	if shader_material == null or shader_material.get_meta(DitherFade.FADING_SHADER_META, shader_material.shader) != DITHER_SHADER:
		return material
	if not copies.has(material):
		var copy := shader_material.duplicate() as ShaderMaterial
		copy.set_shader_parameter(&"shows_wear", true)
		copy.set_shader_parameter(&"wear_wood", timber)
		copies[material] = copy
	return copies[material]


## A point just under the top of a house, in this node's space.
func _roof_of(house: Node3D) -> Vector3:
	var box := AABB(house.global_position, Vector3.ZERO)
	for node in house.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		box = box.merge(mesh_instance.global_transform * mesh_instance.get_aabb())
	var center := box.get_center()
	return global_transform.affine_inverse() * Vector3(center.x, box.position.y + box.size.y * 0.72, center.z)


func _add_flames(from: int, at: Vector3, size: float) -> void:
	var flames := _emitter(at, 12, 0.8)
	flames.mesh = _puff_mesh(0.3)
	flames.local_coords = true
	flames.emission_sphere_radius = 0.45 * size
	flames.spread = 12.0
	flames.initial_velocity_min = 0.8 * size
	flames.initial_velocity_max = 1.7 * size
	flames.gravity = Vector3(0.0, 1.4, 0.0)
	flames.scale_amount_min = 0.8 * size
	flames.scale_amount_max = 1.5 * size
	flames.scale_amount_curve = _curve(Vector2(0.0, 0.7), Vector2(0.3, 1.0), Vector2(1.0, 0.1))
	flames.color_ramp = _ramp([0.0, 0.35, 0.7, 1.0], FLAME_COLORS)
	_emitters.append({"emitter": flames, "from": from})


func _add_smoke(from: int, at: Vector3, size: float) -> void:
	var smoke := _emitter(at, 9, 3.4)
	smoke.mesh = _puff_mesh(0.45)
	smoke.local_coords = false
	smoke.emission_sphere_radius = 0.3 * size
	smoke.spread = 10.0
	smoke.initial_velocity_min = 0.9
	smoke.initial_velocity_max = 1.5
	smoke.gravity = Vector3(0.3, 0.2, 0.15)
	smoke.scale_amount_min = 0.8 * size
	smoke.scale_amount_max = 1.4 * size
	smoke.scale_amount_curve = _curve(Vector2(0.0, 0.4), Vector2(0.4, 1.0), Vector2(1.0, 1.7))
	smoke.color_ramp = _ramp([0.0, 0.2, 1.0], SMOKE_COLORS)
	_emitters.append({"emitter": smoke, "from": from})


func _emitter(at: Vector3, amount: int, lifetime: float) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.emitting = false
	emitter.position = at
	emitter.amount = amount
	# What _apply_density() scales.
	emitter.set_meta(&"base", amount)
	emitter.lifetime = lifetime
	emitter.randomness = 0.5
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.direction = Vector3.UP
	add_child(emitter)
	return emitter


func _burst_emitter(mesh: Mesh, amount: int, lifetime: float) -> CPUParticles3D:
	var burst := _emitter(Vector3.ZERO, amount, lifetime)
	burst.mesh = mesh
	burst.one_shot = true
	burst.explosiveness = 0.85
	burst.local_coords = false
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	burst.emission_box_extents = Vector3(0.2, 0.3, 1.1)
	burst.spread = 30.0
	return burst


## One MultiMesh per stage, the same blocks in the same places every run.
func _add_blocks() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 20260
	var mesh := FortressFxParts.block(Vector3(1.1, 0.12, 0.17), FortressFxParts.GATE_TIMBER) if timber \
			else FortressFxParts.block(Vector3(0.6, 0.32, 0.4))
	if metal:
		mesh = FortressFxParts.block(Vector3(0.75, 0.07, 0.55), IRON_SHARD)
	# Planks and plates lie nearly flat; lumps of stone come to rest any way up.
	var tilt := 0.18 if timber or metal else 0.5
	for count in BLOCKS:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = count
		for i in count:
			# Along both curtain walls, clear of the gate.
			var z := random.randf_range(2.8, 18.0) * (1.0 if i % 2 == 0 else -1.0)
			var basis := Basis.from_euler(Vector3(random.randf_range(-tilt, tilt), random.randf_range(0.0, TAU),
					random.randf_range(-tilt, tilt))).scaled(Vector3.ONE * random.randf_range(0.5, 1.25))
			multi.set_instance_transform(i, Transform3D(basis,
					Vector3(random.randf_range(block_reach.x, block_reach.y), random.randf_range(0.05, 0.2), z)))
		var blocks := MultiMeshInstance3D.new()
		blocks.multimesh = multi
		blocks.visible = false
		add_child(blocks)
		_blocks.append(blocks)


## A faceted ball, coloured by the particle, as in the tower's destroy burst.
func _puff_mesh(radius: float) -> SphereMesh:
	if _puffs.has(radius):
		return _puffs[radius]
	var mesh := FortressFxParts.puff(radius, Color.WHITE, true)
	_puffs[radius] = mesh
	return mesh


func _curve(start: Vector2, middle: Vector2, end: Vector2) -> Curve:
	var curve := Curve.new()
	curve.max_value = 2.0
	for point in [start, middle, end]:
		curve.add_point(point)
	return curve


func _ramp(offsets: Array, colors: Array) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	gradient.colors = PackedColorArray(colors)
	return gradient
