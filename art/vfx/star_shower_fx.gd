class_name StarShowerFx
extends Node3D
## The stars of Star Shower, drawn and heard from a live StarShowerSkill so neither can drift from the logic. A
## circle of runes and star marks opens under the commander (only the start of the cast). One thin ring on the
## ground, whose outer edge is exactly the radius that is hurt, shows from the cast until a moment after the last
## star. Each star_marked signal opens a small rune on the spot, lights a star in the air and starts it down with
## a ting; the stars are one MultiMesh of long white diamonds with a second, wider blue one round each for the
## energy and violet dust behind, all on the same slant and ending with their head exactly on the spot, drawing
## tight just before. star_landed is the hit: a star of sharp rays and a wave (skill_star_shower_burst.gdshader),
## small pieces thrown up and the trail dying along its own line. The last star is larger, its trail longer with
## dust winding round it, and its burst two rings as wide as the whole ring; only it gives the main beat (flash,
## camera shake, hit stop, once). Time is game time, so it holds on Pause; flicker 0 (Reduce flashing) keeps the
## glints still and lowers the core. A cut skill takes the picture away once its marked stars have landed. Frees
## itself once everything has gone.

const SKILL_ID := &"star_shower"
## The reach of a ring sprite is this share of half its size (see skill_sprite.gdshader).
const RING_RUN := 0.95
## The last star against the others: how much longer and wider.
const LAST_LENGTH := 1.6
const LAST_WIDTH := 1.8

@export var star_material: ShaderMaterial = preload("res://art/materials/skill_star_shower.tres")
@export var mark_material: ShaderMaterial = preload("res://art/materials/skill_star_shower_mark.tres")
@export var band_material: ShaderMaterial = preload("res://art/materials/skill_star_shower_band.tres")
@export var burst_material: ShaderMaterial = preload("res://art/materials/skill_star_shower_burst.tres")
@export var circle_material: ShaderMaterial = preload("res://art/materials/skill_star_shower_circle.tres")
## The circle under the commander, metres across.
@export var circle_size := 3.0
## Seconds the burst of a star and of the last one last on the floor, and the seconds its trail takes to die.
@export var burst_life := 0.38
@export var last_burst_life := 0.75
@export var trail_die_time := 0.16
## Violet dust behind a falling star: seconds between two specks a star.
@export var dust_gap := 0.05
@export_group("Stars")
## Length of a small star in metres (head to the end of its tail) and its half width.
@export var star_length := 2.8
@export var star_half_width := 0.2
## The way every star falls (down along this slant, the same for all of them).
@export var fall_direction := Vector3(0.35, -1.0, 0.2)
## Metres up the slant a star starts from.
@export var fall_height := 12.0
## Share of the fall over which a star grows to its length.
@export_range(0.01, 1.0) var grow_share := 0.2
@export_group("Marks")
## Metres past the radius that the mark's quad reaches, so the line has room.
@export var mark_margin := 0.3
## Seconds the ring takes to fill in at the cast.
@export var ring_open_time := 0.3
## Lift of the ring off the ground (under the 0.05 of enemy markers).
@export var mark_lift := 0.03
## Seconds a mark takes to show up, and seconds the glow lasts after the landing (the mark goes out after it).
@export var mark_in_time := 0.08
@export var glow_hold := 0.5
@export var glow_out_time := 0.2
@export_group("Impact")
## Small star: the flash (size in metres, seconds) and the sparks (count, size, life, sideways speed, lift, fall).
@export var small_flash_size := 1.3
@export var small_flash_life := 0.18
@export var small_sparks := 2
@export var spark_size := 0.2
@export var spark_life := 0.3
@export var spark_speed := 3.0
@export var spark_lift := 2.4
@export var spark_fall := 9.0
## A star landing: the wave (seconds) and the rubble (count, size, life, speeds).
@export var wave_life := 0.4
@export var rubble_count := 3
@export var rubble_size := 0.3
@export var rubble_life := 0.5
@export var rubble_speed_min := 2.5
@export var rubble_speed_max := 6.0
@export var rubble_lift := 3.0
@export var rubble_fall := 10.0
@export_range(0.0, 1.0) var reduced_core := 0.7

var _skill: StarShowerSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _origin := Vector3.ZERO
var _time := 0.0
## Per star, once marked: {point, radius, final, marked_at, landed_at}; landed_at is -1 until it lands.
var _stars: Array[Dictionary] = []
var _early_end := false
var _ring_radius := 4.0
var _sprites: SkillSprites
var _small: MultiMeshInstance3D
var _marks: MultiMeshInstance3D
var _light := Color.WHITE
var _core := Color.WHITE
var _rng := RandomNumberGenerator.new()
var _bands: MultiMesh
var _bursts_mm: MultiMesh
var _circle: MeshInstance3D
var _dust_left := 0.0
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0


## skill is the live StarShowerSkill; feel plays the main beat; flicker is 1, or 0 to keep the shimmer still.
func setup(skill: StarShowerSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_origin = skill.global_position
	_rng.randomize()
	star_material = star_material.duplicate() as ShaderMaterial
	mark_material = mark_material.duplicate() as ShaderMaterial
	_light = mark_material.get_shader_parameter(&"line_color")
	_core = mark_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	for material: ShaderMaterial in [star_material, mark_material]:
		material.set_shader_parameter(&"flicker", flicker)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_marks()
	_build_stars()
	_build_extras()
	skill.star_marked.connect(_on_star_marked)
	skill.star_landed.connect(_on_star_landed)
	_update()


## The marks: one MultiMesh of unit quads on the ground, one per star, hidden until its star is marked.
func _build_marks() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	var multi := _multi(quad, StarShowerSkill.STAR_COUNT, true)
	_marks = _multi_node("Marks", multi, mark_material)




## The stars: nine small ones in a MultiMesh and the last one on its own, all of the same mesh.
func _build_stars() -> void:
	var mesh := _star_mesh()
	var multi := _multi(mesh, StarShowerSkill.STAR_COUNT, false)
	_small = _multi_node("Stars", multi, star_material)


## The energy round each star, the bursts on the floor, the circle under the commander and the sound players.
func _build_extras() -> void:
	_bands = _multi(_star_mesh(), StarShowerSkill.STAR_COUNT, false)
	_multi_node("Bands", _bands, band_material)
	var floor_quad := PlaneMesh.new()
	floor_quad.size = Vector2.ONE
	_bursts_mm = _multi(floor_quad, StarShowerSkill.STAR_COUNT, true)
	_multi_node("Bursts", _bursts_mm, burst_material)
	_bursts_mm.visible_instance_count = 0
	var quad := QuadMesh.new()
	quad.size = Vector2(circle_size, circle_size)
	quad.orientation = PlaneMesh.FACE_Y
	circle_material = circle_material.duplicate() as ShaderMaterial
	_circle = MeshInstance3D.new()
	_circle.name = "Circle"
	_circle.mesh = quad
	_circle.material_override = circle_material
	_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_circle.top_level = true
	add_child(_circle)
	var under := _skill.caster.global_position if _skill.caster != null else _origin
	_circle.global_position = under + Vector3.UP * (mark_lift + 0.01)
	for i in 6:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)


func _play(file: String, volume_db: float, pitch := 1.0) -> void:
	var stream := load("res://audio/sfx/skills/%s.ogg" % file) as AudioStream
	if stream == null or _voices.is_empty() or not is_inside_tree():
		return
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()


## A box round the whole field the skill can reach (marks within cast_range of the commander, stars coming from above).
func _world_box() -> AABB:
	var reach := _skill.value(&"cast_range") + _skill.value(&"radius") + 8.0
	var centre := _skill.caster.global_position if _skill.caster != null else _origin
	return AABB(centre + Vector3(-reach, -2.0, -reach), Vector3(reach * 2.0, fall_height * 2.0 + 4.0, reach * 2.0))


func _multi(mesh: Mesh, count: int, with_custom: bool) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = with_custom
	multi.mesh = mesh
	multi.instance_count = count
	multi.custom_aabb = _world_box()
	for i in count:
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _origin))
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


## The star: a long flat-faced diamond one unit long with its head at the origin and its tail along +Y, widest just
## behind the head (at 0.14 of the length), a unit half width at the belly.
func _star_mesh() -> ArrayMesh:
	var belly := 0.14
	var head := Vector3.ZERO
	var tail := Vector3(0.0, 1.0, 0.0)
	var ring: Array[Vector3] = [Vector3(1, belly, 0), Vector3(0, belly, 1), Vector3(-1, belly, 0), Vector3(0, belly, -1)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for k in ring.size():
		var a := ring[k]
		var b := ring[(k + 1) % ring.size()]
		for corner: Vector3 in [head, a, b, tail, b, a]:
			surface.add_vertex(corner)
	surface.generate_normals()
	return surface.commit()


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not _skill_running() and not _stars_all_landed():
		_early_end = true
	_update()
	_shed_dust(delta)
	if _is_gone() and not _sprites.busy() and not _voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.playing):
		queue_free()


## Violet dust behind every falling star; the last one also has dust winding round its line.
func _shed_dust(delta: float) -> void:
	_dust_left -= delta
	if _dust_left > 0.0 or _early_end:
		return
	_dust_left = dust_gap
	var tail := -fall_direction.normalized()
	for star in _stars:
		if float(star.landed_at) >= 0.0:
			continue
		var head := _star_transform(star, tail).origin
		var at := head + tail * _rng.randf_range(0.4, star_length)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, tail * 0.6, spark_size * 0.7, 0.3, band_material.get_shader_parameter(&"night_color"), 1.0)
		if star.final:
			var turn := _time * 22.0
			var side := tail.cross(Vector3.RIGHT).normalized()
			var round_line := (side * cos(turn) + tail.cross(side) * sin(turn)) * 0.45
			_sprites.spawn(SkillSprites.KIND_SPARK, head + tail * 0.8 + round_line, Vector3.ZERO, spark_size * 1.2, 0.35, _core)


## True while the skill is still there to land stars.
func _skill_running() -> bool:
	return _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()


func _stars_all_landed() -> bool:
	for star in _stars:
		if float(star.landed_at) < 0.0:
			return false
	return true


## True once nothing is left to show: the ring has gone out and no more stars come, or the skill went early.
func _is_gone() -> bool:
	if _early_end:
		return true
	if _skill_running() and not _skill.marking_over():
		return false
	for star in _stars:
		if float(star.landed_at) < 0.0 or _time - float(star.landed_at) < maxf(glow_hold + glow_out_time, last_burst_life):
			return false
	return true


## Puts the stars and the ring where the skill has them now.
func _update() -> void:
	var shown := not _early_end
	_small.visible = shown
	_marks.visible = shown
	_circle.visible = shown
	if not shown:
		return
	for material: ShaderMaterial in [star_material, mark_material, band_material, circle_material]:
		material.set_shader_parameter(&"game_time", _time)
	_update_marks()
	_update_stars()
	_update_bursts()
	_update_circle()


## Progress 0 to 1 of the fall of a star (0 at the mark, 1 at the landing).
func _fall_of(star: Dictionary) -> float:
	if float(star.landed_at) >= 0.0:
		return 1.0
	return clampf((_time - float(star.marked_at)) / StarShowerSkill.FALL_TIME, 0.0, 1.0)


## How lit a mark is: showing up over mark_in_time, full until glow_hold after the landing, then going out.
func _glow_of(star: Dictionary) -> float:
	var shown := clampf((_time - float(star.marked_at)) / maxf(mark_in_time, 0.001), 0.0, 1.0)
	if float(star.landed_at) < 0.0:
		return shown
	var over := _time - float(star.landed_at) - glow_hold
	return shown * (1.0 - clampf(over / maxf(glow_out_time, 0.001), 0.0, 1.0))


## The one ring on the ground: it fills in as the cast opens, stays while the stars fall and goes out after the last.
func _update_marks() -> void:
	var multi := _marks.multimesh
	var radius := _skill.ring_radius() if _skill != null and is_instance_valid(_skill) else _ring_radius
	_ring_radius = radius
	var half := radius + mark_margin
	var open := clampf(_time / maxf(ring_open_time, 0.001), 0.0, 1.0)
	multi.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3(half * 2.0, 1.0, half * 2.0)), _origin + Vector3.UP * mark_lift))
	multi.set_instance_custom_data(0, Color(open, _ring_glow(), half, radius))
	for i in range(1, StarShowerSkill.STAR_COUNT):
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _origin))


## How lit the ring is: full until glow_hold after the last star has landed, then going out.
func _ring_glow() -> float:
	if _stars.size() < StarShowerSkill.STAR_COUNT or float(_stars[StarShowerSkill.STAR_COUNT - 1].landed_at) < 0.0:
		return 1.0
	var over := _time - float(_stars[StarShowerSkill.STAR_COUNT - 1].landed_at) - glow_hold
	return 1.0 - clampf(over / maxf(glow_out_time, 0.001), 0.0, 1.0)


func _update_stars() -> void:
	var small := _small.multimesh
	var tail := -fall_direction.normalized()
	for i in StarShowerSkill.STAR_COUNT:
		var star: Dictionary = _stars[i] if i < _stars.size() else {}
		var core := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _origin)
		var band := core
		if not star.is_empty():
			if float(star.landed_at) < 0.0:
				core = _star_transform(star, tail)
				band = Transform3D(core.basis * Basis.from_scale(Vector3(2.6, 1.15, 2.6)), core.origin)
			else:
				# The trail dies along its own line, drawn into the spot it struck.
				var left := 1.0 - (_time - float(star.landed_at)) / maxf(trail_die_time, 0.001)
				if left > 0.0:
					var dying := _star_transform(star, tail)
					band = Transform3D(dying.basis * Basis.from_scale(Vector3(2.0 * left, left, 2.0 * left)), dying.origin)
		small.set_instance_transform(i, core)
		_bands.set_instance_transform(i, band)


## Where a falling star is: its head runs down the shared slant and ends exactly on its mark; the tail trails up it
## and draws tight just before it lands. The last star is larger.
func _star_transform(star: Dictionary, tail: Vector3) -> Transform3D:
	var u := _fall_of(star)
	var grow := clampf(u / grow_share, 0.0, 1.0) * (1.0 - 0.45 * smoothstep(0.82, 1.0, u))
	var long := LAST_LENGTH if star.final else 1.0
	var wide := LAST_WIDTH if star.final else 1.0
	var y_axis := tail
	var x_axis := y_axis.cross(Vector3.RIGHT).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	var basis := Basis(x_axis * star_half_width * wide, y_axis * star_length * long * grow, z_axis * star_half_width * wide)
	var head: Vector3 = star.point + tail * fall_height * (1.0 - u * u)
	return Transform3D(basis, head)


## The bursts on the floor: each as wide as its star's blast, the last one as wide as the whole ring.
func _update_bursts() -> void:
	var count := 0
	for i in _stars.size():
		var star := _stars[i]
		if float(star.landed_at) < 0.0:
			continue
		var life := last_burst_life if star.final else burst_life
		var share := (_time - float(star.landed_at)) / maxf(life, 0.001)
		if share >= 1.0:
			continue
		var size := (_ring_radius if star.final else float(star.radius)) * 2.0
		_bursts_mm.set_instance_transform(count, Transform3D(Basis.from_scale(Vector3(size, 1.0, size)),
				(star.point as Vector3) + Vector3.UP * (mark_lift + 0.02)))
		_bursts_mm.set_instance_custom_data(count, Color(share, 1.0 if star.final else 0.0, fmod(float(i) * 0.618, 1.0), 0.0))
		count += 1
	_bursts_mm.visible_instance_count = count


## The circle opens with the cast, stays while the stars fall and puts its stars out after the last one.
func _update_circle() -> void:
	var out := 0.0
	if _stars.size() >= StarShowerSkill.STAR_COUNT and float(_stars.back().landed_at) >= 0.0:
		out = clampf((_time - float(_stars.back().landed_at)) / maxf(glow_hold, 0.001), 0.0, 1.0)
	elif not _skill_running():
		out = 1.0
	circle_material.set_shader_parameter(&"open", clampf(_time / maxf(ring_open_time, 0.001), 0.0, 1.0))
	circle_material.set_shader_parameter(&"out_share", out)


## A star was marked: its mark shows and its star starts down.
func _on_star_marked(_index: int, point: Vector3, radius: float, is_final: bool) -> void:
	_stars.append({"point": point, "radius": radius, "final": is_final, "marked_at": _time, "landed_at": -1.0})
	_sprites.spawn(SkillSprites.KIND_GLYPH, point + Vector3.UP * 0.08, Vector3.ZERO, 1.4 if is_final else 0.6, 0.3, _light)
	_sprites.spawn(SkillSprites.KIND_SPARK, point - fall_direction.normalized() * fall_height * 0.45, Vector3.ZERO,
			1.3 if is_final else 0.6, StarShowerSkill.FALL_TIME, _core)
	if is_final:
		_play("star_final_fall", -5.0)
	else:
		_play("star_mark", -18.0, _rng.randf_range(0.92, 1.12))


## A star landed: the explosion (flash, wave to the radius it hits, sparks and rubble); the last one also gives the main beat.
func _on_star_landed(index: int, point: Vector3, radius: float, is_final: bool) -> void:
	if index < _stars.size():
		_stars[index].landed_at = _time
	_sprites.spawn(SkillSprites.KIND_BURST, point + Vector3.UP * 0.4, Vector3.ZERO, small_flash_size, small_flash_life, _core)
	for i in small_sparks:
		var angle := _rng.randf() * TAU
		var vel := Vector3(sin(angle), 0.0, cos(angle)) * _rng.randf_range(spark_speed * 0.5, spark_speed) + Vector3.UP * spark_lift * _rng.randf_range(0.6, 1.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * 0.2, vel, spark_size * _rng.randf_range(0.8, 1.2),
				spark_life * _rng.randf_range(0.7, 1.0), _light, 0.0, spark_fall)
	for i in 2 if not is_final else 10:
		var drift := Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.8, 1.8), _rng.randf_range(-0.4, 0.4))
		_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * 0.1, drift, spark_size * 0.8, spark_life * 2.0, _core, 1.5)
	for i in rubble_count * (4 if is_final else 1):
		var angle := TAU * (float(i) + _rng.randf()) / float(rubble_count)
		var vel := Vector3(sin(angle), 0.0, cos(angle)) * _rng.randf_range(rubble_speed_min, rubble_speed_max) \
				+ Vector3.UP * rubble_lift * _rng.randf_range(0.6, 1.0)
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, point + Vector3.UP * 0.2, vel, rubble_size * _rng.randf_range(0.7, 1.3),
				rubble_life * _rng.randf_range(0.7, 1.0), _light if _rng.randf() < 0.6 else _core, 0.0, rubble_fall)
	if not is_final or _feel == null:
		return
	_feel.play_flash(SKILL_ID, point + Vector3.UP * 0.5, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)
