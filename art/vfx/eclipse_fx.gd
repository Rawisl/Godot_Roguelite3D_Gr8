class_name EclipseFx
extends Node3D
## The ring of Eclipse, drawn from a live EclipseSkill so the picture can never drift from the logic: the
## skill's own EclipseSkill.ring_radius_at gives the radius at its time, and the ring follows the caster until it bursts, then stays there. One
## flat quad on the ground draws the sharp ring, the soft dark disc inside it (never darker than dim_max) and,
## while the ring is shut, the small eclipse under the feet; a low open cylinder stands on the ring as a curtain
## of light so it shows behind enemies too. The ground quad sits below the floor markers of enemy attacks and
## is drawn before them (its material's render priority), so those stay on top. The cast opens a thin ring
## under the feet. When the ring runs out again (the skill's burst signal) a core flash and a two-layer wave
## go out with it, ending exactly on the radius, and it is the only beat that shakes the camera, flashes light
## and stops the game for a moment; a few flames of the corona lick along the rim afterwards and go out. A
## hit makes a small spark on the enemy. Time is game time, so it holds on Pause; flicker 0 (Reduce flashing)
## keeps the light still and lowers the core. A skill cut before its end takes the ring away at once. Frees
## itself once the ring and its sprites have gone.

const SKILL_ID := &"eclipse"
## The wave sprite runs out to this share of its size.
const WAVE_EDGE := 0.95

@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_eclipse.tres")
@export var curtain_material: ShaderMaterial = preload("res://art/materials/skill_eclipse_curtain.tres")
@export_group("Ground")
## Metres the ground quad reaches past the radius, and its lift off the ground (under the 0.05 of enemy markers).
@export var ground_margin := 0.5
@export var ground_lift := 0.03
## The darkest the ground inside the ring gets, as a share of its brightness lost.
@export_range(0.0, 0.25) var dim_max := 0.25
## Seconds the dark disc takes to come in at the cast.
@export var dim_in_time := 0.12
## The small eclipse under the feet: its radius in metres, and the seconds it takes to grow before the ring shuts
## and to go out after it opens.
@export var eclipse_radius := 0.9
@export var eclipse_grow_time := 0.25
@export var eclipse_out_time := 0.12
@export_group("Curtain")
## Height of the curtain in metres and the share of its light.
@export var curtain_height := 0.6
@export_range(0.0, 1.0) var curtain_strength := 0.5
@export_group("Timing")
## Seconds the ring takes to appear at the cast and to go out at the end or when the skill is cut.
@export var fade_in_time := 0.06
@export var fade_out_time := 0.15
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## The burst: height of the core flash above the ground, its size and life, and how much dimmer its light is when
## flashing is reduced.
@export var burst_height := 0.9
@export var core_size := 3.4
@export var core_life := 0.3
@export_range(0.0, 1.0) var reduced_core := 0.7
## The second, inner layer of the wave runs out in this share of the seconds of the first.
@export_range(0.3, 1.0) var inner_wave_share := 0.8
## Corona flames along the rim at the end: how many, their size, life and how high they lick.
@export var flame_count := 10
@export var flame_size := 0.6
@export var flame_life := 0.5
@export var flame_rise := 1.4
## The spark on an enemy the ring crossed: height, size, life and the most there are in one pass.
@export var hit_height := 0.9
@export var hit_size := 0.7
@export var hit_life := 0.18
@export var hit_sparks_max := 10

var _skill: EclipseSkill
var _feel: SkillFeelFx
var _tier := 0
var _radius := 8.0
var _time := 0.0
var _flicker := 1.0
var _sprites: SkillSprites
var _ground: MeshInstance3D
var _curtain: MeshInstance3D
var _ring_color := Color.WHITE
var _core_color := Color.WHITE
## Where the caster stood and how far the skill had got when it was last seen, for what plays after it goes.
var _centre := Vector3.ZERO
var _seen := 0.0
var _ended := false
var _end_clock := 0.0
var _flames_done := false
var _sparks := [0, 0]
var _rng := RandomNumberGenerator.new()


## skill is the live EclipseSkill; feel plays the main beat; radius is the ring's start radius; flicker is 1, or 0
## to keep the light still.
func setup(skill: EclipseSkill, feel: SkillFeelFx, tier: int, radius: float, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_radius = radius
	_flicker = flicker
	_rng.randomize()
	ring_material = ring_material.duplicate() as ShaderMaterial
	curtain_material = curtain_material.duplicate() as ShaderMaterial
	_ring_color = ring_material.get_shader_parameter(&"ring_color")
	_core_color = ring_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core_color = _core_color * reduced_core
		_core_color.a = 1.0
	ring_material.set_shader_parameter(&"flicker", flicker)
	curtain_material.set_shader_parameter(&"flicker", flicker)
	curtain_material.set_shader_parameter(&"curtain_height", curtain_height)
	curtain_material.set_shader_parameter(&"strength", curtain_strength)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_ground()
	_build_curtain()
	skill.burst.connect(_on_burst)
	skill.hold.connect(_on_hold)
	skill.swept.connect(_on_swept)
	_remember()
	InstantCastRing.play(_sprites, _centre, cast_ring_size, cast_ring_life, _ring_color)
	_update()


## The ground: a flat quad two units wide, scaled to the radius and placed under the caster each frame.
func _build_ground() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.mesh = quad
	_ground.material_override = ring_material
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.top_level = true
	add_child(_ground)


## The curtain: an open cylinder of radius 1, scaled to the ring's radius each frame.
func _build_curtain() -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	cylinder.height = curtain_height
	cylinder.radial_segments = 64
	cylinder.rings = 1
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	_curtain = MeshInstance3D.new()
	_curtain.name = "Curtain"
	_curtain.mesh = cylinder
	_curtain.material_override = curtain_material
	_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_curtain.top_level = true
	add_child(_curtain)


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if _ended:
		_run_out(delta)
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
	if _skill.is_done():
		_finish()


func _remember() -> void:
	_seen = _skill.elapsed
	if _skill.burst_centre().is_finite():
		_centre = _skill.burst_centre()
		return
	if _skill.caster != null and is_instance_valid(_skill.caster):
		_centre = _skill.caster.global_position


## The skill is over or was cut: the corona flames lick the rim if it ran its course, and the light goes out.
func _finish() -> void:
	_ended = true
	_end_clock = 0.0
	if _seen >= EclipseSkill.total_time() - 0.001:
		_flames()


func _run_out(delta: float) -> void:
	_end_clock += delta
	_update()
	if _end_clock >= fade_out_time:
		_ground.visible = false
		_curtain.visible = false
	if _end_clock >= fade_out_time and not _sprites.busy():
		queue_free()


## Puts the ground, the curtain and their light where the skill's ring is now.
func _update() -> void:
	var t := _seen if _ended else _skill.elapsed
	var ring := EclipseSkill.ring_radius_at(t, _radius)
	var half := _radius + ground_margin
	var fade := clampf(_time / maxf(fade_in_time, 0.001), 0.0, 1.0)
	if _ended:
		fade *= 1.0 - clampf(_end_clock / maxf(fade_out_time, 0.001), 0.0, 1.0)
	var open_at := EclipseSkill.CLOSE_TIME + EclipseSkill.HOLD_TIME
	var dim := clampf(t / maxf(dim_in_time, 0.001), 0.0, 1.0)
	dim *= 1.0 - clampf((t - open_at) / EclipseSkill.OPEN_TIME, 0.0, 1.0)
	var eclipse := clampf((t - EclipseSkill.CLOSE_TIME + eclipse_grow_time) / maxf(eclipse_grow_time, 0.001), 0.0, 1.0)
	eclipse *= 1.0 - clampf((t - open_at) / maxf(eclipse_out_time, 0.001), 0.0, 1.0)
	_ground.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(half, 1.0, half)),
			Vector3(_centre.x, _centre.y + ground_lift, _centre.z))
	ShaderParams.set_param(_ground, &"edge", ring / half)
	ShaderParams.set_param(_ground, &"dim", dim_max * dim)
	ShaderParams.set_param(_ground, &"eclipse", eclipse)
	ShaderParams.set_param(_ground, &"eclipse_size", eclipse_radius / half)
	ShaderParams.set_param(_ground, &"fade", fade)
	ShaderParams.set_param(_ground, &"game_time", _time)
	var span := maxf(ring, 0.001)
	_curtain.visible = ring > 0.05
	_curtain.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(span, 1.0, span)),
			Vector3(_centre.x, _centre.y + ground_lift + curtain_height * 0.5, _centre.z))
	ShaderParams.set_param(_curtain, &"fade", fade)
	ShaderParams.set_param(_curtain, &"game_time", _time)


## The ring is shut: a small glow at the eclipse (the picture of it is the ground's, which the shader draws).
func _on_hold(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_GLOW, point + Vector3.UP * ground_lift * 2.0, Vector3.ZERO,
			eclipse_radius * 4.0, EclipseSkill.HOLD_TIME + 0.1, _ring_color)


## The ring starts out: a core flash and a wave in two layers that end exactly on the radius, and the main beat.
func _on_burst(point: Vector3, radius: float) -> void:
	var at := point + Vector3.UP * burst_height
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, core_size, core_life, _core_color)
	var flat := Vector3(point.x, point.y + ground_lift * 2.0, point.z)
	# The wave sprite runs out to WAVE_EDGE of the quad's half width: its end is the radius.
	var size := radius * 2.0 / WAVE_EDGE
	_sprites.spawn(SkillSprites.KIND_RING, flat, Vector3.ZERO, size, EclipseSkill.OPEN_TIME, _ring_color)
	_sprites.spawn(SkillSprites.KIND_RING, flat, Vector3.ZERO, size, EclipseSkill.OPEN_TIME * inner_wave_share, _core_color)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## A small spark on an enemy the ring crossed; at most hit_sparks_max a pass.
func _on_swept(point: Vector3, opening: bool) -> void:
	var pass_index := 1 if opening else 0
	if _sparks[pass_index] >= hit_sparks_max:
		return
	_sparks[pass_index] += 1
	_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * hit_height, Vector3.ZERO, hit_size, hit_life, _core_color)


## A few flames of the corona lick up along the rim and go out.
func _flames() -> void:
	if _flames_done:
		return
	_flames_done = true
	for i in flame_count:
		var angle := _rng.randf() * TAU
		var at := _centre + Vector3(cos(angle), 0.0, sin(angle)) * _radius * 0.98 + Vector3.UP * ground_lift * 2.0
		var lick := Vector3(0.0, flame_rise * _rng.randf_range(0.6, 1.0), 0.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, lick, flame_size * _rng.randf_range(0.7, 1.2),
				flame_life * _rng.randf_range(0.7, 1.0), _ring_color, 1.5)
