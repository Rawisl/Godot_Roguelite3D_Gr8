class_name MoonBeatFx
extends Node3D
## The ring of Moon Beat, drawn from a live MoonBeatSkill so the picture can never drift from the logic: the ring's
## distance comes from MoonBeatSkill.ring_radius_at at the skill's own clock (real time that holds on Pause, read
## through MoonBeatSkill.clock_elapsed, the same value the hits use), and the whole cue follows the caster. One
## flat quad on the ground draws the bright closing ring, the dim target line it closes on (thick exactly while a
## press counts, so the skill can be played without sound) and three pips that go from waiting to hit or missed
## as each beat is settled. A wave goes out as sprites that end exactly on its radius: two layers for a beat on the
## beat, the second one brighter, and one dim layer for a miss. The third wave, when it is on the beat, is the
## only one that shakes the camera, flashes light and stops the game for a moment. A hit makes a small spark on
## the enemy. After the last window the target line breaks up into silver dust. The sprites run on real time too
## (their delta is divided by the engine's time scale), so x2, x3 and a hit stop do not change their pace; none of
## it moves on Pause. flicker 0 (Reduce flashing) keeps the light still and lowers the core. A skill cut before its
## end takes the ring away at once. Frees itself once the quad and its sprites have gone.

const SKILL_ID := &"moon_beat"
## The wave sprite runs out to this share of its size.
const WAVE_EDGE := 0.95

@export var ground_material: ShaderMaterial = preload("res://art/materials/skill_moon_beat.tres")
@export_group("Ground")
## Metres the quad reaches past the ring's start, and its lift off the ground (under the 0.05 of enemy markers).
@export var ground_margin := 0.5
@export var ground_lift := 0.03
## Seconds a new ring takes to show at the start of each beat.
@export var ring_in_time := 0.08
@export_group("Timing")
## Seconds the ring takes to appear at the cast and to go out at the end or when the skill is cut.
@export var fade_in_time := 0.06
@export var fade_out_time := 0.25
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## Seconds the first layer of a wave on the beat takes to reach its radius, the share of that the second layer
## takes, and the seconds and brightness share of the one dim layer of a miss.
@export var wave_life := 0.38
@export_range(0.3, 1.0) var inner_wave_share := 0.8
@export var miss_life := 0.3
@export_range(0.0, 1.0) var miss_strength := 0.45
## The core flash of a wave on the beat: height above the ground, size and life; the lower core of the main beat
## is lowered by reduced_core when flashing is reduced.
@export var burst_height := 0.9
@export var core_size := 2.8
@export var core_life := 0.25
@export_range(0.0, 1.0) var reduced_core := 0.7
## The spark on an enemy a wave hit: height, size, life and the most there are for one wave.
@export var hit_height := 0.9
@export var hit_size := 0.55
@export var hit_life := 0.18
@export var hit_sparks_max := 6
## The silver dust the target line breaks up into after the last wave: how many, size, life and how high it drifts.
@export var dust_count := 14
@export var dust_size := 0.3
@export var dust_life := 0.7
@export var dust_rise := 0.9

var _skill: MoonBeatSkill
var _feel: SkillFeelFx
var _tier := 0
var _time := 0.0
var _flicker := 1.0
var _sprites: SkillSprites
var _ground: MeshInstance3D
var _ring_color := Color.WHITE
var _core_color := Color.WHITE
## Where the caster stood and how far the skill had got when it was last seen, for what plays after it goes.
var _centre := Vector3.ZERO
var _seen := 0.0
var _states := Vector3.ZERO
var _counting := false
var _ended := false
var _last_ticks := 0
var _end_clock := 0.0
var _dust_done := false
var _sparks := 0
var _rng := RandomNumberGenerator.new()


## skill is the live MoonBeatSkill; feel plays the main beat; flicker is 1, or 0 to keep the light still.
func setup(skill: MoonBeatSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_rng.randomize()
	ground_material = ground_material.duplicate() as ShaderMaterial
	_ring_color = ground_material.get_shader_parameter(&"ring_color")
	_core_color = ground_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core_color = _core_color * reduced_core
		_core_color.a = 1.0
	ground_material.set_shader_parameter(&"flicker", flicker)
	ground_material.set_shader_parameter(&"half_size", MoonBeatSkill.RING_START + ground_margin)
	ground_material.set_shader_parameter(&"target", MoonBeatSkill.TARGET_RADIUS)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_ground()
	skill.wave.connect(_on_wave)
	skill.struck.connect(_on_struck)
	_remember()
	InstantCastRing.play(_sprites, _centre, cast_ring_size, cast_ring_life, _ring_color)
	_update()


## The ground: a flat quad as wide as the start of the ring plus the margin, placed under the caster each frame.
func _build_ground() -> void:
	var half := MoonBeatSkill.RING_START + ground_margin
	var quad := QuadMesh.new()
	quad.size = Vector2(half * 2.0, half * 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.mesh = quad
	_ground.material_override = ground_material
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.top_level = true
	add_child(_ground)


func _process(delta: float) -> void:
	# The sprites and the fades run on real time. Dividing delta by the engine scale would be wrong in the frame
	# the hit stop of the third wave starts (delta was cut with the old scale, the engine now has the new one and
	# the sprites of that wave would age out at once), so the clock is read directly.
	var ticks := Time.get_ticks_usec()
	var real_delta := clampf(float(ticks - _last_ticks) / 1000000.0, 0.0, 0.1) if _last_ticks > 0 else 0.0
	_last_ticks = ticks
	_time += real_delta
	_sprites.advance(real_delta)
	if _ended:
		_run_out(real_delta)
		return
	if _skill == null or not is_instance_valid(_skill):
		_finish()
		return
	# A skill freed this frame is read one last time: how far it got says whether it ran its course.
	_remember()
	if _skill.is_queued_for_deletion():
		_finish()
		return
	_update()


func _remember() -> void:
	_seen = _skill.clock_elapsed()
	for beat in MoonBeatSkill.BEAT_COUNT:
		_states[beat] = float(_skill.result_of(beat))
	_counting = _skill.press_counts()
	if _skill.caster != null and is_instance_valid(_skill.caster):
		_centre = _skill.caster.global_position


## The skill is over or was cut: the target line breaks up into dust if it ran its course, and the light goes out.
func _finish() -> void:
	_ended = true
	_end_clock = 0.0
	if _seen >= MoonBeatSkill.total_time() - 0.001:
		_dust()


func _run_out(real_delta: float) -> void:
	_end_clock += real_delta
	_update()
	if _end_clock >= fade_out_time:
		_ground.visible = false
	if _end_clock >= fade_out_time and not _sprites.busy():
		queue_free()


## Puts the quad where the caster is and the ring, the line and the pips where the skill has them now.
func _update() -> void:
	var t := _seen
	var fade := clampf(_time / maxf(fade_in_time, 0.001), 0.0, 1.0)
	if _ended:
		fade *= 1.0 - clampf(_end_clock / maxf(fade_out_time, 0.001), 0.0, 1.0)
	_ground.global_transform = Transform3D(Basis.IDENTITY, Vector3(_centre.x, _centre.y + ground_lift, _centre.z))
	var beat_age := fposmod(t, MoonBeatSkill.BEAT_TIME)
	var ring_alpha := clampf(beat_age / maxf(ring_in_time, 0.001), 0.0, 1.0)
	if t >= MoonBeatSkill.BEAT_COUNT * MoonBeatSkill.BEAT_TIME or _ended:
		ring_alpha = 0.0
	var counting := 0.0 if _ended or not _counting else 1.0
	ShaderParams.set_param(_ground, &"ring", MoonBeatSkill.ring_radius_at(t))
	ShaderParams.set_param(_ground, &"ring_alpha", ring_alpha)
	ShaderParams.set_param(_ground, &"counting", counting)
	ShaderParams.set_param(_ground, &"pips", _states)
	ShaderParams.set_param(_ground, &"fade", fade)
	ShaderParams.set_param(_ground, &"game_time", _time)


## A wave went out: two layers ending exactly on the radius for a beat on the beat, one dim layer for a miss; the
## third on-beat wave is also the main beat.
func _on_wave(point: Vector3, radius: float, on_beat: bool, main_beat: bool) -> void:
	_sparks = 0
	var flat := Vector3(point.x, point.y + ground_lift * 2.0, point.z)
	# The wave sprite runs out to WAVE_EDGE of the quad's half width: its end is the radius.
	var size := radius * 2.0 / WAVE_EDGE
	if not on_beat:
		var dim := _ring_color
		dim.a *= miss_strength
		_sprites.spawn(SkillSprites.KIND_RING, flat, Vector3.ZERO, size, miss_life, dim)
		return
	var at := point + Vector3.UP * burst_height
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, core_size, core_life, _core_color)
	_sprites.spawn(SkillSprites.KIND_RING, flat, Vector3.ZERO, size, wave_life, _ring_color)
	_sprites.spawn(SkillSprites.KIND_RING, flat, Vector3.ZERO, size, wave_life * inner_wave_share, _core_color)
	if not main_beat or _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## A small spark on an enemy a wave hit; at most hit_sparks_max for one wave.
func _on_struck(point: Vector3, on_beat: bool) -> void:
	if _sparks >= hit_sparks_max:
		return
	_sparks += 1
	var color := _core_color if on_beat else _ring_color
	_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * hit_height, Vector3.ZERO, hit_size, hit_life, color)


## The target line breaks up into silver dust that drifts up and goes out.
func _dust() -> void:
	if _dust_done:
		return
	_dust_done = true
	for i in dust_count:
		var angle := _rng.randf() * TAU
		var at := _centre + Vector3(cos(angle), 0.0, sin(angle)) * MoonBeatSkill.TARGET_RADIUS + Vector3.UP * ground_lift * 2.0
		var drift := Vector3(0.0, dust_rise * _rng.randf_range(0.5, 1.0), 0.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, drift, dust_size * _rng.randf_range(0.7, 1.2),
				dust_life * _rng.randf_range(0.7, 1.0), _ring_color, 1.2)
