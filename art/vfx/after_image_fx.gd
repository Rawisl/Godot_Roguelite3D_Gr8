class_name AfterImageFx
extends Node3D
## The images of After Image, drawn from a live AfterImageSkill so the picture can never drift from the logic.
## When the skill leaves an image (its image_left signal) the commander's model is copied, frozen in the pose it has
## at that moment: meshes are shared with the commander, the skeleton takes the bones' pose once and then stops, no
## player or modifier runs on the copy, and every copy of one image shares one material. The copy is a see-through
## jade-blue body with a bright edge, and glowing cracks spread over it during the half second to the burst; a thin
## ring on the ground lies exactly on the burst's reach. When the image bursts (the skill's burst signal) the copy goes
## and breaks like glass: flat shards fly out (one MultiMesh, at most SHARD_POOL), a burst flashes and one wave runs
## out to exactly the burst's reach. Only the burst the skill marks as the main beat shakes the camera, flashes light
## and stops the game for a moment. While the skill can still take dodges a thin rim glows at the commander's feet
## and fades over its last second. Time is game time, so it holds on Pause; flicker 0 (Reduce flashing) lowers the
## flashes. Everything is freed when the skill is gone, however it went. Frees itself once the sprites, shards and
## waves are over.

const SKILL_ID := &"after_image"
## Most shards alive at once, over every image.
const SHARD_POOL := 40
## Ring slots: an image holds one from the dodge until its wave has run out.
const RING_SLOTS := AfterImageSkill.MAX_IMAGES * 2

@export var image_material: ShaderMaterial = preload("res://art/materials/skill_after_image.tres")
@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_after_image_ring.tres")
@export var shard_material: ShaderMaterial = preload("res://art/materials/skill_after_image_shard.tres")
@export_group("Image")
## Height of the middle of the body above the ground (where the cracks start).
@export var body_height := 0.9
## Seconds the copy takes to become fully visible after the dodge.
@export var appear_time := 0.1
## Frames the skeleton of a copy is allowed to take its pose before it is stopped.
@export var settle_frames := 3
@export_group("Ground")
## How far a ring quad reaches past the line, as a share of the reach (so the line is never cut by the quad's edge).
@export_range(1.0, 1.5) var ring_margin := 1.15
## Seconds the wave of a burst takes to run out to the reach.
@export var wave_time := 0.3
## Lift of the rings off the ground (under the 0.05 of enemy markers).
@export var ring_lift := 0.03
@export_group("Rim")
## Radius of the rim at the commander's feet, and the seconds in which it fades at the end of the skill.
@export var rim_radius := 0.8
@export var rim_fade_time := 1.0
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## The flash where an image bursts: height above the ground, size in metres and seconds.
@export var burst_height := 0.9
@export var burst_size := 1.8
@export var burst_life := 0.22
@export_range(0.0, 1.0) var reduced_core := 0.7
@export_group("Shards")
## Shards one image gives, their size in metres, life in seconds, sideways and upward speed, and how fast they fall.
@export var shards_per_image := 8
@export var shard_size := 0.42
@export var shard_life := 0.5
@export var shard_speed := 4.0
@export var shard_lift := 2.5
@export var shard_fall := 9.0

var _skill: AfterImageSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _reach := 3.0
var _time := 0.0
var _sprites: SkillSprites
var _rings: MultiMeshInstance3D
var _rim: MultiMeshInstance3D
var _shard_node: MultiMeshInstance3D
## One entry per image waiting to burst: {index, ghost, material, skeletons, settle, made, slot}.
var _images: Array[Dictionary] = []
## Per ring slot: how far the wait has come (-1 when none) and how far the wave has run (-1 when none).
var _slot_wait: Array[float] = []
var _slot_wave: Array[float] = []
var _shards: Array[Dictionary] = []
var _glow := Color.WHITE
var _core := Color.WHITE
var _rng := RandomNumberGenerator.new()


## skill is the live AfterImageSkill; feel plays the main beat; flicker is 1, or 0 to keep the flashes low.
func setup(skill: AfterImageSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_reach = skill.reach()
	_rng.randomize()
	image_material = image_material.duplicate() as ShaderMaterial
	image_material.set_shader_parameter(&"flicker", flicker)
	shard_material = shard_material.duplicate() as ShaderMaterial
	shard_material.set_shader_parameter(&"flicker", flicker)
	_glow = ring_material.get_shader_parameter(&"ring_color")
	_core = image_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_ground()
	_build_shards()
	skill.image_left.connect(_on_image_left)
	skill.burst.connect(_on_burst)
	var caster := skill.caster
	if caster != null and is_instance_valid(caster):
		InstantCastRing.play(_sprites, caster.global_position, cast_ring_size, cast_ring_life, _glow)
	_update()


## The rings under the images (one flat quad drawn up to RING_SLOTS times) and the rim at the feet (one more quad).
func _build_ground() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	var rings_material := ring_material.duplicate() as ShaderMaterial
	rings_material.set_shader_parameter(&"ring_m", _reach)
	rings_material.set_shader_parameter(&"half_m", _reach * ring_margin)
	rings_material.set_shader_parameter(&"flicker", _flicker)
	_rings = _multi_node("Rings", _new_multi(quad, RING_SLOTS, true), rings_material)
	for i in RING_SLOTS:
		_slot_wait.append(-1.0)
		_slot_wave.append(-1.0)
		_rings.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
		_rings.multimesh.set_instance_custom_data(i, Color(-1.0, -1.0, 0.0, 0.0))
	var rim_mat := ring_material.duplicate() as ShaderMaterial
	rim_mat.set_shader_parameter(&"ring_m", rim_radius)
	rim_mat.set_shader_parameter(&"half_m", rim_radius * ring_margin)
	rim_mat.set_shader_parameter(&"flicker", 0.0)
	_rim = _multi_node("Rim", _new_multi(quad, 1, true), rim_mat)
	_rim.multimesh.set_instance_custom_data(0, Color(1.0, -1.0, 0.0, 0.0))
	_rim.multimesh.visible_instance_count = 0


## The shards: one flat triangle drawn up to SHARD_POOL times. Its UV carries the corners for the white edge.
func _build_shards() -> void:
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var half := shard_size * 0.5
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-half, 0.0, -half * 0.6), Vector3(half, 0.0, -half * 0.3), Vector3(-half * 0.2, 0.0, half)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, 0.0)])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var multi := _new_multi(mesh, SHARD_POOL, true)
	multi.visible_instance_count = 0
	_shard_node = _multi_node("Shards", multi, shard_material)


func _new_multi(mesh: Mesh, count: int, custom: bool) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = custom
	multi.mesh = mesh
	multi.instance_count = count
	multi.custom_aabb = AABB(Vector3(-400.0, -20.0, -400.0), Vector3(800.0, 60.0, 800.0))
	return multi


func _multi_node(node_name: String, multi: MultiMesh, material: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	node.global_transform = Transform3D.IDENTITY
	return node


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	_step_shards(delta)
	_step_waves(delta)
	if _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion():
		_update()
	else:
		_clear_images()
		_rim.multimesh.visible_instance_count = 0
	if _is_finished():
		queue_free()


## True once the skill is gone and nothing of its images is left to show.
func _is_finished() -> bool:
	var alive := _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()
	return not alive and _images.is_empty() and _shards.is_empty() and not _sprites.busy() \
			and _slot_wave.all(func(wave: float) -> bool: return wave < 0.0)


## How many copies of the commander stand at the moment.
func ghost_count() -> int:
	return _images.size()


## How many shards fly at the moment.
func shard_count() -> int:
	return _shards.size()


## The skill left an image: copy the commander's model in its pose, light the ring on the ground.
func _on_image_left(index: int, origin: Vector3) -> void:
	var entry := {"index": index, "ghost": null, "material": null, "skeletons": [], "settle": settle_frames,
			"made": _skill.elapsed, "origin": origin, "slot": _free_slot()}
	_copy_model(entry)
	var slot: int = entry.slot
	if slot >= 0:
		_slot_wait[slot] = 0.0
		var scale := _reach * ring_margin * 2.0
		_rings.multimesh.set_instance_transform(slot, Transform3D(Basis.IDENTITY.scaled(Vector3(scale, 1.0, scale)), origin + Vector3.UP * ring_lift))
		_rings.multimesh.set_instance_custom_data(slot, Color(0.0, -1.0, 0.0, 0.0))
	_images.append(entry)
	_update()


func _free_slot() -> int:
	for i in RING_SLOTS:
		if _slot_wait[i] < 0.0 and _slot_wave[i] < 0.0:
			return i
	return -1


## A frozen copy of the caster's model: only the meshes and the skeleton, no scripts, players or modifiers, so nothing
## poses it back to idle. Every bone takes the caster's pose of this moment once.
func _copy_model(entry: Dictionary) -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	var model := caster.find_child("Model", true, false) as Node3D
	if model == null:
		return
	var ghost := model.duplicate(0) as Node3D
	ghost.name = "AfterImageGhost"
	ghost.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in ghost.find_children("*", "AnimationMixer", true, false) + ghost.find_children("*", "SkeletonModifier3D", true, false):
		node.get_parent().remove_child(node)
		node.free()
	add_child(ghost)
	ghost.global_transform = model.global_transform
	entry.skeletons = _copy_pose(model, ghost)
	var material := image_material.duplicate() as ShaderMaterial
	var origin: Vector3 = entry.origin
	material.set_shader_parameter(&"centre", origin + Vector3.UP * body_height)
	material.set_shader_parameter(&"fade", 0.0)
	for mesh: MeshInstance3D in ghost.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
		mesh.material_overlay = null
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	entry.ghost = ghost
	entry.material = material


## Gives every skeleton under to the bone poses of the matching skeleton under from; returns the copies, which
## are stopped once they have skinned the meshes to the pose.
func _copy_pose(from: Node, to: Node) -> Array:
	var sources := from.find_children("*", "Skeleton3D", true, false)
	var copies := to.find_children("*", "Skeleton3D", true, false)
	for i in mini(sources.size(), copies.size()):
		var a := sources[i] as Skeleton3D
		var b := copies[i] as Skeleton3D
		# A skeleton only skins its meshes to a new pose while it processes.
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		for bone in mini(a.get_bone_count(), b.get_bone_count()):
			b.set_bone_pose_position(bone, a.get_bone_pose_position(bone))
			b.set_bone_pose_rotation(bone, a.get_bone_pose_rotation(bone))
			b.set_bone_pose_scale(bone, a.get_bone_pose_scale(bone))
	return copies


## Puts the cracks, the rings and the rim where the skill is now.
func _update() -> void:
	var now := _skill.elapsed
	for entry in _images:
		var progress := clampf((now - float(entry.made)) / AfterImageSkill.BURST_DELAY, 0.0, 1.0)
		var material := entry.material as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"spread", progress)
			material.set_shader_parameter(&"fade", clampf((now - float(entry.made)) / maxf(appear_time, 0.001), 0.0, 1.0))
		var slot: int = entry.slot
		if slot >= 0:
			_slot_wait[slot] = progress
			_rings.multimesh.set_instance_custom_data(slot, Color(progress, _slot_wave[slot], 0.0, 0.0))
		_settle(entry)
	_rings.material_override.set_shader_parameter(&"game_time", _time)
	_update_rim(now)


## The rim: shown while the skill can still take dodges, fading out over the last rim_fade_time seconds.
func _update_rim(now: float) -> void:
	var caster := _skill.caster
	var left := _skill.effect_length() - now
	if not _skill.is_active() or caster == null or not is_instance_valid(caster):
		_rim.multimesh.visible_instance_count = 0
		return
	var scale := rim_radius * ring_margin * 2.0
	_rim.multimesh.visible_instance_count = 1
	_rim.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3(scale, 1.0, scale)), caster.global_position + Vector3.UP * ring_lift))
	(_rim.material_override as ShaderMaterial).set_shader_parameter(&"fade", clampf(left / maxf(rim_fade_time, 0.001), 0.0, 1.0))


## Stops the skeletons of a copy a few frames after the pose was given, so nothing of it runs any more.
func _settle(entry: Dictionary) -> void:
	if int(entry.settle) <= 0:
		return
	entry.settle = int(entry.settle) - 1
	if int(entry.settle) > 0:
		return
	for skeleton: Skeleton3D in entry.skeletons:
		if is_instance_valid(skeleton):
			skeleton.process_mode = Node.PROCESS_MODE_DISABLED


## An image burst: the copy goes, the ring gives a wave, the shards fly; the main beat plays when the skill says.
func _on_burst(index: int, point: Vector3, main_beat: bool) -> void:
	for i in _images.size():
		if int(_images[i].index) != index:
			continue
		var entry := _images[i]
		_free_ghost(entry)
		var slot: int = entry.slot
		if slot >= 0:
			_slot_wait[slot] = -1.0
			_slot_wave[slot] = 0.0
			_write_slot(slot, 0.0)
		_images.remove_at(i)
		break
	var middle := point + Vector3.UP * burst_height
	_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, burst_size, burst_life, _core)
	_throw_shards(point)
	if not main_beat or _feel == null:
		return
	_feel.play_flash(SKILL_ID, middle, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


func _write_slot(slot: int, wave: float) -> void:
	_rings.multimesh.set_instance_custom_data(slot, Color(-1.0 if wave >= 0.0 else _slot_wait[slot], wave, 0.0, 0.0))


## The waves of the ring slots run out; a finished one frees its slot.
func _step_waves(delta: float) -> void:
	for slot in RING_SLOTS:
		if _slot_wave[slot] < 0.0:
			continue
		_slot_wave[slot] += delta / maxf(wave_time, 0.001)
		if _slot_wave[slot] >= 1.0:
			_slot_wave[slot] = -1.0
			_rings.multimesh.set_instance_transform(slot, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
			_rings.multimesh.set_instance_custom_data(slot, Color(-1.0, -1.0, 0.0, 0.0))
			continue
		_write_slot(slot, _slot_wave[slot])


## Glass shards fly out from where the body stood, fall and fade in shard_life seconds.
func _throw_shards(point: Vector3) -> void:
	for i in shards_per_image:
		if _shards.size() >= SHARD_POOL:
			return
		var angle := _rng.randf() * TAU
		var speed := shard_speed * _rng.randf_range(0.4, 1.0)
		var vel := Vector3(cos(angle) * speed, shard_lift * _rng.randf_range(0.2, 1.0), sin(angle) * speed)
		var from := point + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.3, 1.5), _rng.randf_range(-0.3, 0.3))
		_shards.append({"pos": from, "vel": vel, "age": 0.0, "axis": Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0),
				_rng.randf_range(-1.0, 1.0)).normalized(), "spin": _rng.randf_range(-9.0, 9.0), "phase": _rng.randf() * TAU,
				"scale": _rng.randf_range(0.7, 1.3)})


func _step_shards(delta: float) -> void:
	var multi := _shard_node.multimesh
	var i := 0
	while i < _shards.size():
		var shard := _shards[i]
		shard.age += delta
		if float(shard.age) >= shard_life:
			_shards.remove_at(i)
			continue
		var vel: Vector3 = shard.vel
		vel.y -= shard_fall * delta
		shard.vel = vel
		shard.pos = (shard.pos as Vector3) + vel * delta
		var basis := Basis(shard.axis as Vector3, float(shard.phase) + float(shard.spin) * float(shard.age)).scaled(Vector3.ONE * float(shard.scale))
		multi.set_instance_transform(i, Transform3D(basis, shard.pos))
		multi.set_instance_custom_data(i, Color(float(shard.age) / shard_life, 0.0, 0.0, 0.0))
		i += 1
	multi.visible_instance_count = _shards.size()


func _free_ghost(entry: Dictionary) -> void:
	var ghost: Variant = entry.ghost
	if ghost != null and is_instance_valid(ghost):
		(ghost as Node).queue_free()
	entry.ghost = null


## The skill is gone: every copy goes at once, the rings with them.
func _clear_images() -> void:
	for entry in _images:
		_free_ghost(entry)
		var slot: int = entry.slot
		if slot >= 0:
			_slot_wait[slot] = -1.0
			_rings.multimesh.set_instance_transform(slot, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
			_rings.multimesh.set_instance_custom_data(slot, Color(-1.0, -1.0, 0.0, 0.0))
	_images.clear()
