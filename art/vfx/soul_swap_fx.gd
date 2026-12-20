class_name SoulSwapFx
extends Node3D
## The soul, the string and the bursts of Soul Swap, drawn from a live SoulSwapSkill so the picture can never drift
## from the logic. The soul is a see-through copy of the commander's model in the pose it had at the cast, floating
## a little and standing on a small rune ring whose bright arc drains over the soul's time. A thin string of light
## runs from the soul to the commander, thinner the farther they are; from BLINK_FROM metres it blinks slowly (steady
## and dim with Reduce flashing), a warning that it is near snapping. On the second press the string swells into a
## band exactly as wide as the line that hits and a front runs along it from where the commander stood to the soul
## in line_time seconds, then it fades; a dim shape of the commander stays where it left for old_time seconds. The
## soul's burst is one ring wave that runs out to exactly the radius that hits, with a flash, a few sparks and
## a puff of light. The second press is the main beat (shake, flash light, hit stop); a burst by a snapped string or
## by the time running out is the same beat at weak_share of its strength. If the skill goes with no burst (the
## commander died or entered the town) the soul and the string fade out and nothing bursts. Time is game time, so it
## holds on Pause; flicker 0 (Reduce flashing) steadies the blink and the bands. Frees itself once the skill is
## gone and everything it drew is over.

const SKILL_ID := &"soul_swap"

@export var soul_material: ShaderMaterial = preload("res://art/materials/skill_soul_swap.tres")
@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_soul_swap_ring.tres")
@export var thread_material: ShaderMaterial = preload("res://art/materials/skill_soul_swap_thread.tres")
@export_group("Soul")
## Metres the soul floats above the ground, how far it rises and sinks, and how fast (radians a second).
@export var float_height := 0.08
@export var bob_height := 0.05
@export var bob_rate := 2.2
## Seconds the soul takes to become fully visible, and to fade out when the skill is cut with no burst.
@export var appear_time := 0.2
@export var vanish_time := 0.3
## Frames the skeleton of a copy is allowed to take its pose before it is stopped.
@export var settle_frames := 3
@export_group("Rune")
## Radius of the rune ring under the soul, how far its quad reaches past the line (a share of the radius, so the
## line is never cut by the quad's edge) and its lift off the ground (under the 0.05 of enemy markers).
@export var rune_radius := 0.9
@export_range(1.0, 1.5) var ring_margin := 1.2
@export var ring_lift := 0.03
@export_group("String")
## Metres above the ground the string runs at, and its half width at no distance and at the full reach.
@export var string_height := 0.6
@export var string_half_near := 0.08
@export var string_half_far := 0.03
## Metres from the soul from which the string blinks.
@export var blink_from := 12.0
## Metres under which the string is not drawn: commander and soul are on top of each other.
@export var string_min := 0.6
## How far the strip reaches past the band, as a share of the band's half width.
@export_range(1.0, 1.5) var strip_margin := 1.1
@export_group("Swap")
## Seconds the string takes to swell to the band, the front takes to run along the line, the band takes to fade
## after the front has arrived, and the dim shape of the commander takes to fade.
@export var swell_time := 0.06
@export var line_time := 0.15
@export var line_fade_time := 0.2
@export var old_time := 0.3
## Brightness of the dim shape when it starts (1 is the soul's own).
@export_range(0.0, 1.0) var old_strength := 0.7
## Seconds the string takes to fade when it snaps.
@export var snap_time := 0.25
@export_group("Burst")
## Seconds the wave takes to run out to the radius.
@export var wave_time := 0.3
## How far the wave's quad reaches past the radius, as a share of the radius.
@export_range(1.0, 1.5) var wave_margin := 1.15
## Share of the main beat a burst of a snapped string or of the time running out has.
@export_range(0.0, 1.0) var weak_share := 0.5
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.4
@export var cast_ring_life := 0.4
## Flash of the burst: height above the ground, size in metres and seconds.
@export var burst_height := 0.9
@export var burst_size := 2.4
@export var burst_life := 0.24
@export_range(0.0, 1.0) var reduced_core := 0.7
## Sparks of a burst, their size, life, outward speed and rise.
@export var spark_count := 14
@export var spark_size := 0.2
@export var spark_life := 0.45
@export var spark_speed := 4.5
@export var spark_lift := 1.5
## A wisp rises from the soul every wisp_gap seconds: size, life and rise speed.
@export var wisp_gap := 0.3
@export var wisp_size := 0.35
@export var wisp_life := 0.9
@export var wisp_rise := 0.7

var _skill: SoulSwapSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _time := 0.0
var _soul_point := Vector3.ZERO
var _width := 2.0
var _radius := 3.0
var _duration := 5.0
var _sprites: SkillSprites
var _soul_mat: ShaderMaterial
var _soul: Node3D
var _soul_age := 0.0
var _soul_skeletons: Array = []
var _soul_settle := 0
var _old: Node3D
var _old_mat: ShaderMaterial
var _old_skeletons: Array = []
var _old_settle := 0
var _old_age := 0.0
var _rune: MeshInstance3D
var _rune_mat: ShaderMaterial
var _wave: MeshInstance3D
var _wave_mat: ShaderMaterial
var _wave_age := -1.0
var _strip: MeshInstance3D
var _strip_mat: ShaderMaterial
## Seconds into the burst line, or -1 when there is none; the line's two ends.
var _line_age := -1.0
var _line_from := Vector3.ZERO
var _line_to := Vector3.ZERO
## Seconds since the string snapped, or -1.
var _snap_age := -1.0
## Seconds since the skill went with no burst, or -1.
var _vanish_age := -1.0
var _burst_done := false
var _wisp_clock := 0.0
var _glow := Color.WHITE
var _core := Color.WHITE
var _rng := RandomNumberGenerator.new()


## skill is the live SoulSwapSkill; feel plays the main beat; flicker is 1, or 0 to keep the flashes low.
func setup(skill: SoulSwapSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_soul_point = skill.soul_point()
	_width = skill.value(&"width")
	_radius = skill.value(&"radius")
	_duration = maxf(skill.effect_length(), 0.01)
	_rng.randomize()
	_soul_mat = soul_material.duplicate() as ShaderMaterial
	_soul_mat.set_shader_parameter(&"flicker", flicker)
	_soul_mat.set_shader_parameter(&"foot_y", _soul_point.y)
	_soul_mat.set_shader_parameter(&"fade", 0.0)
	_glow = ring_material.get_shader_parameter(&"ring_color")
	_core = soul_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_ground()
	_build_strip()
	_soul = _copy_model(_soul_mat, _soul_skeletons)
	_soul_settle = settle_frames
	skill.swapped.connect(_on_swapped)
	skill.soul_burst.connect(_on_soul_burst)
	var caster := skill.caster
	if caster != null and is_instance_valid(caster):
		InstantCastRing.play(_sprites, caster.global_position, cast_ring_size, cast_ring_life, _glow)
	_update()


## The rune ring under the soul and the wave of its burst: two flat quads, each with its own copy of the material.
func _build_ground() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	_rune_mat = ring_material.duplicate() as ShaderMaterial
	_rune_mat.set_shader_parameter(&"ring_m", rune_radius)
	_rune_mat.set_shader_parameter(&"half_m", rune_radius * ring_margin)
	_rune_mat.set_shader_parameter(&"fill", 1.0)
	_rune_mat.set_shader_parameter(&"flicker", _flicker)
	_rune = _flat_node("Rune", quad, _rune_mat)
	_rune.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rune_radius * ring_margin * 2.0),
			_soul_point + Vector3.UP * ring_lift)
	_wave_mat = ring_material.duplicate() as ShaderMaterial
	_wave_mat.set_shader_parameter(&"ring_m", _radius)
	_wave_mat.set_shader_parameter(&"half_m", _radius * wave_margin)
	_wave_mat.set_shader_parameter(&"fill", -1.0)
	_wave_mat.set_shader_parameter(&"wave", -1.0)
	_wave_mat.set_shader_parameter(&"flicker", _flicker)
	_wave = _flat_node("Wave", quad, _wave_mat)
	_wave.visible = false


## The strip the string and the burst line are drawn on: one flat quad from x 0 to 1 along the line and from
## z -0.5 to 0.5 across it, so UV.x is the share along the line and UV.y the share across it.
func _build_strip() -> void:
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0.0, 0.0, -0.5), Vector3(1.0, 0.0, -0.5), Vector3(1.0, 0.0, 0.5), Vector3(0.0, 0.0, 0.5)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_strip_mat = thread_material.duplicate() as ShaderMaterial
	_strip_mat.set_shader_parameter(&"quad_half_m", _width * 0.5 * strip_margin)
	_strip_mat.set_shader_parameter(&"flicker", _flicker)
	_strip = _flat_node("String", mesh, _strip_mat)
	_strip.visible = false


func _flat_node(node_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-400.0, -20.0, -400.0), Vector3(800.0, 60.0, 800.0))
	node.top_level = true
	add_child(node)
	return node


func _process(delta: float) -> void:
	_time += delta
	_soul_age += delta
	_sprites.advance(delta)
	_step_old(delta)
	_step_wave(delta)
	_step_line(delta)
	_settle_copies()
	if _is_alive():
		_update()
		_spawn_wisps(delta)
	else:
		_step_vanish(delta)
	if _is_finished():
		queue_free()


func _is_alive() -> bool:
	return not _burst_done and _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()


## True once the skill is gone and nothing it drew is left to show.
func _is_finished() -> bool:
	var alive := _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()
	if alive and not _burst_done:
		return false
	return _soul == null and _old == null and _wave_age < 0.0 and _line_age < 0.0 and _snap_age < 0.0 \
			and not _sprites.busy()


## True while the soul's copy of the commander stands.
func has_soul() -> bool:
	return _soul != null


## True while the dim shape of the commander stands at the place it left.
func has_old_shape() -> bool:
	return _old != null


## True while the string, the band of the burst line or its fade shows.
func shows_string() -> bool:
	return _strip != null and _strip.visible


## Puts the soul, the rune and the string where the skill is now.
func _update() -> void:
	if _soul != null:
		var appear := clampf(_soul_age / maxf(appear_time, 0.001), 0.0, 1.0)
		_soul_mat.set_shader_parameter(&"fade", appear)
		_soul_mat.set_shader_parameter(&"game_time", _time)
		_soul.global_position = _soul_point + Vector3.UP * (float_height + bob_height * sin(_time * bob_rate))
	var left := _skill.time_left() / _duration
	_rune_mat.set_shader_parameter(&"fill", clampf(left, 0.0, 1.0))
	_rune_mat.set_shader_parameter(&"game_time", _time)
	_update_string()


## The thin string from the commander to the soul; it is the burst line once the second press has come.
func _update_string() -> void:
	if _line_age >= 0.0 or _snap_age >= 0.0:
		return
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		_strip.visible = false
		return
	var from := caster.global_position
	var reach := Vector3(_soul_point.x - from.x, 0.0, _soul_point.z - from.z).length()
	if reach < string_min:
		_strip.visible = false
		return
	var share := clampf(reach / SoulSwapSkill.MAX_STRING, 0.0, 1.0)
	_place_strip(from, _soul_point, lerpf(string_half_near, string_half_far, share), string_height)
	_strip_mat.set_shader_parameter(&"swell", 0.0)
	_strip_mat.set_shader_parameter(&"reveal", 1.0)
	_strip_mat.set_shader_parameter(&"fade", 1.0)
	_strip_mat.set_shader_parameter(&"blink", 1.0 if reach >= blink_from else 0.0)
	_strip_mat.set_shader_parameter(&"game_time", _time)


## Lays the strip from from to to, half_m metres of it showing either side of the line, height above the ground
## of from's floor.
func _place_strip(from: Vector3, to: Vector3, half_m: float, height: float) -> void:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var length := flat.length()
	if length < 0.01:
		_strip.visible = false
		return
	var dir := flat / length
	var across := Vector3(-dir.z, 0.0, dir.x)
	var basis := Basis(dir * length, Vector3.UP, across * (_width * 0.5 * strip_margin * 2.0))
	_strip.global_transform = Transform3D(basis, Vector3(from.x, _soul_point.y + height, from.z))
	_strip.visible = true
	_strip_mat.set_shader_parameter(&"length_m", length)
	_strip_mat.set_shader_parameter(&"half_m", half_m)


## The second press took: copy the commander where it stands (the move comes right after this), start the line.
func _on_swapped(from: Vector3, to: Vector3, _landing: Vector3, moved: bool) -> void:
	if moved:
		_old_mat = soul_material.duplicate() as ShaderMaterial
		_old_mat.set_shader_parameter(&"flicker", _flicker)
		_old_mat.set_shader_parameter(&"foot_y", from.y)
		_old_mat.set_shader_parameter(&"fade", old_strength)
		_old = _copy_model(_old_mat, _old_skeletons)
		_old_settle = settle_frames
		_old_age = 0.0
	_line_from = from
	_line_to = to
	_line_age = 0.0
	_strip_mat.set_shader_parameter(&"blink", 0.0)
	_step_line(0.0)


## The soul burst: the soul and the rune go, the wave runs out, the beat plays.
func _on_soul_burst(point: Vector3, weak: bool) -> void:
	_burst_done = true
	_free_soul()
	_rune.visible = false
	_wave_age = 0.0
	_wave.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _radius * wave_margin * 2.0), point + Vector3.UP * ring_lift)
	_wave.visible = true
	_write_wave()
	var middle := point + Vector3.UP * burst_height
	_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, burst_size, burst_life, _core)
	_throw_sparks(middle)
	if weak and _line_age < 0.0:
		_snap_age = 0.0
	if _feel == null:
		return
	var share := weak_share if weak else 1.0
	_feel.play_flash(SKILL_ID, middle, _tier, 0.5 * share)
	_feel.play_shake(SKILL_ID, _tier, share)
	_feel.play_hit_stop(_tier, share)


func _write_wave() -> void:
	_wave_mat.set_shader_parameter(&"wave", clampf(_wave_age / maxf(wave_time, 0.001), 0.0, 1.0))
	_wave_mat.set_shader_parameter(&"game_time", _time)


func _step_wave(delta: float) -> void:
	if _wave_age < 0.0:
		return
	_wave_age += delta
	if _wave_age >= wave_time:
		_wave_age = -1.0
		_wave.visible = false
		return
	_write_wave()


## The burst line: swells to the band, the front runs along it, then it fades. A snapped string only fades.
func _step_line(delta: float) -> void:
	if _snap_age >= 0.0:
		_step_snap(delta)
		return
	if _line_age < 0.0:
		return
	_line_age += delta
	if _line_age >= line_time + line_fade_time:
		_line_age = -1.0
		_strip.visible = false
		return
	var swell := clampf(_line_age / maxf(swell_time, 0.001), 0.0, 1.0)
	var half := lerpf(string_half_near, _width * 0.5, swell)
	_place_strip(_line_from, _line_to, half, lerpf(string_height, ring_lift, swell))
	_strip_mat.set_shader_parameter(&"swell", swell)
	_strip_mat.set_shader_parameter(&"reveal", clampf(_line_age / maxf(line_time, 0.001), 0.0, 1.0))
	_strip_mat.set_shader_parameter(&"fade", 1.0 - clampf((_line_age - line_time) / maxf(line_fade_time, 0.001), 0.0, 1.0))
	_strip_mat.set_shader_parameter(&"game_time", _time)


func _step_snap(delta: float) -> void:
	_snap_age += delta
	if _snap_age >= snap_time:
		_snap_age = -1.0
		_strip.visible = false
		return
	_strip_mat.set_shader_parameter(&"fade", 1.0 - _snap_age / maxf(snap_time, 0.001))
	_strip_mat.set_shader_parameter(&"blink", 0.0)


## The skill went with no burst: the soul fades out where it stands and the string and rune go at once.
func _step_vanish(delta: float) -> void:
	if _burst_done:
		return
	_rune.visible = false
	if _line_age < 0.0:
		_strip.visible = false
	if _soul == null:
		return
	_vanish_age = maxf(_vanish_age, 0.0) + delta
	if _vanish_age >= vanish_time:
		_free_soul()
		return
	_soul_mat.set_shader_parameter(&"fade", 1.0 - _vanish_age / maxf(vanish_time, 0.001))


## The dim shape of the commander fades out where it left.
func _step_old(delta: float) -> void:
	if _old == null:
		return
	_old_age += delta
	if _old_age >= old_time:
		_free_copy(_old)
		_old = null
		return
	_old_mat.set_shader_parameter(&"fade", old_strength * (1.0 - _old_age / maxf(old_time, 0.001)))
	_old_mat.set_shader_parameter(&"game_time", _time)


## A wisp of light rises off the soul now and then.
func _spawn_wisps(delta: float) -> void:
	if _soul == null:
		return
	_wisp_clock += delta
	if _wisp_clock < wisp_gap:
		return
	_wisp_clock = 0.0
	var angle := _rng.randf() * TAU
	var at := _soul_point + Vector3(cos(angle), 0.2, sin(angle)) * (rune_radius * 0.6)
	_sprites.spawn(SkillSprites.KIND_GLOW, at, Vector3.UP * wisp_rise, wisp_size, wisp_life, _glow)


func _throw_sparks(point: Vector3) -> void:
	for i in spark_count:
		var angle := _rng.randf() * TAU
		var speed := spark_speed * _rng.randf_range(0.5, 1.0)
		var vel := Vector3(cos(angle) * speed, spark_lift * _rng.randf_range(0.2, 1.0), sin(angle) * speed)
		_sprites.spawn(SkillSprites.KIND_SPARK, point, vel, spark_size, spark_life, _glow, 2.0, 4.0)


## A copy of the commander's model in the pose it has now: only the meshes and the skeleton, no scripts, players or
## modifiers, so nothing poses it back to idle. Every bone takes the pose once and its skeleton is stopped a few
## frames later. material goes over every mesh; the skeletons are added to skeletons. Null when there is no model.
func _copy_model(material: ShaderMaterial, skeletons: Array) -> Node3D:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return null
	var model := caster.find_child("Model", true, false) as Node3D
	if model == null:
		return null
	var ghost := model.duplicate(0) as Node3D
	ghost.name = "SoulSwapGhost"
	ghost.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in ghost.find_children("*", "AnimationMixer", true, false) + ghost.find_children("*", "SkeletonModifier3D", true, false):
		node.get_parent().remove_child(node)
		node.free()
	add_child(ghost)
	ghost.global_transform = model.global_transform
	skeletons.append_array(_copy_pose(model, ghost))
	for mesh: MeshInstance3D in ghost.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
		mesh.material_overlay = null
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ghost


## Gives every skeleton under to the bone poses of the matching skeleton under from; returns the copies.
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


## Stops the skeletons of the copies a few frames after the pose was given, so nothing of them runs any more.
func _settle_copies() -> void:
	if _soul_settle > 0:
		_soul_settle -= 1
		if _soul_settle == 0:
			_stop_skeletons(_soul_skeletons)
	if _old_settle > 0:
		_old_settle -= 1
		if _old_settle == 0:
			_stop_skeletons(_old_skeletons)


func _stop_skeletons(skeletons: Array) -> void:
	for skeleton: Skeleton3D in skeletons:
		if is_instance_valid(skeleton):
			skeleton.process_mode = Node.PROCESS_MODE_DISABLED


func _free_soul() -> void:
	_free_copy(_soul)
	_soul = null


func _free_copy(ghost: Node3D) -> void:
	if ghost != null and is_instance_valid(ghost):
		ghost.queue_free()
