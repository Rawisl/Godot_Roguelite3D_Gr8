class_name IceLotusFx
extends Node3D
## The trap of Ice Lotus, drawn from a live IceLotusSkill so the picture can never drift from the logic: the
## skill's place gives where the bud stands and its progress how far the lotus has grown. While the trap waits it
## is faint: a thin ring at the trigger radius and a dim bud. When an enemy steps
## on it the trap shows itself: a warning disc fills from the centre to the burst radius over the fuse, like the
## telegraph of an attack, and a small lotus (three rings of 8 ice blades, no wider than LOTUS_REACH) opens. The
## burst is the main beat (flash, camera shake, hit stop, once): the petals and the bud break into ice shards, one
## cold wave stops exactly at the burst radius and ice dust falls. Time is game time, so it holds on Pause; flicker
## 0 (Reduce flashing) keeps the shimmer still and lowers the core. A trap taken off the field before it bursts
## fades out at once. Frees itself once everything has gone.

const SKILL_ID := &"ice_lotus"
## The reach of a ring sprite is this share of half its size (see skill_sprite.gdshader).
const RING_RUN := 0.95
## Petals a layer carries.
const PETALS := 8
## The share of the fuse at which the first ring of petals starts to open, and the share of it each ring takes.
const FIRST_OPEN := 0.1
const OPEN_SHARE := 0.25

@export var bud_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_bud.tres")
@export var petal_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_petal.tres")
@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_ring.tres")
@export var warning_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_warning.tres")
@export_group("Waiting")
## How strong the bud and the two rings show while the trap waits (1 is full).
@export_range(0.0, 1.0) var armed_alpha := 0.35
## Lift of the warning disc off the ground (under the rings).
@export var warning_lift := 0.02
@export_group("Shape")
## Height and widest radius of the bud in metres.
@export var bud_height := 0.45
@export var bud_radius := 0.17
## Metres from the bud's axis where a petal starts, and its height above the ground there.
@export var petal_base := 0.08
@export var petal_lift := 0.04
## How far each layer's petals stand up from the ground once open, first layer first (steeper inside, flatter outside).
@export var petal_pitch_deg: Array[float] = [30.0, 20.0, 10.0]
## How far up a petal stands while it is still closed against the bud.
@export var petal_closed_pitch_deg := 60.0
## Half width of a petal as a share of the reach of its layer, and half its thickness in metres.
@export var petal_width_share := 0.2
@export var petal_thickness := 0.04
## Lift of the ground ring off the ground (under the 0.05 of enemy markers).
@export var ring_lift := 0.03
@export_group("Timing")
## Seconds the bud takes to rise out of the ground.
@export var rise_time := 0.15
## The overshoot of a ring of petals opening: 1 for none, 1.2 swings about a tenth past its place on the way.
@export var overshoot := 1.2
## Share of its size the bud has while the trap waits.
@export_range(0.1, 1.0) var armed_scale := 0.45
## Seconds the whole thing takes to go out when the skill is cut.
@export var cut_fade_time := 0.15
## Share of the bud's core that is left when the time has run out.
@export_range(0.0, 1.0) var core_floor := 0.3
@export_group("Sprites")
## The flash on the bud when an enemy steps on it: size in metres and seconds.
@export var bloom_flash_size := 1.4
@export var bloom_flash_life := 0.2
@export_range(0.0, 1.0) var reduced_core := 0.7
@export_group("Shatter")
## The cold wave: seconds it runs; and the flash at the bud: size in metres and seconds.
@export var wave_life := 0.35
@export var shatter_flash_size := 2.0
@export var shatter_flash_life := 0.3
## Shards: size, life, sideways speed range, upward speed and how fast they fall; bud shards are the same.
@export var shard_size := 0.2
@export var shard_life := 0.55
@export var shard_speed_min := 3.0
@export var shard_speed_max := 7.0
@export var shard_lift := 2.4
@export var shard_fall := 9.0
@export var bud_shards := 6
## Ice dust: specks, size, life, the height they start at (min, max) and how fast they fall.
@export var dust_count := 14
@export var dust_size := 0.22
@export var dust_life := 0.6
@export var dust_height_min := 1.0
@export var dust_height_max := 2.2
@export var dust_fall := 2.6

## What the lotus is doing.
enum Stage { STANDING, SHATTERED, CUT }

var _skill: IceLotusSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _origin := Vector3.ZERO
var _radius := 4.0
var _time := 0.0
var _stage := Stage.STANDING
var _stage_clock := 0.0
var _sprites: SkillSprites
var _bud: MeshInstance3D
var _petals: MultiMeshInstance3D
var _ring: MeshInstance3D
var _trigger_ring: MeshInstance3D
var _warning: MeshInstance3D
var _trigger_radius := 2.0
var _light := Color.WHITE
var _core := Color.WHITE
## The last share of the fuse drawn, kept for a trap taken away while it burned.
var _last_progress := 0.0
var _rng := RandomNumberGenerator.new()


## skill is the live IceLotusSkill; feel plays the main beat; flicker is 1, or 0 to keep the shimmer still.
func setup(skill: IceLotusSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_origin = skill.global_position
	_radius = skill.value(&"radius")
	_trigger_radius = skill.value(&"trigger_radius")
	_rng.randomize()
	bud_material = bud_material.duplicate() as ShaderMaterial
	petal_material = petal_material.duplicate() as ShaderMaterial
	ring_material = ring_material.duplicate() as ShaderMaterial
	warning_material = warning_material.duplicate() as ShaderMaterial
	_light = ring_material.get_shader_parameter(&"ring_color")
	_core = bud_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	for material: ShaderMaterial in [bud_material, petal_material, ring_material]:
		material.set_shader_parameter(&"flicker", flicker)
	bud_material.set_shader_parameter(&"gradient_m", bud_height)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_ring()
	_build_bud()
	_build_petals()
	skill.primed.connect(_on_primed)
	skill.exploded.connect(_on_exploded)
	_update()


## The two rings on the ground (the trigger radius and the burst radius) and the warning disc: flat quads wide
## enough for what their shaders draw.
func _build_ring() -> void:
	_ring = _ring_node("Ring", _radius, ring_material)
	_trigger_ring = _ring_node("TriggerRing", _trigger_radius, ring_material.duplicate() as ShaderMaterial)
	var half := _radius + 0.3
	var quad := QuadMesh.new()
	quad.size = Vector2(half * 2.0, half * 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	warning_material.set_shader_parameter(&"radius", _radius)
	_warning = _mesh_node("Warning", quad, warning_material)
	_warning.global_position = _origin + Vector3.UP * warning_lift
	_warning.visible = false


func _ring_node(node_name: String, radius: float, material: ShaderMaterial) -> MeshInstance3D:
	var half := radius + 0.3
	var quad := QuadMesh.new()
	quad.size = Vector2(half * 2.0, half * 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	material.set_shader_parameter(&"half_m", half)
	material.set_shader_parameter(&"ring_m", radius)
	var node := _mesh_node(node_name, quad, material)
	node.global_position = _origin + Vector3.UP * ring_lift
	return node


## The bud: a faceted lathe of six sides, belly low and a point on top, standing at the lotus.
func _build_bud() -> void:
	_bud = _mesh_node("Bud", _bud_mesh(), bud_material)
	_bud.global_position = _origin


## The petal: a flat gem of six corners (base, tip, a belly on each side, a ridge above and below), unit length along
## +Z so an instance's scale gives its length, half width and half thickness.
func _petal_mesh() -> ArrayMesh:
	var corners: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0),
		Vector3(-1.0, 0.0, 0.4), Vector3(1.0, 0.0, 0.4),
		Vector3(0.0, 1.0, 0.35), Vector3(0.0, -1.0, 0.35),
	]
	# Base (0), tip (1), left (2), right (3), top (4), bottom (5): eight faces round the long axis.
	var faces: Array[Vector3i] = [
		Vector3i(0, 2, 4), Vector3i(0, 4, 3), Vector3i(0, 3, 5), Vector3i(0, 5, 2),
		Vector3i(1, 4, 2), Vector3i(1, 3, 4), Vector3i(1, 5, 3), Vector3i(1, 2, 5),
	]
	return _gem(corners, faces, Vector3(0.0, 0.0, 0.4))


## The bud mesh from its profile (radius, height as shares of bud_radius and bud_height), six sides round.
func _bud_mesh() -> ArrayMesh:
	var profile: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.9, 0.1), Vector2(1.0, 0.36), Vector2(0.62, 0.72), Vector2(0.0, 1.0)]
	var sides := 6
	var rings: Array[Array] = []
	for point in profile:
		var ring: Array[Vector3] = []
		if point.x <= 0.0:
			ring.append(Vector3(0.0, point.y * bud_height, 0.0))
		else:
			for k in sides:
				var angle := TAU * float(k) / float(sides) + (PI / float(sides)) * point.y
				ring.append(Vector3(sin(angle), 0.0, cos(angle)) * point.x * bud_radius + Vector3.UP * point.y * bud_height)
		rings.append(ring)
	var corners: Array[Vector3] = []
	var faces: Array[Vector3i] = []
	var starts: Array[int] = []
	for ring in rings:
		starts.append(corners.size())
		corners.append_array(ring)
	for j in range(rings.size() - 1):
		var low: Array = rings[j]
		var high: Array = rings[j + 1]
		for k in sides:
			var k2 := (k + 1) % sides
			if low.size() == 1:
				faces.append(Vector3i(starts[j], starts[j + 1] + k2, starts[j + 1] + k))
			elif high.size() == 1:
				faces.append(Vector3i(starts[j] + k, starts[j] + k2, starts[j + 1]))
			else:
				faces.append(Vector3i(starts[j] + k, starts[j] + k2, starts[j + 1] + k))
				faces.append(Vector3i(starts[j] + k2, starts[j + 1] + k2, starts[j + 1] + k))
	return _gem(corners, faces, Vector3(0.0, bud_height * 0.4, 0.0))


## A flat-shaded mesh of the faces (indices into corners), each wound clockwise as seen from outside (away from centre).
func _gem(corners: Array[Vector3], faces: Array[Vector3i], centre: Vector3) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for face in faces:
		var a := corners[face.x]
		var b := corners[face.y]
		var c := corners[face.z]
		var outward := (a + b + c) / 3.0 - centre
		if (b - a).cross(c - a).dot(outward) > 0.0:
			var swap := b
			b = c
			c = swap
		surface.add_vertex(a)
		surface.add_vertex(b)
		surface.add_vertex(c)
	surface.generate_normals()
	return surface.commit()


## The petals: one MultiMesh of three layers of PETALS blades, all folded away until their layer opens.
func _build_petals() -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _petal_mesh()
	multi.instance_count = PETALS * IceLotusSkill.LAYER_SHARES.size()
	multi.custom_aabb = AABB(_origin + Vector3(-_radius - 2.0, -1.0, -_radius - 2.0), Vector3(_radius * 2.0 + 4.0, 4.0, _radius * 2.0 + 4.0))
	_petals = MultiMeshInstance3D.new()
	_petals.name = "Petals"
	_petals.multimesh = multi
	_petals.material_override = petal_material
	_petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petals.top_level = true
	add_child(_petals)
	_petals.global_transform = Transform3D.IDENTITY
	for i in multi.instance_count:
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _origin))


func _mesh_node(node_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	return node


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if _stage == Stage.STANDING and (_skill == null or not is_instance_valid(_skill) or _skill.is_queued_for_deletion()):
		_stage = Stage.CUT
		_stage_clock = 0.0
	if _stage != Stage.STANDING:
		_stage_clock += delta
	_update()
	if _is_gone() and not _sprites.busy():
		queue_free()


## True once nothing of the lotus is left to show.
func _is_gone() -> bool:
	if _stage == Stage.CUT:
		return _stage_clock >= cut_fade_time
	return _stage == Stage.SHATTERED


## Puts the bud, the petals and the ring where the skill is now.
func _update() -> void:
	var shown := _stage == Stage.STANDING or _stage == Stage.CUT
	var fade := 1.0
	if _stage == Stage.CUT:
		fade = 1.0 - clampf(_stage_clock / maxf(cut_fade_time, 0.001), 0.0, 1.0)
	_bud.visible = shown
	_petals.visible = shown
	_ring.visible = shown
	_trigger_ring.visible = shown
	_warning.visible = false
	if not shown:
		return
	var progress := _progress()
	var rise := clampf(_time / maxf(rise_time, 0.001), 0.0, 1.0)
	var grown := lerpf(armed_scale, 1.0, progress)
	_bud.scale = Vector3(grown, maxf(_ease_out_back(rise) * grown, 0.001), grown)
	ShaderParams.set_param(_bud, &"core_glow", lerpf(core_floor, 1.0, progress))
	var shown_alpha := fade * _reveal(progress)
	ShaderParams.set_param(_bud, &"fade", shown_alpha)
	ShaderParams.set_param(_bud, &"game_time", _time)
	ShaderParams.set_param(_petals, &"fade", shown_alpha)
	ShaderParams.set_param(_petals, &"game_time", _time)
	_update_petals(progress)
	_update_ring(fade, progress)


## How far the fuse has burned, from the skill while it lives.
func _progress() -> float:
	if _skill != null and is_instance_valid(_skill) and _stage == Stage.STANDING:
		return _skill.progress()
	return 1.0 if _stage == Stage.SHATTERED else _last_progress


func _update_petals(progress: float) -> void:
	_last_progress = progress
	var multi := _petals.multimesh
	for layer in IceLotusSkill.LAYER_SHARES.size():
		var open := _ease_out_back(clampf((progress - FIRST_OPEN - OPEN_SHARE * float(layer)) / OPEN_SHARE, 0.0, 1.0))
		for k in PETALS:
			multi.set_instance_transform(layer * PETALS + k, _petal_transform(layer, k, open))


## Where petal k of a layer is when the layer is open by open (0 closed and folded away, 1 in its place, a little
## over 1 at the overshoot): it grows out from its base along the ground to the reach of its layer.
func _petal_transform(layer: int, k: int, open: float) -> Transform3D:
	if open <= 0.0:
		return Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _origin)
	var reach := _reach_of(layer)
	var pitch := deg_to_rad(petal_pitch_deg[layer])
	var length := maxf(reach - petal_base, 0.01) / maxf(cos(pitch), 0.2)
	var yaw := TAU * (float(k) + 0.5 * float(layer % 2)) / float(PETALS) + PI / float(PETALS) * float(layer)
	var lean := lerpf(deg_to_rad(petal_closed_pitch_deg), pitch, open)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -lean) \
			* Basis.from_scale(Vector3(reach * petal_width_share * minf(open, 1.0), petal_thickness, length * open))
	var base := _origin + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, petal_base) + Vector3.UP * petal_lift
	return Transform3D(basis, base)


## The reach a layer's petals end at: the skill's own number.
func _reach_of(layer: int) -> float:
	return _skill.layer_reach(layer) if _skill != null and is_instance_valid(_skill) else _radius * IceLotusSkill.LAYER_SHARES[layer]


## How strongly the trap shows: faint while it waits, full once an enemy has stepped on it.
func _reveal(progress: float) -> float:
	var primed := _skill != null and is_instance_valid(_skill) and _skill.is_primed()
	return 1.0 if primed or progress > 0.0 else armed_alpha


## While the trap waits only the small trigger ring shows. Once it is stepped on that ring goes, and the ring at the
## burst radius shows with the warning disc filling from the centre to it over the fuse.
func _update_ring(fade: float, progress: float) -> void:
	var primed := _reveal(progress) >= 1.0
	_ring.visible = primed
	_trigger_ring.visible = not primed
	ShaderParams.set_param(_ring, &"fade", fade)
	ShaderParams.set_param(_ring, &"game_time", _time)
	ShaderParams.set_param(_trigger_ring, &"fade", fade * armed_alpha)
	ShaderParams.set_param(_trigger_ring, &"game_time", _time)
	_warning.visible = primed
	if not primed:
		return
	ShaderParams.set_param(_warning, &"progress", progress)
	ShaderParams.set_param(_warning, &"fade", fade)


## Swings out and back: 0 at 0, 1 at 1, and a little past 1 on the way (overshoot).
func _ease_out_back(t: float) -> float:
	var c1 := maxf(overshoot - 1.0, 0.0) * 8.0
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)


## An enemy stepped on the trap: the bud flashes.
func _on_primed(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point + Vector3.UP * bud_height * 0.5, Vector3.ZERO, bloom_flash_size, bloom_flash_life, _core)


## The burst: the main beat, the shards, the cold wave to the radius and the dust.
func _on_exploded(point: Vector3, reach: float, _frozen: int) -> void:
	_stage = Stage.SHATTERED
	_stage_clock = 0.0
	_sprites.spawn(SkillSprites.KIND_RING, point + Vector3.UP * 0.06, Vector3.ZERO, reach * 2.0 / RING_RUN, wave_life, _light)
	_sprites.spawn(SkillSprites.KIND_BURST, point + Vector3.UP * bud_height * 0.5, Vector3.ZERO, shatter_flash_size, shatter_flash_life, _core)
	_throw_shards(point)
	_drop_dust(point, reach)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, point + Vector3.UP * bud_height * 0.5, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## Ice shards: one from the middle of each open petal and a few from the bud, flying out and falling.
func _throw_shards(point: Vector3) -> void:
	for layer in IceLotusSkill.LAYER_SHARES.size():
		for k in PETALS:
			var middle := _petals.multimesh.get_instance_transform(layer * PETALS + k)
			var at := middle * Vector3(0.0, 0.0, 0.5)
			_throw(at, at - point)
	for i in bud_shards:
		var angle := TAU * (float(i) + _rng.randf()) / float(bud_shards)
		var out := Vector3(sin(angle), 0.0, cos(angle))
		_throw(point + out * bud_radius + Vector3.UP * bud_height * _rng.randf_range(0.2, 0.8), out)


func _throw(at: Vector3, away: Vector3) -> void:
	away.y = 0.0
	var dir := away.normalized() if not away.is_zero_approx() else Vector3.FORWARD
	var vel := dir * _rng.randf_range(shard_speed_min, shard_speed_max) + Vector3.UP * shard_lift * _rng.randf_range(0.6, 1.0)
	_sprites.spawn(SkillSprites.KIND_FRAGMENT, at, vel, shard_size * _rng.randf_range(0.7, 1.3),
			shard_life * _rng.randf_range(0.7, 1.0), _light if _rng.randf() < 0.6 else _core, 0.0, shard_fall)


## Ice dust over the whole radius, falling slowly and gone within dust_life seconds.
func _drop_dust(point: Vector3, reach: float) -> void:
	for i in dust_count:
		var angle := _rng.randf() * TAU
		var spread := sqrt(_rng.randf()) * reach * 0.9
		var at := point + Vector3(sin(angle) * spread, _rng.randf_range(dust_height_min, dust_height_max), cos(angle) * spread)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3.ZERO, dust_size * _rng.randf_range(0.7, 1.3),
				dust_life * _rng.randf_range(0.6, 1.0), _light if _rng.randf() < 0.7 else _core, 0.0, dust_fall)
