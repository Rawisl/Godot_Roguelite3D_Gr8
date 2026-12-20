class_name NineTailsFx
extends Node3D
## The tails of Nine Tails, drawn from a live NineTailsSkill so the picture can never drift from the logic.
## Nine tails are one curved ribbon mesh in a multimesh, rooted at the fox's hips behind its back and bent,
## swayed and stretched by the shader from per-instance data (art/shaders/skill_nine_tails.gdshader): no
## bones, no clip. They open into a fan behind the back, swaying out of step. A tail about to stab draws back
## for a short beat, then shoots out along its strip, its tip exactly range metres from where the caster
## stood at that stab, and dissolves from the root after it, so the tails still in the fan count the stabs
## left. The ninth is twice as wide and sweeps the cone from one edge to the other; only it shakes the
## camera, flashes light and stops the game for a moment. A hit makes a small spark on the enemy. When the
## ninth dissolves, fur-like motes drift down over the cone. A cut skill dissolves the tails it never
## sent. The cast opens a thin ring under the feet. Time is game time, so it holds on Pause; flicker 0
## (Reduce flashing) keeps the core still. Frees itself once every tail and sprite has gone.

const SKILL_ID := &"nine_tails"
## The slot of the fan the ninth tail takes: the middle one.
const FINAL_SLOT := 4

@export var tail_material: ShaderMaterial = preload("res://art/materials/skill_nine_tails.tres")
## Segments along the ribbon: enough that a bent tail looks smooth.
@export var ribbon_segments := 32
@export_group("Fan")
## Where the tails hang: metres behind the caster's centre and above its feet, and the half spread of the
## fan in degrees and how far it tilts up.
@export var root_back := 0.35
@export var root_height := 0.7
@export_range(0.0, 90.0) var fan_half_degrees := 75.0
@export_range(0.0, 60.0) var fan_pitch_degrees := 25.0
## Length of the stretched ribbon before it is set to a strip, in metres (the shader folds it to rest_length).
@export var fan_length := 7.0
@export_group("Stab")
## Seconds a tail draws back before it stabs, and how far (reach below 0 shortens it).
@export var pull_time := 0.12
@export_range(-1.0, 0.0) var pull_reach := -0.7
@export var pull_bend := 0.9
## Seconds a tail takes to shoot out, to stay at full length, and to dissolve.
@export var reach_time := 0.08
@export var hold_time := 0.06
@export var dissolve_time := 0.3
## The ninth tail: seconds to sweep from one edge of the cone to the other, to stay, and to dissolve.
@export var sweep_time := 0.2
@export var final_hold_time := 0.1
@export var final_dissolve_time := 0.4
## Seconds the tails a cut skill never sent take to dissolve.
@export var cut_dissolve_time := 0.25
## Height above the ground the tips travel at, in metres.
@export var tip_height := 0.8
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## A hit: size of its burst, sparks on it, and the most enemies a stab marks (the ninth marks hit_marks_final).
@export var hit_burst_size := 1.2
@export var hit_burst_life := 0.2
@export var hit_sparks := 2
@export var hit_marks := 4
@export var hit_marks_final := 6
@export var hit_height := 0.9
## The spark at the tip of a stab.
@export var tip_spark_size := 0.5
@export var tip_spark_life := 0.15
## Fur motes at the end: how many, their size and the seconds they drift.
@export var fur_count := 20
@export var fur_size := 0.22
@export var fur_life := 0.8

var _skill: NineTailsSkill
var _feel: SkillFeelFx
var _tier := 0
var _range := 7.0
var _time := 0.0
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
## One entry per tail: {start (fx seconds the stab began, -1 before), origin, dir, tip, cut (fx seconds the
## cut began, -1 when not), gone}.
var _tails: Array[Dictionary] = []
var _fur_done := false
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


## Where slot (0 at the caster's left, TAIL_COUNT - 1 at its right) of the fan sits for tail index: the ninth
## takes the middle slot and the others fill the rest in the order they stab.
static func slot_of(index: int) -> int:
	if index >= NineTailsSkill.STAB_COUNT:
		return FINAL_SLOT
	return index if index < FINAL_SLOT else index + 1


## skill is the live NineTailsSkill; feel plays the main beat; flicker is 1, or 0 to keep the core still.
func setup(skill: NineTailsSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_range = skill.value(&"range")
	_rng.randomize()
	_material = tail_material.duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"half_width", skill.value(&"width") * 0.5)
	_material.set_shader_parameter(&"flicker", flicker)
	_root_color = _material.get_shader_parameter(&"root_color")
	_tip_color = _material.get_shader_parameter(&"tip_color")
	_core_color = _material.get_shader_parameter(&"core_color")
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_tails()
	for i in NineTailsSkill.TAIL_COUNT:
		_tails.append({"start": -1.0, "origin": Vector3.ZERO, "dir": Vector3.FORWARD, "tip": Vector3.ZERO, "cut": -1.0, "gone": false})
	skill.stab.connect(_on_stab)
	skill.final_sweep.connect(_on_final)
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
	else:
		_cut_unsent()
	_update()
	_spawn_fur()
	if not alive and _all_gone() and not _sprites.busy():
		queue_free()


## The caster's place and look, when it is still there.
func _remember() -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	_foot = caster.global_position
	var aim: Variant = caster.get(&"aim_dir")
	if aim is Vector3 and not Vector3((aim as Vector3).x, 0.0, (aim as Vector3).z).is_zero_approx():
		_facing = Vector3((aim as Vector3).x, 0.0, (aim as Vector3).z).normalized()


## The skill is gone: tails it never sent start to dissolve where they hang.
func _cut_unsent() -> void:
	for tail in _tails:
		if float(tail.start) < 0.0 and float(tail.cut) < 0.0:
			tail.cut = _time


func _all_gone() -> bool:
	return _tails.all(func(tail: Dictionary) -> bool: return tail.gone)


## Lays out every tail that is still showing in the multimesh.
func _update() -> void:
	var count := 0
	for index in _tails.size():
		var tail := _tails[index]
		if tail.gone:
			continue
		var pose := _pose(index, tail)
		if tail.gone:
			continue
		_place(count, index, pose)
		count += 1
	_mm.visible_instance_count = count
	ShaderParams.set_param(_node, &"game_time", _time)


## How tail index looks now: {dir, length, reach, bend, dissolve}; marks the tail gone when it has dissolved.
func _pose(index: int, tail: Dictionary) -> Dictionary:
	var root := _root()
	var fan := _fan_dir(index)
	var open := 1.0 - pow(1.0 - clampf(_time / NineTailsSkill.OPEN_TIME, 0.0, 1.0), 3.0)
	var pose := {"dir": fan, "length": fan_length, "reach": lerpf(-0.8, 0.0, open), "bend": 0.0, "dissolve": 0.0}
	if float(tail.cut) >= 0.0:
		pose.dissolve = (_time - float(tail.cut)) / maxf(cut_dissolve_time, 0.001)
	elif float(tail.start) < 0.0:
		_draw_back(index, pose)
	else:
		_shoot(index, tail, root, fan, pose)
	if float(pose.dissolve) >= 1.0:
		tail.gone = true
	return pose


## A tail whose stab is near draws back and curls; before that it hangs in the fan.
func _draw_back(index: int, pose: Dictionary) -> void:
	var share := (_time - (NineTailsSkill.stab_time(index) - pull_time)) / maxf(pull_time, 0.001)
	if share <= 0.0:
		return
	var eased := smoothstep(0.0, 1.0, clampf(share, 0.0, 1.0))
	pose.reach = lerpf(float(pose.reach), pull_reach, eased)
	pose.bend = (pull_bend if index % 2 == 0 else -pull_bend) * eased


## A tail that has stabbed: it shoots out to its tip, holds, then dissolves from the root.
func _shoot(index: int, tail: Dictionary, root: Vector3, fan: Vector3, pose: Dictionary) -> void:
	var since := _time - float(tail.start)
	var out := clampf(since / maxf(reach_time, 0.001), 0.0, 1.0)
	var is_final := index >= NineTailsSkill.STAB_COUNT
	var tip: Vector3 = tail.tip
	var sweep := 0.0
	if is_final:
		sweep = smoothstep(0.0, 1.0, clampf(since / maxf(sweep_time, 0.001), 0.0, 1.0))
		var half := deg_to_rad(NineTailsSkill.CONE_DEG) * 0.5
		var way := (tail.dir as Vector3).rotated(Vector3.UP, lerpf(half, -half, sweep))
		tip = (tail.origin as Vector3) + way * _range + Vector3.UP * tip_height
	var to_tip := tip - root
	var length := to_tip.length()
	var aim := to_tip / length if length > 0.01 else fan
	var blend := smoothstep(0.0, 1.0, out)
	pose.dir = fan.lerp(aim, blend).normalized()
	pose.length = lerpf(fan_length, length, blend)
	pose.reach = lerpf(pull_reach, 1.0, 1.0 - pow(1.0 - out, 3.0))
	# The ninth trails a curve while it sweeps; it is straight where it ends, so the tip sits on the arc.
	pose.bend = 0.6 * (1.0 - sweep) if is_final else 0.0
	var fade_from := (sweep_time + final_hold_time) if is_final else (reach_time + hold_time)
	var fade_time := final_dissolve_time if is_final else dissolve_time
	pose.dissolve = clampf((since - fade_from) / maxf(fade_time, 0.001), 0.0, 1.0)


func _place(slot: int, index: int, pose: Dictionary) -> void:
	var dir: Vector3 = pose.dir
	var basis := Basis.looking_at(dir, Vector3.UP)
	basis = Basis(basis.x, basis.y, basis.z * float(pose.length))
	_mm.set_instance_transform(slot, Transform3D(basis, _root()))
	var phase := float(index) / float(NineTailsSkill.TAIL_COUNT) * 0.9
	var wide := 1.0 if index >= NineTailsSkill.STAB_COUNT else 0.0
	_mm.set_instance_custom_data(slot, Color(float(pose.reach), float(pose.bend), float(pose.dissolve), phase + wide))


## Where the tails grow: behind the caster's back at hip height.
func _root() -> Vector3:
	return _foot - _facing * root_back + Vector3.UP * root_height


## Where tail index points while it hangs: back and up, spread across the fan as it opens.
func _fan_dir(index: int) -> Vector3:
	var open := 1.0 - pow(1.0 - clampf(_time / NineTailsSkill.OPEN_TIME, 0.0, 1.0), 3.0)
	var share := float(slot_of(index)) / float(NineTailsSkill.TAIL_COUNT - 1)
	var yaw := lerpf(deg_to_rad(fan_half_degrees), -deg_to_rad(fan_half_degrees), share) * open
	var pitch := deg_to_rad(fan_pitch_degrees)
	var back := (-_facing).rotated(Vector3.UP, yaw)
	return (back * cos(pitch) + Vector3.UP * sin(pitch)).normalized()


## A stab landed: tail index shoots out along its strip and a small spark marks each enemy it touched.
func _on_stab(index: int, origin: Vector3, dir: Vector3, hit_points: PackedVector3Array) -> void:
	var tail := _tails[index]
	tail.start = _time
	tail.origin = origin
	tail.dir = dir
	tail.tip = origin + dir * _range + Vector3.UP * tip_height
	_sprites.spawn(SkillSprites.KIND_SPARK, tail.tip, Vector3.ZERO, tip_spark_size, tip_spark_life, _core_color)
	_mark_hits(hit_points, hit_marks)


## The ninth tail: it sweeps the cone, the one main beat of the cast.
func _on_final(origin: Vector3, dir: Vector3, hit_points: PackedVector3Array) -> void:
	var tail := _tails[NineTailsSkill.STAB_COUNT]
	tail.start = _time
	tail.origin = origin
	tail.dir = dir
	tail.tip = origin + dir * _range + Vector3.UP * tip_height
	_mark_hits(hit_points, hit_marks_final)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, origin + dir * _range * 0.5 + Vector3.UP * hit_height, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## A burst and a few sparks on up to most of the enemies a stab touched.
func _mark_hits(points: PackedVector3Array, most: int) -> void:
	for i in mini(points.size(), most):
		var at := points[i] + Vector3.UP * hit_height
		_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, hit_burst_size, hit_burst_life, _tip_color)
		for spark in hit_sparks:
			var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.4, 1.2), _rng.randf_range(-1.0, 1.0)) * 2.0
			_sprites.spawn(SkillSprites.KIND_SPARK, at, kick, tip_spark_size * 0.6, tip_spark_life, _core_color, 3.0)


## When the ninth tail starts to dissolve, fur-like motes drift down over the cone.
func _spawn_fur() -> void:
	if _fur_done:
		return
	var tail := _tails[NineTailsSkill.STAB_COUNT]
	if float(tail.start) < 0.0 or _time < float(tail.start) + sweep_time + final_hold_time:
		return
	_fur_done = true
	var half := deg_to_rad(NineTailsSkill.CONE_DEG) * 0.5
	for i in fur_count:
		var way := (tail.dir as Vector3).rotated(Vector3.UP, _rng.randf_range(-half, half))
		var at := (tail.origin as Vector3) + way * _rng.randf_range(1.0, _range) + Vector3.UP * _rng.randf_range(0.6, 1.6)
		var drift := Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.0, 0.4), _rng.randf_range(-0.3, 0.3))
		_sprites.spawn(SkillSprites.KIND_GLOW, at, drift, fur_size * _rng.randf_range(0.6, 1.2), fur_life * _rng.randf_range(0.7, 1.0),
				_tip_color if _rng.randf() < 0.5 else _root_color, 1.0, 0.5)
