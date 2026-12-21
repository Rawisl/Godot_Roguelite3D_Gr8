class_name IceLotusFx
extends Node3D
## The trap of Ice Lotus, drawn and heard from a live IceLotusSkill so neither can drift from the logic: the
## skill's place gives where the bud stands and its progress how far the lotus has grown. Planted, a small rune
## circle lights and a low bud of closed ice petals rises; while it waits it is faint (a thin ring at the trigger
## radius, veins running slowly in the rune circle, a speck of ice dust now and then). When an enemy steps on it a
## warning disc fills from the centre to the burst radius over the fuse and three rings of 8 petals open one after
## the other (short round the bud, spread wide, then long), each with a surge along the runes, a flash at its tips
## and its own sound. In full bloom three thin rings show under it, the petals lift and the core is at its
## brightest; just before the burst the light draws into the core. The burst is the main beat (flash, camera
## shake, hit stop, once): the petals fly apart and fall, small ice goes with them, a petal shaped wave runs to
## exactly the burst radius (skill_ice_lotus_wave.gdshader) with frost behind it and dust drifts down. The ice on a
## frozen enemy crumbles to dust when it lets go. Time is game time, so it holds on Pause; flicker 0 (Reduce
## flashing) keeps the shimmer still and lowers the core. A trap taken off the field before it bursts fades out at
## once. Frees itself once everything has gone.

const SKILL_ID := &"ice_lotus"
## The reach of a ring sprite is this share of half its size (see skill_sprite.gdshader).
const RING_RUN := 0.95
## Petals a layer carries.
const PETALS := 8
## The share of the fuse at which each ring of petals starts to open, the seconds it takes, and the share of the
## fuse from which the lotus is in full bloom.
const OPEN_AT: Array[float] = [0.08, 0.34, 0.6]
const OPEN_TIME := 0.2
const FULL_AT := 0.76
## Only one waiting trap hums at a time.
const HUM_GROUP := &"ice_lotus_hum"

@export var bud_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_bud.tres")
@export var petal_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_petal.tres")
@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_ring.tres")
@export var warning_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_warning.tres")
@export var wave_material: ShaderMaterial = preload("res://art/materials/skill_ice_lotus_wave.tres")
@export var idle_sound: AudioStream = preload("res://audio/sfx/skills/ice_idle.ogg")
@export var idle_volume_db := -22.0
## Metres of the small rune circle under the bud.
@export var rune_radius := 0.6
## Seconds between two specks of ice dust off a waiting bud.
@export var mote_gap := 0.45
@export_group("Waiting")
## How strong the bud and the two rings show while the trap waits (1 is full).
@export_range(0.0, 1.0) var armed_alpha := 0.35
## Lift of the warning disc off the ground (under the rings).
@export var warning_lift := 0.02
@export_group("Shape")
## Height and widest radius of the bud in metres.
@export var bud_height := 0.55
@export var bud_radius := 0.17
## Metres from the bud's axis where a petal starts, and its height above the ground there.
@export var petal_base := 0.08
@export var petal_lift := 0.04
## How far each layer's petals stand up from the ground once open, first layer first (steeper inside, flatter outside).
@export var petal_pitch_deg: Array[float] = [50.0, 24.0, 22.0]
## How far up a petal stands while it is still closed against the bud, and its length then (each layer in the
## closed bud).
@export var petal_closed_pitch_deg := 76.0
@export var petal_closed_length: Array[float] = [0.42, 0.5, 0.44]
## Degrees the petals lift in full bloom.
@export var full_lift_deg := 7.0
## Half width of a petal as a share of the reach of its layer, and half its thickness in metres.
@export var petal_width_share: Array[float] = [0.24, 0.27, 0.16]
@export var petal_thickness := 0.04
## Lift of the ground ring off the ground (under the 0.05 of enemy markers).
@export var ring_lift := 0.03
@export_group("Timing")
## Seconds the bud takes to rise out of the ground.
@export var rise_time := 0.45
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
## The cold wave: seconds it lasts; and the flash at the bud: size in metres and seconds.
@export var wave_life := 0.7
@export var shatter_flash_size := 2.0
@export var shatter_flash_life := 0.3
## Seconds a petal flies and lies before it has faded.
@export var petal_fly_time := 0.7
## Shards: size, life, sideways speed range, upward speed and how fast they fall; bud shards are the same.
@export var shard_size := 0.18
@export var shard_life := 0.55
@export var shard_speed_min := 3.0
@export var shard_speed_max := 7.0
@export var shard_lift := 2.4
@export var shard_fall := 9.0
@export var bud_shards := 6
## Ice dust: specks, size, life, the height they start at (min, max) and how fast they fall.
@export var dust_count := 26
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
var _rune: MeshInstance3D
var _full_rings: Array[MeshInstance3D] = []
var _wave: MeshInstance3D
## Layers that have opened, and the fx second each did.
var _opened: Array[float] = []
var _full := false
var _mote_left := 0.0
var _idle: AudioStreamPlayer
## The petals in the air after the burst: {transform, velocity, axis, spin}.
var _pieces: Array[Dictionary] = []
## Enemies frozen by the burst, watched so their ice can crumble.
var _frozen: Array = []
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
	wave_material = wave_material.duplicate() as ShaderMaterial
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_ring()
	_build_bud()
	_build_petals()
	_build_extras()
	_start_hum()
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


## The rune circle under the bud, the three rings of full bloom and the wave.
func _build_extras() -> void:
	_rune = _ring_node("Rune", rune_radius, ring_material.duplicate() as ShaderMaterial)
	ShaderParams.set_param(_rune, &"runes", 1.0)
	for layer in IceLotusSkill.LAYER_SHARES.size():
		var ring := _ring_node("FullRing%d" % layer, _reach_of(layer), ring_material.duplicate() as ShaderMaterial)
		ShaderParams.set_param(ring, &"band_m", 0.12)
		ring.visible = false
		_full_rings.append(ring)
	var quad := QuadMesh.new()
	quad.size = Vector2(_radius * 2.0, _radius * 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	_wave = _mesh_node("Wave", quad, wave_material)
	_wave.global_position = _origin + Vector3.UP * ring_lift
	_wave.visible = false


func _start_hum() -> void:
	if is_inside_tree() and get_tree().get_node_count_in_group(HUM_GROUP) > 0:
		return
	var stream := idle_sound.duplicate() as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	_idle = AudioStreamPlayer.new()
	_idle.stream = stream
	_idle.bus = &"SFX"
	_idle.volume_db = idle_volume_db
	_idle.autoplay = true
	_idle.add_to_group(HUM_GROUP)
	add_child(_idle)


func _stop_hum() -> void:
	if _idle == null:
		return
	_idle.remove_from_group(HUM_GROUP)
	_idle.queue_free()
	_idle = null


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
	multi.use_custom_data = true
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
		_stop_hum()
	if _stage != Stage.STANDING:
		_stage_clock += delta
	_update()
	if _stage == Stage.STANDING:
		_step_bloom(delta)
	if _stage == Stage.SHATTERED:
		_step_pieces(delta)
		_step_wave()
		_step_frozen()
	if _is_gone() and not _sprites.busy():
		queue_free()


## True once nothing of the lotus is left to show.
func _is_gone() -> bool:
	if _stage == Stage.CUT:
		return _stage_clock >= cut_fade_time
	return _stage == Stage.SHATTERED and _stage_clock >= maxf(wave_life, petal_fly_time) and _frozen.is_empty()


## The waiting motes, then each layer as it opens and the moment of full bloom.
func _step_bloom(delta: float) -> void:
	var progress := _progress()
	if progress <= 0.0:
		_mote_left -= delta
		if _mote_left <= 0.0:
			_mote_left = mote_gap * _rng.randf_range(0.7, 1.4)
			var at := _origin + Vector3(_rng.randf_range(-0.2, 0.2), bud_height * _rng.randf_range(0.4, 1.0), _rng.randf_range(-0.2, 0.2))
			_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3.UP * 0.35, dust_size * 0.5, 0.8, _light, 0.6)
		return
	_stop_hum()
	while _opened.size() < OPEN_AT.size() and progress >= OPEN_AT[_opened.size()]:
		_open_layer(_opened.size())
	if not _full and progress >= FULL_AT:
		_full = true
		EventBus.skill_moment.emit(SKILL_ID, &"full", _origin)
		_sprites.spawn(SkillSprites.KIND_GLOW, _origin + Vector3.UP * bud_height * 0.6, Vector3.ZERO, 1.8, 0.45, _core)


## A layer opens: the core flashes, light surges along the runes and it sounds.
func _open_layer(layer: int) -> void:
	_opened.append(_time)
	EventBus.skill_moment.emit(SKILL_ID, StringName("layer_%d" % (layer + 1)), _origin)
	_sprites.spawn(SkillSprites.KIND_GLOW, _origin + Vector3.UP * bud_height * 0.5, Vector3.ZERO, 0.8 + 0.3 * float(layer), 0.22, _core)
	for i in 4 + 2 * layer:
		var angle := TAU * (float(i) + _rng.randf()) / float(4 + 2 * layer)
		var way := Vector3(sin(angle), 0.0, cos(angle))
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, _origin + way * _reach_of(layer) * 0.7 + Vector3.UP * 0.25,
				way * 0.8 + Vector3.UP, shard_size * 0.6, 0.35, _light, 1.0, 3.0)


## Puts the bud, the petals and the ring where the skill is now.
func _update() -> void:
	var shown := _stage == Stage.STANDING or _stage == Stage.CUT
	var fade := 1.0
	if _stage == Stage.CUT:
		fade = 1.0 - clampf(_stage_clock / maxf(cut_fade_time, 0.001), 0.0, 1.0)
	_bud.visible = shown
	_petals.visible = shown or not _pieces.is_empty()
	_rune.visible = shown
	_ring.visible = shown
	_trigger_ring.visible = shown
	_warning.visible = false
	for ring in _full_rings:
		ring.visible = false
	if not shown:
		return
	var progress := _progress()
	var rise := clampf(_time / maxf(rise_time, 0.001), 0.0, 1.0)
	var grown := lerpf(armed_scale, 1.0, clampf(progress * 2.0, 0.0, 1.0))
	# Just before the burst the light draws into the core and the bud tightens.
	var drawing := smoothstep(0.92, 1.0, progress)
	grown *= 1.0 - 0.2 * drawing
	# A very light sway while it waits.
	var sway := 1.0 + 0.02 * sin(_time * 2.2) * _flicker
	_bud.scale = Vector3(grown, maxf(_ease_out_back(rise) * grown * sway, 0.001), grown)
	var waiting_glow := core_floor * (0.8 + 0.2 * sin(_time * 1.6) * _flicker)
	ShaderParams.set_param(_bud, &"core_glow", lerpf(waiting_glow, 1.0, smoothstep(0.0, FULL_AT, progress)))
	var shown_alpha := fade * _reveal(progress)
	ShaderParams.set_param(_bud, &"fade", shown_alpha)
	ShaderParams.set_param(_bud, &"game_time", _time)
	ShaderParams.set_param(_petals, &"fade", shown_alpha)
	ShaderParams.set_param(_petals, &"game_time", _time)
	_update_petals(progress)
	_update_ring(fade, progress)
	_update_rune(fade * _reveal(progress), progress)


## The rune circle carries the surge of the last layer opened; in full bloom the three rings come one by one.
func _update_rune(alpha: float, progress: float) -> void:
	var appear := clampf(_time / maxf(rise_time, 0.001), 0.0, 1.0)
	var surge := -1.0
	if not _opened.is_empty():
		var since: float = (_time - _opened.back()) / 0.3
		surge = since if since < 1.0 else -1.0
	ShaderParams.set_param(_rune, &"surge", surge)
	ShaderParams.set_param(_rune, &"fade", alpha * appear)
	ShaderParams.set_param(_rune, &"game_time", _time)
	for layer in _full_rings.size():
		var shown := progress >= FULL_AT + 0.04 * float(layer)
		_full_rings[layer].visible = shown
		if shown:
			ShaderParams.set_param(_full_rings[layer], &"fade", alpha * 0.8)
			ShaderParams.set_param(_full_rings[layer], &"game_time", _time)


## How far the fuse has burned, from the skill while it lives.
func _progress() -> float:
	if _skill != null and is_instance_valid(_skill) and _stage == Stage.STANDING:
		return _skill.progress()
	return 1.0 if _stage == Stage.SHATTERED else _last_progress


func _update_petals(progress: float) -> void:
	_last_progress = progress
	var multi := _petals.multimesh
	var rise := clampf(_time / maxf(rise_time, 0.001), 0.0, 1.0)
	var fuse := _skill.value(&"fuse") if _skill != null and is_instance_valid(_skill) else 2.0
	var share := OPEN_TIME / maxf(fuse, 0.001)
	for layer in IceLotusSkill.LAYER_SHARES.size():
		var into := clampf((progress - OPEN_AT[layer]) / share, 0.0, 1.0)
		var open := _ease_out_back(into) if into > 0.0 else 0.0
		var flash := clampf(1.0 - (progress - OPEN_AT[layer] - share) / share, 0.0, 1.0) if progress >= OPEN_AT[layer] + share * 0.6 else 0.0
		for k in PETALS:
			multi.set_instance_transform(layer * PETALS + k, _petal_transform(layer, k, open, rise, progress))
			multi.set_instance_custom_data(layer * PETALS + k, Color(flash, 0.0, 0.0, 0.0))


## Where petal k of a layer is when the layer is open by open (0 closed round the bud, 1 in its place, a little
## over 1 at the overshoot), the bud having risen by rise.
func _petal_transform(layer: int, k: int, open: float, rise: float, progress: float) -> Transform3D:
	var reach := _reach_of(layer)
	var pitch := deg_to_rad(petal_pitch_deg[layer] + full_lift_deg * smoothstep(FULL_AT, FULL_AT + 0.1, progress))
	var full_length := maxf(reach - petal_base, 0.01) / maxf(cos(deg_to_rad(petal_pitch_deg[layer])), 0.2)
	var closed := petal_closed_length[layer] * rise
	var length := lerpf(closed, full_length, open)
	var width := lerpf(bud_radius * 0.55, reach * petal_width_share[layer], clampf(open, 0.0, 1.0))
	var yaw := TAU * (float(k) + 0.5 * float(layer % 2)) / float(PETALS) + PI / float(PETALS) * 0.5 * float(layer)
	var lean := lerpf(deg_to_rad(petal_closed_pitch_deg), pitch, open)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -lean) \
			* Basis.from_scale(Vector3(width * maxf(rise, 0.001), petal_thickness, maxf(length, 0.001)))
	var base := _origin + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, lerpf(bud_radius * 0.8, petal_base, clampf(open, 0.0, 1.0))) \
			+ Vector3.UP * petal_lift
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


## The burst: the main beat, the petals flying apart, the small ice, the wave to the radius and the dust.
func _on_exploded(point: Vector3, reach: float, _frozen_count: int) -> void:
	_stage = Stage.SHATTERED
	_stage_clock = 0.0
	_stop_hum()
	_break_petals()
	_watch_frozen(point, reach)
	_wave.visible = true
	_step_wave()
	_sprites.spawn(SkillSprites.KIND_BURST, point + Vector3.UP * bud_height * 0.5, Vector3.ZERO, shatter_flash_size, shatter_flash_life, _core)
	_throw_shards(point)
	_drop_dust(point, reach)
	_update()
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, point + Vector3.UP * bud_height * 0.5, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## Every petal leaves the core straight outwards, tumbling.
func _break_petals() -> void:
	for layer in IceLotusSkill.LAYER_SHARES.size():
		for k in PETALS:
			var at := _petal_transform(layer, k, 1.0, 1.0, 1.0)
			var away := at.basis.z
			away.y = 0.0
			away = away.normalized() if not away.is_zero_approx() else Vector3.FORWARD
			var velocity := away * _rng.randf_range(shard_speed_min, shard_speed_max) * 0.7 \
					+ Vector3.UP * shard_lift * _rng.randf_range(0.6, 1.3)
			_pieces.append({"transform": at, "velocity": velocity, "axis": away.cross(Vector3.UP).normalized(),
					"spin": _rng.randf_range(-11.0, 11.0)})


func _step_pieces(delta: float) -> void:
	var multi := _petals.multimesh
	if _stage_clock >= petal_fly_time:
		_pieces.clear()
		multi.visible_instance_count = 0
		return
	for i in _pieces.size():
		var piece := _pieces[i]
		var at: Transform3D = piece.transform
		var velocity: Vector3 = piece.velocity
		if at.origin.y > 0.06 or velocity.y > 0.0:
			velocity.y -= shard_fall * delta
			at.origin += velocity * delta
			at.basis = Basis(piece.axis as Vector3, float(piece.spin) * delta) * at.basis
			piece.velocity = velocity
			piece.transform = at
		multi.set_instance_transform(i, at)
	ShaderParams.set_param(_petals, &"fade", 1.0 - smoothstep(petal_fly_time * 0.5, petal_fly_time, _stage_clock))


func _step_wave() -> void:
	var life := _stage_clock / maxf(wave_life, 0.001)
	_wave.visible = life < 1.0
	wave_material.set_shader_parameter(&"life", minf(life, 1.0))


## The enemies the burst froze, to crumble their ice when it lets go.
func _watch_frozen(point: Vector3, reach: float) -> void:
	if not is_inside_tree():
		return
	for enemy: Node in get_tree().get_nodes_in_group(&"enemy"):
		var body := enemy as Node3D
		if body == null or float(body.get(&"frozen_timer") if body.get(&"frozen_timer") != null else 0.0) <= 0.0:
			continue
		var offset := body.global_position - point
		offset.y = 0.0
		if offset.length() <= reach + 1.0:
			_frozen.append(body)


func _step_frozen() -> void:
	for i in range(_frozen.size() - 1, -1, -1):
		var enemy: Variant = _frozen[i]
		if not is_instance_valid(enemy) or enemy.get(&"is_dead") == true:
			_frozen.remove_at(i)
			continue
		if float(enemy.get(&"frozen_timer")) > 0.0:
			continue
		for j in 8:
			var at: Vector3 = (enemy as Node3D).global_position + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.2, 1.5),
					_rng.randf_range(-0.3, 0.3))
			_sprites.spawn(SkillSprites.KIND_FRAGMENT, at, Vector3(_rng.randf_range(-1.0, 1.0), 0.8, _rng.randf_range(-1.0, 1.0)),
					shard_size * 0.55, 0.4, _light if j % 2 == 0 else _core, 0.0, 5.0)
		EventBus.skill_moment.emit(SKILL_ID, &"crumble", (enemy as Node3D).global_position)
		_frozen.remove_at(i)


## Small sharp ice flying out from the flower with the petals.
func _throw_shards(point: Vector3) -> void:
	for i in PETALS * 3:
		var angle := TAU * (float(i) + _rng.randf()) / float(PETALS * 3)
		var out := Vector3(sin(angle), 0.0, cos(angle))
		_throw(point + out * _rng.randf_range(bud_radius, IceLotusSkill.LOTUS_REACH) + Vector3.UP * _rng.randf_range(0.1, 0.5), out)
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
