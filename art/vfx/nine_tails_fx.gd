class_name NineTailsFx
extends Node3D
## The tails and fireballs of Nine Tails, drawn and heard from a live NineTailsSkill so neither can drift from
## the logic. Nine tails are one curved ribbon mesh in a multimesh, rooted at the fox's hips behind its back
## and bent, waved and lit by the shader from per-instance data (art/shaders/skill_nine_tails.gdshader): no
## bones, no clip. They open into a fan one after another, fire running up each from root to tip, and wave out
## of step the whole time. Fire gathers at a tip as its fireball forms there, and the tail flicks as it lets
## go. The fireballs are one multimesh of camera-facing flames (skill_nine_tails_ball.gdshader): a white-yellow
## core, an orange shell and a tail along the flight; for the first moments each swings out to its tail's side,
## so the volley spreads in curves. Where one touches an enemy it breaks into sparks of fire. When the time is
## up the tails lose their light one after another and go to embers. The cast opens a thin ring under the
## feet. Time is game time, so it holds on Pause; flicker 0 (Reduce flashing) keeps the flames calmer. Frees
## itself once every tail and sprite has gone.

const SKILL_ID := &"nine_tails"
## Most fireballs drawn at once.
const BALLS := 48

@export var tail_material: ShaderMaterial = preload("res://art/materials/skill_nine_tails.tres")
## Segments along the ribbon: enough that a bent tail looks smooth.
@export var ribbon_segments := 32
@export var ball_material: ShaderMaterial = preload("res://art/materials/skill_nine_tails_ball.tres")
@export var burn_sound: AudioStream = preload("res://audio/sfx/skills/tails_burn.ogg")
@export var burn_volume_db := -18.0
@export_group("Fan")
## Seconds between two tails opening and each takes to open, and between two going out at the end.
@export var open_gap := 0.03
@export var open_time := 0.22
@export var fade_gap := 0.06
## Seconds of the flick after a tail lets a fireball go.
@export var flick_time := 0.22
## A fireball in flight: metres of flame behind it, metres it swings out to its tail's side, and the seconds
## in which it swings out and back.
@export var flame_length := 1.2
@export var swing_reach := 0.7
@export var swing_time := 0.45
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
var _balls: MultiMesh
## Fx seconds at which each tail's fireball began to form and last left (-10 before any).
var _formed_at: Array[float] = []
var _flicked_at: Array[float] = []
var _ember_left := 0.0
var _burn: AudioStreamPlayer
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
	_build_balls(flicker)
	_start_burn()
	for i in NineTailsSkill.TAIL_COUNT:
		_formed_at.append(-10.0)
		_flicked_at.append(-10.0)
	skill.fireball_formed.connect(_on_formed)
	skill.fireball_hit.connect(_on_hit)
	skill.fireball_fizzled.connect(_on_fizzle)
	skill.fireball_launched.connect(_on_launched)
	_remember()
	InstantCastRing.play(_sprites, _foot, cast_ring_size, cast_ring_life, _root_color)
	_update()


func _build_tails() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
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


func _build_balls(flicker: float) -> void:
	ball_material = ball_material.duplicate() as ShaderMaterial
	ball_material.set_shader_parameter(&"flicker", flicker)
	_balls = MultiMesh.new()
	_balls.transform_format = MultiMesh.TRANSFORM_3D
	_balls.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_balls.mesh = quad
	_balls.instance_count = BALLS
	_balls.visible_instance_count = 0
	_balls.custom_aabb = _mm.custom_aabb
	var node := MultiMeshInstance3D.new()
	node.name = "Fireballs"
	node.multimesh = _balls
	node.material_override = ball_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	node.global_transform = Transform3D.IDENTITY


func _start_burn() -> void:
	var stream := burn_sound.duplicate() as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	_burn = AudioStreamPlayer.new()
	_burn.stream = stream
	_burn.bus = &"SFX"
	_burn.volume_db = burn_volume_db
	_burn.autoplay = true
	add_child(_burn)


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
	if _ended_at >= 0.0:
		_go_out(delta)
	_draw_balls(alive)
	if not alive and _ended_at >= 0.0 and _time - _ended_at >= _out_time() and not _sprites.busy():
		queue_free()


## Seconds from the end until the last tail has gone.
func _out_time() -> float:
	return dissolve_time + fade_gap * float(NineTailsSkill.TAIL_COUNT - 1)


## How far tail index has gone out, 0 to 1.
func _gone(index: int) -> float:
	if _ended_at < 0.0:
		return 0.0
	return clampf((_time - _ended_at - fade_gap * float(index)) / maxf(dissolve_time, 0.001), 0.0, 1.0)


## The tails going out: embers lift off each as it goes, and the flames die down.
func _go_out(delta: float) -> void:
	if _burn != null and _burn.playing:
		_burn.stop()
		EventBus.skill_moment.emit(SKILL_ID, &"end", _foot)
	_ember_left -= delta
	if _ember_left > 0.0:
		return
	_ember_left = 0.03
	for index in NineTailsSkill.TAIL_COUNT:
		var gone := _gone(index)
		if gone <= 0.0 or gone >= 1.0:
			continue
		var root := NineTailsSkill.tail_root(_foot, _facing)
		var at := root.lerp(NineTailsSkill.tail_tip(_foot, _facing, index), gone)
		var drift := -_facing * 0.8 + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.3, 1.2), _rng.randf_range(-0.4, 0.4))
		_sprites.spawn(SkillSprites.KIND_SPARK, at, drift, spark_size * 0.6, 0.35, _tip_color, 1.0)


## The caster's place and the way the fan hangs, when it is still there.
func _remember() -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	_foot = caster.global_position
	_facing = _skill.fan_facing()


## Lays out the tails in the multimesh.
func _update() -> void:
	var count := 0
	for index in NineTailsSkill.TAIL_COUNT:
		if _gone(index) < 1.0:
			_place(count, index)
			count += 1
	_mm.visible_instance_count = count
	ShaderParams.set_param(_node, &"game_time", _time)


func _place(slot: int, index: int) -> void:
	var into := clampf((_time - open_gap * float(index)) / maxf(open_time, 0.001), 0.0, 1.0)
	var open := 1.0 - pow(1.0 - into, 3.0)
	var closed := (-_facing + Vector3.UP * 0.4).normalized()
	var dir := closed.lerp(NineTailsSkill.tail_dir(_facing, index), open).normalized()
	var basis := Basis.looking_at(dir, Vector3.UP)
	basis = Basis(basis.x, basis.y, basis.z * fan_length)
	_mm.set_instance_transform(slot, Transform3D(basis, NineTailsSkill.tail_root(_foot, _facing)))
	var phase := float(index) / float(NineTailsSkill.TAIL_COUNT) * 0.9
	var since := (_time - _flicked_at[index]) / maxf(flick_time, 0.001)
	var flick := 1.0 - since if since >= 0.0 and since < 1.0 else 0.0
	var side := 1.0 if index < NineTailsSkill.TAIL_COUNT / 2 else -1.0
	_mm.set_instance_custom_data(slot, Color(lerpf(-0.8, 0.0, open) + flick * 0.25, flick * flick * 0.5 * side, _gone(index), phase))
	var gathered := 0.0
	if _formed_at[index] > _flicked_at[index]:
		gathered = clampf((_time - _formed_at[index]) / NineTailsSkill.LAUNCH_DELAY, 0.0, 1.0)
	var woken := clampf((_time - open_gap * float(index)) / (open_time * 1.4), 0.0, 1.0)
	_mm.set_instance_color(slot, Color(woken, gathered, flick, 1.0))


## Sparks behind every flying fireball and swirling round every one still forming.
func _shed_trail(delta: float) -> void:
	_trail_left -= delta
	if _trail_left > 0.0 or _skill == null or not is_instance_valid(_skill):
		return
	_trail_left = trail_gap
	for state in _skill.fireball_states():
		var at := _shown_at(state)
		if state.flying:
			if _rng.randf() < 0.5:
				var drift := Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.0, 0.9), _rng.randf_range(-0.5, 0.5))
				_sprites.spawn(SkillSprites.KIND_SPARK, at, drift, trail_size * 0.5, trail_life * 1.8, _tip_color, 2.0)
		else:
			_sprites.spawn_spiral(SkillSprites.KIND_SPARK, at, null, 0.3, _rng.randf() * TAU, 16.0, -1.6, 0.0,
					_rng.randf_range(-0.15, 0.15), 0.0, trail_size * 0.45, 0.16, _core_color)


## Where a fireball is drawn: a flying one swings out to its tail's side for a moment, then meets its path.
func _shown_at(state: Dictionary) -> Vector3:
	var at: Vector3 = state.pos
	if not state.flying:
		return at
	var share := clampf(float(state.age) / maxf(swing_time, 0.001), 0.0, 1.0)
	var side := (state.dir as Vector3).cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var spread := float(int(state.tail) - NineTailsSkill.TAIL_COUNT / 2) / float(NineTailsSkill.TAIL_COUNT / 2)
	return at + (side * spread * swing_reach + Vector3.UP * absf(spread) * swing_reach * 0.4) * sin(share * PI)


## Writes every fireball of the skill to the multimesh.
func _draw_balls(alive: bool) -> void:
	var count := 0
	if alive:
		for state in _skill.fireball_states():
			if count >= BALLS:
				break
			var tail := int(state.tail)
			var at := _shown_at(state)
			var dir: Vector3 = state.dir
			var width := ball_size
			var long := flame_length
			var formed := 1.0
			if state.flying:
				long *= clampf(float(state.age) / 0.12, 0.2, 1.0)
				# The flame follows the curve the ball is drawn on.
				var before := state.duplicate()
				before.age = maxf(float(state.age) - 0.03, 0.0)
				before.pos = (state.pos as Vector3) - dir * NineTailsSkill.FIREBALL_SPEED * 0.03
				var way := at - _shown_at(before)
				if not way.is_zero_approx():
					dir = way.normalized()
			else:
				formed = clampf((_time - _formed_at[tail]) / NineTailsSkill.LAUNCH_DELAY, 0.15, 1.0)
				width = forming_size * (0.5 + formed)
				long = 0.12
				dir = Vector3.UP
			var side := dir.cross(Vector3.UP)
			side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
			var basis := Basis(dir * long, side * width, dir.cross(side).normalized())
			_balls.set_instance_transform(count, Transform3D(basis, at))
			_balls.set_instance_custom_data(count, Color(fmod(float(tail) * 0.618, 1.0), formed, 0.0, 0.0))
			count += 1
	_balls.visible_instance_count = count
	ball_material.set_shader_parameter(&"game_time", _time)


func _on_formed(tail: int, _point: Vector3) -> void:
	_formed_at[tail] = _time


## A fireball touched an enemy: a burst and a few sparks.
func _on_hit(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, hit_burst_size, hit_burst_life, _tip_color)
	for i in hit_sparks:
		var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.4, 1.2), _rng.randf_range(-1.0, 1.0)) * 2.0
		_sprites.spawn(SkillSprites.KIND_SPARK, point, kick, spark_size, spark_life, _core_color, 3.0)
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, point, kick * 0.8, spark_size * 0.5, spark_life * 1.6, _tip_color, 2.0, 6.0)


## The tail whose fireball formed longest ago and has not flicked since is the one that let go.
func _on_launched(_point: Vector3) -> void:
	var oldest := -1
	for i in NineTailsSkill.TAIL_COUNT:
		if _formed_at[i] > _flicked_at[i] and (oldest < 0 or _formed_at[i] < _formed_at[oldest]):
			oldest = i
	if oldest >= 0:
		_flicked_at[oldest] = _time


func _on_fizzle(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_GLOW, point, Vector3.ZERO, ball_size, hit_burst_life, _root_color)
