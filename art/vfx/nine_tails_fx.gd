class_name NineTailsFx
extends Node3D
## The tails and fireballs of Nine Tails, drawn from a live NineTailsSkill so the picture can never drift from
## the logic. Nine tails are one curved ribbon mesh in a multimesh, rooted at the fox's hips behind its back
## and bent and swayed by the shader from per-instance data (art/shaders/skill_nine_tails.gdshader): no
## bones, no clip. They open into a fan behind the model, swaying out of step, and dissolve when the time is
## up. A fireball forms as a small glow at the tip of its tail, then leaves and flies as the skill flies it,
## a short trail behind; where it touches an enemy it bursts into sparks. The cast opens a thin ring under
## the feet. Time is game time, so it holds on Pause; flicker 0 (Reduce flashing) keeps the core still.
## Frees itself once every tail and sprite has gone.

@export var tail_material: ShaderMaterial = preload("res://art/materials/skill_nine_tails.tres")
## Segments along the ribbon: enough that a bent tail looks smooth.
@export var ribbon_segments := 32
@export_group("Fan")
## Length of the stretched ribbon before it is set to a strip, in metres (the shader folds it to rest_length).
@export var fan_length := 7.0
## Seconds the tails take to dissolve once the skill is over.
@export var dissolve_time := 0.4
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## A fireball: width of its head, of its trail sprites, seconds a trail sprite lives, and seconds between two.
@export var ball_size := 0.55
@export var forming_size := 0.3
@export var trail_size := 0.3
@export var trail_life := 0.14
@export var trail_gap := 0.03
## Where a fireball bursts: size, seconds, sparks and the size of a spark.
@export var hit_burst_size := 1.0
@export var hit_burst_life := 0.2
@export var hit_sparks := 3
@export var spark_size := 0.3
@export var spark_life := 0.2

var _skill: NineTailsSkill
var _feel: SkillFeelFx
var _tier := 0
var _time := 0.0
var _trail_left := 0.0
var _material: ShaderMaterial
var _sprites: SkillSprites
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _root_color := Color.WHITE
var _tip_color := Color.WHITE
var _core_color := Color.WHITE
## The caster's place and look while it stood, kept for tails that outlive it.
var _foot := Vector3.ZERO
var _facing := Vector3.FORWARD
## Fx seconds at which the tails began to dissolve; -1 while they stand.
var _ended_at := -1.0
var _rng := RandomNumberGenerator.new()


## A flat ribbon of segments rows, two vertices a row: UV.x runs from the root (0) to the tip (1), UV.y
## across it. The vertices only give the mesh a size; the shader places them.
static func ribbon_mesh(segments: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in segments + 1:
		var t := float(row) / float(segments)
		for side in 2:
			vertices.append(Vector3(float(side) - 0.5, 0.0, -t))
			uvs.append(Vector2(t, float(side)))
		if row == 0:
			continue
		var base := (row - 1) * 2
		indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## skill is the live NineTailsSkill; feel plays the main beat; flicker is 1, or 0 to keep the core still.
func setup(skill: NineTailsSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_rng.randomize()
	_material = tail_material.duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"half_width", 0.3)
	_material.set_shader_parameter(&"flicker", flicker)
	_root_color = _material.get_shader_parameter(&"root_color")
	_tip_color = _material.get_shader_parameter(&"tip_color")
	_core_color = _material.get_shader_parameter(&"core_color")
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_tails()
	skill.fireball_hit.connect(_on_hit)
	skill.fireball_fizzled.connect(_on_fizzle)
	_remember()
	InstantCastRing.play(_sprites, _foot, cast_ring_size, cast_ring_life, _root_color)
	_update()


func _build_tails() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = ribbon_mesh(ribbon_segments)
	_mm.instance_count = NineTailsSkill.TAIL_COUNT
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	_node = MultiMeshInstance3D.new()
	_node.name = "Tails"
	_node.multimesh = _mm
	_node.material_override = _material
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.top_level = true
	add_child(_node)
	_node.global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	var alive := _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()
	if alive:
		_remember()
		if _skill.elapsed >= _skill.effect_length() and _ended_at < 0.0:
			_ended_at = _time
		_shed_trail(delta)
	elif _ended_at < 0.0:
		_ended_at = _time
	_update()
	if not alive and _ended_at >= 0.0 and _time - _ended_at >= dissolve_time and not _sprites.busy():
		queue_free()


## The caster's place and the way the fan hangs, when it is still there.
func _remember() -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	_foot = caster.global_position
	_facing = _skill.fan_facing()


## Lays out the tails in the multimesh.
func _update() -> void:
	var dissolve := 0.0 if _ended_at < 0.0 else clampf((_time - _ended_at) / maxf(dissolve_time, 0.001), 0.0, 1.0)
	var open := 1.0 - pow(1.0 - clampf(_time / NineTailsSkill.OPEN_TIME, 0.0, 1.0), 3.0)
	var count := 0
	if dissolve < 1.0:
		for index in NineTailsSkill.TAIL_COUNT:
			_place(count, index, open, dissolve)
			count += 1
	_mm.visible_instance_count = count
	ShaderParams.set_param(_node, &"game_time", _time)


func _place(slot: int, index: int, open: float, dissolve: float) -> void:
	var closed := (-_facing + Vector3.UP * 0.4).normalized()
	var dir := closed.lerp(NineTailsSkill.tail_dir(_facing, index), open).normalized()
	var basis := Basis.looking_at(dir, Vector3.UP)
	basis = Basis(basis.x, basis.y, basis.z * fan_length)
	_mm.set_instance_transform(slot, Transform3D(basis, NineTailsSkill.tail_root(_foot, _facing)))
	var phase := float(index) / float(NineTailsSkill.TAIL_COUNT) * 0.9
	_mm.set_instance_custom_data(slot, Color(lerpf(-0.8, 0.0, open), 0.0, dissolve, phase))


## A fireball: its head each frame, the forming ones smaller, with a short trail behind the flying ones.
func _shed_trail(delta: float) -> void:
	_trail_left -= delta
	var trail := _trail_left <= 0.0
	if trail:
		_trail_left = trail_gap
	for state in _skill.fireball_states():
		var flying: bool = state.flying
		_sprites.spawn(SkillSprites.KIND_GLOW, state.pos, Vector3.ZERO, ball_size if flying else forming_size, 0.05, _core_color)
		if trail and flying:
			_sprites.spawn(SkillSprites.KIND_SPARK, state.pos, Vector3.ZERO, trail_size, trail_life, _tip_color)


## A fireball touched an enemy: a burst and a few sparks.
func _on_hit(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, hit_burst_size, hit_burst_life, _tip_color)
	for i in hit_sparks:
		var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.4, 1.2), _rng.randf_range(-1.0, 1.0)) * 2.0
		_sprites.spawn(SkillSprites.KIND_SPARK, point, kick, spark_size, spark_life, _core_color, 3.0)


func _on_fizzle(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_GLOW, point, Vector3.ZERO, ball_size, hit_burst_life, _root_color)
