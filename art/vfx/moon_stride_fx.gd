class_name MoonStrideFx
extends Node3D
## The moon of Moon Stride, drawn from a live MoonStrideSkill so the picture can never drift from the logic.
## While the moon waxes it hangs behind the commander's back as a disc facing the camera, its lit part growing from
## a thin crescent to the whole disc with the metres walked (the shader draws it from the skill's charge); it is
## dim and thin where it covers the commander, and moon dust falls at the commander's heels while it runs. When the
## moon is full its rim flares once. When it is sent, the disc stands upright across the flight line, leaning back,
## and flies with the skill's own front: its width is the skill's width_at(), so the edge of the picture is the edge of
## the hit, and a tail of sparks streams behind it and silver dust stays along the path for a moment. The first enemy
## the moon passes over is the main beat (shake, flash, a short stop of the game) with a cutting streak and
## shards thrown along the flight; later enemies only get sparks. A moon that is not sent fades out. Time is game
## time, so it holds on Pause; flicker 0 (Reduce flashing) keeps the shimmer still and lowers the core. Frees itself
## once the skill is gone and the moon and its sprites have faded.

const SKILL_ID := &"moon_stride"

@export var moon_material: ShaderMaterial = preload("res://art/materials/skill_moon_stride.tres")
@export_group("Waxing")
## Diameter in metres of the moon behind the back, how far behind the commander and how high its middle hangs.
@export var back_size := 1.9
@export var back_distance := 0.7
@export var back_height := 1.5
## The lit share of the moon at the cast, so there is a thin crescent from the first moment.
@export_range(0.0, 0.3) var fill_floor := 0.06
## Seconds the rim flare lasts when the moon is full.
@export var flare_time := 0.45
## Dust at the heels while running: seconds between two, its size and life, and the commander speed below which it stops.
@export var dust_gap := 0.12
@export var dust_size := 0.3
@export var dust_life := 0.5
@export var dust_min_speed := 1.5
@export_group("Flight")
## Height of the middle of the flying moon above the ground, and how far its top leans back from upright.
@export var flight_height := 0.95
@export_range(0.0, 80.0) var lean_degrees := 62.0
## The tail: seconds between two bursts of sparks, how many, their size, life and the speed they fall back at.
@export var tail_gap := 0.05
@export var tail_count := 2
@export var tail_size := 0.28
@export var tail_life := 0.3
@export var tail_speed := 3.0
## The silver dust left along the path: seconds between two, size and life.
@export var path_gap := 0.06
@export var path_size := 0.55
@export var path_life := 0.5
@export_group("Hit")
## Shards thrown at the first enemy, their size, life and speed; and the sparks of every other enemy.
@export var shard_count := 6
@export var shard_size := 0.22
@export var shard_life := 0.45
@export var shard_speed := 5.5
@export var spark_count := 3
@export var spark_size := 0.2
@export var spark_life := 0.25
## The cutting streak of the first hit: length in metres and life.
@export var streak_size := 1.6
@export var streak_life := 0.2
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## Seconds a moon that was not sent, or one that finished its flight, takes to fade.
@export var fade_time := 0.35
@export_range(0.0, 1.0) var reduced_core := 0.7

var _skill: MoonStrideSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _time := 0.0
var _sprites: SkillSprites
var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _glow := Color.WHITE
var _core := Color.WHITE
var _deep := Color.WHITE
var _flare_left := 0.0
var _dust_left := 0.0
var _tail_left := 0.0
var _path_left := 0.0
var _flying := false
var _fade := 1.0
var _ending := false
## Where the commander stood and looked last frame, to place the moon after the skill is gone.
var _last_position := Vector3.ZERO
var _last_facing := Vector3.FORWARD
## The flight line and the last front and width, kept for the fade once the skill node is freed.
var _origin := Vector3.ZERO
var _dir := Vector3.FORWARD
var _front := 0.0
var _rng := RandomNumberGenerator.new()


## skill is the live MoonStrideSkill; feel plays the main beat; flicker is 1, or 0 to keep the shimmer still.
func setup(skill: MoonStrideSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_rng.randomize()
	moon_material = moon_material.duplicate() as ShaderMaterial
	_material = moon_material
	_material.set_shader_parameter(&"flicker", flicker)
	_glow = _material.get_shader_parameter(&"lit_color")
	_core = _material.get_shader_parameter(&"core_color")
	_deep = _material.get_shader_parameter(&"deep_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mesh = MeshInstance3D.new()
	_mesh.name = "Moon"
	_mesh.mesh = quad
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.top_level = true
	add_child(_mesh)
	skill.filled.connect(_on_filled)
	skill.launched.connect(_on_launched)
	skill.moon_hit.connect(_on_moon_hit)
	_remember_caster()
	InstantCastRing.play(_sprites, _last_position, cast_ring_size, cast_ring_life, _glow)
	_update_waxing()


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	_flare_left = maxf(_flare_left - delta, 0.0)
	_material.set_shader_parameter(&"game_time", _time)
	var alive := _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()
	if alive:
		_remember_caster()
		if _flying:
			_update_flight(delta)
		else:
			_update_waxing()
			_shed_dust(delta)
	else:
		_end(delta)
	if _ending and _fade <= 0.0 and not _sprites.busy():
		queue_free()


## True while the moon hangs behind the back and is not sent yet.
func is_waxing() -> bool:
	return not _flying and not _ending


## True while the moon flies.
func is_flying() -> bool:
	return _flying and not _ending


## Diameter of the moon as drawn now, in metres.
func drawn_width() -> float:
	return _mesh.scale.x if _mesh != null else 0.0


func _remember_caster() -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	_last_position = caster.global_position
	var aim: Variant = caster.get(&"aim_dir")
	if aim is Vector3 and not Vector3((aim as Vector3).x, 0.0, (aim as Vector3).z).is_zero_approx():
		_last_facing = Vector3((aim as Vector3).x, 0.0, (aim as Vector3).z).normalized()


## The moon behind the back, facing the camera, lit by the share of the way walked.
func _update_waxing() -> void:
	var share := _skill.charge_share()
	var centre := _last_position - _last_facing * back_distance + Vector3.UP * back_height
	var camera_basis := _camera_basis()
	_mesh.global_transform = Transform3D(camera_basis.scaled_local(Vector3(back_size, back_size, 1.0)), centre)
	var fox := _last_position + Vector3.UP * 0.9 - centre
	var half := back_size * 0.5
	_material.set_shader_parameter(&"fox_hole", Vector2(fox.dot(camera_basis.x) / half, fox.dot(camera_basis.y) / half))
	_material.set_shader_parameter(&"fox_radius", 0.55 / half)
	_material.set_shader_parameter(&"fill", lerpf(fill_floor, 1.0, share))
	_material.set_shader_parameter(&"flight", 0.0)
	_material.set_shader_parameter(&"flare", _flare_left / maxf(flare_time, 0.001))
	_material.set_shader_parameter(&"fade", _fade)


func _camera_basis() -> Basis:
	var camera := get_viewport().get_camera_3d()
	return camera.global_transform.basis if camera != null else Basis.IDENTITY


## Moon dust falling from the heels while the commander runs.
func _shed_dust(delta: float) -> void:
	_dust_left -= delta
	if _dust_left > 0.0:
		return
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	var velocity: Variant = caster.get(&"velocity")
	if not velocity is Vector3 or Vector3((velocity as Vector3).x, 0.0, (velocity as Vector3).z).length() < dust_min_speed:
		return
	_dust_left = dust_gap
	var at := _last_position + Vector3(_rng.randf_range(-0.2, 0.2), 0.12, _rng.randf_range(-0.2, 0.2))
	_sprites.spawn(SkillSprites.KIND_GLOW, at, Vector3(0.0, 0.2, 0.0), dust_size * _rng.randf_range(0.7, 1.3), dust_life, _glow, 1.0, 0.3)


func _on_filled() -> void:
	_flare_left = flare_time


func _on_launched(origin: Vector3, dir: Vector3) -> void:
	_flying = true
	_origin = origin
	_dir = dir
	_front = MoonStrideSkill.START_OFFSET
	_flare_left = 0.0
	_material.set_shader_parameter(&"fill", 1.0)
	_material.set_shader_parameter(&"flight", 1.0)
	_material.set_shader_parameter(&"flare", 0.0)
	_material.set_shader_parameter(&"fox_dim", 0.0)
	_place_flight()


## The flying moon follows the skill's front; the tail and the dust are shed along it.
func _update_flight(delta: float) -> void:
	_front = _skill.flight_front()
	_place_flight()
	_tail_left -= delta
	if _tail_left <= 0.0:
		_tail_left = tail_gap
		_shed_tail()
	_path_left -= delta
	if _path_left <= 0.0:
		_path_left = path_gap
		_sprites.spawn(SkillSprites.KIND_GLOW, _flight_centre(), Vector3.ZERO, path_size, path_life, _glow)


## Puts the upright disc across the flight line: as wide as the hit and leaning back.
func _place_flight() -> void:
	var width := _skill.width_at(_front) if _skill != null and is_instance_valid(_skill) else drawn_width()
	var side := Vector3.UP.cross(_dir).normalized()
	var basis := Basis(side, Vector3.UP, _dir)
	basis = Basis(side, -deg_to_rad(lean_degrees)) * basis
	_mesh.global_transform = Transform3D(basis.scaled_local(Vector3(width, width, 1.0)), _flight_centre())
	_material.set_shader_parameter(&"fade", _fade)


## The middle of the moon: half the blade's depth behind its front, at flight_height.
func _flight_centre() -> Vector3:
	return _origin + _dir * (_front - SwordWaveSkill.BLADE_DEPTH * 0.5) + Vector3.UP * flight_height


## Sparks across the width of the moon streaming back along the flight line.
func _shed_tail() -> void:
	var width := drawn_width()
	var side := Vector3.UP.cross(_dir).normalized()
	for i in tail_count:
		var at := _flight_centre() + side * _rng.randf_range(-0.45, 0.45) * width + Vector3.UP * _rng.randf_range(-0.4, 0.4)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, -_dir * tail_speed, tail_size * _rng.randf_range(0.7, 1.2), tail_life, _glow, 1.5)


## The moon passed over an enemy: sparks always; the first one also gets the cut, the shards and the main beat.
func _on_moon_hit(point: Vector3, main_beat: bool) -> void:
	var at := point + Vector3.UP * 0.9
	var side := Vector3.UP.cross(_dir).normalized()
	for i in spark_count:
		var kick := side * _rng.randf_range(-3.0, 3.0) + Vector3.UP * _rng.randf_range(0.5, 2.0) + _dir * _rng.randf_range(0.0, 2.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, kick, spark_size, spark_life, _core, 2.0)
	if not main_beat:
		return
	_sprites.spawn(SkillSprites.KIND_SPARK, at, side * 8.0, streak_size, streak_life, _core, 6.0)
	_sprites.spawn(SkillSprites.KIND_SPARK, at, -side * 8.0, streak_size, streak_life, _core, 6.0)
	for i in shard_count:
		var spread := side * _rng.randf_range(-0.6, 0.6) + Vector3.UP * _rng.randf_range(0.0, 0.5)
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, at, (_dir + spread).normalized() * shard_speed * _rng.randf_range(0.5, 1.0),
				shard_size * _rng.randf_range(0.7, 1.3), shard_life, _glow if _rng.randf() < 0.6 else _deep.lightened(0.5), 1.5, 3.0)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## The skill is gone (the moon flew its way, faded or was cut): the picture fades and the node waits for its sprites.
func _end(delta: float) -> void:
	_ending = true
	_fade = maxf(_fade - delta / maxf(fade_time, 0.001), 0.0)
	_material.set_shader_parameter(&"fade", _fade)
	_mesh.visible = _fade > 0.0
