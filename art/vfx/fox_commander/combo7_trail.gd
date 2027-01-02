extends Node3D
## Sword slash effect that runs on its own along each hit's sweep path, not glued to the
## blade. Sweeps are generated offline by tools/bake_combo7.gd.
## Most hits use the fast part of the arc. The finisher follows the tip through the floor.
## When a clip reaches its sweep, a ribbon is laid on the recorded path. The shader runs a head
## along it over `sweep_time` seconds, then erodes it over `fade_time`.

const SHADER := preload("res://art/vfx/fox_commander/combo7_trail.gdshader")
const SWING_SOUND := preload("res://audio/sfx/combat/swing.wav")
const FINISHER_SOUND := preload("res://audio/sfx/combat/swing_finisher.wav")
const SKILL_SFX := preload("res://audio/skill_sfx.gd")
const DATA := preload("res://art/vfx/fox_commander/combo7_paths.tres")
static var FINISHER_SWEEP_START: float = DATA.get_meta(&"sweep_start")
const FINISHER_SWING_SPEED := 1.45
const LAST_BLOW := &"Combo7_7"

@export var support_color := Color(0.5412, 0.5922, 0.651)
## Seconds the head takes to run the path (0 or less: as long as the blade took).
@export var sweep_time := 0.0
@export var fade_time := 0.36

var player: AnimationPlayer
var fox: Node3D
## Who swings, when not this machine's commander: heard from near only, and not while they are away.
var holder: Node3D
## False while the sword cuts and sounds its own way (SwordFx): only the dust of the last blow is left.
var plain_cuts := true

var _paths: Dictionary = DATA.get_meta(&"paths")            # clip -> {t0, t1, base: PackedVector3Array, tip: PackedVector3Array}
var _clip := StringName()
var _spawned := false
var _swing_audio: AudioStreamPlayer
## The clip that ends the combo, and when and where its blade meets the ground.
var _last_clip := LAST_BLOW
var _floor_time: float = DATA.get_meta(&"floor_time")
var _floor_point: Vector3 = DATA.get_meta(&"floor_point")
var _floor_played := false
var _jolt := EffectJolt.new()
var _effects: Array = []    # [mesh_instance, material, age, run, fade]


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	_swing_audio = AudioStreamPlayer.new()
	_swing_audio.bus = &"SFX"
	_swing_audio.volume_db = -8.0
	add_child(_swing_audio)


## Takes the clip that ends the combo. One with a floor_time and a floor_point of its own throws up its dust there.
func last_blow(clip: StringName) -> void:
	_last_clip = clip
	var from: Object = DATA
	if player != null and player.has_animation(clip) and player.get_animation(clip).has_meta(&"floor_time"):
		from = player.get_animation(clip)
	_floor_time = from.get_meta(&"floor_time")
	_floor_point = from.get_meta(&"floor_point")


func _process(delta: float) -> void:
	_tick(delta)
	# Its trails lie in the world's own places, so moving this node moves them all.
	global_position = _jolt.offset()
	if player == null or fox == null:
		return
	if player.current_animation != _clip:
		_clip = player.current_animation
		_spawned = false
		_floor_played = false
	if _clip == _last_clip and not _floor_played and player.current_animation_position >= _floor_time:
		_floor_played = true
		_spawn_floor_impact()
	if _spawned or not _paths.has(_clip):
		return
	var path: Dictionary = _paths[_clip]
	if player.current_animation_position >= float(path.t0):
		_spawned = true
		var finisher := _clip == LAST_BLOW
		_swing_audio.stream = FINISHER_SOUND if finisher else SWING_SOUND
		var pitch := 1.0 - SKILL_SFX.PITCH_JITTER
		_swing_audio.pitch_scale = randf_range(pitch, 1.0 + SKILL_SFX.PITCH_JITTER)
		if finisher:
			_swing_audio.pitch_scale *= SKILL_SFX.FINISHER_PITCH
		if plain_cuts:
			if holder == null or (holder.is_visible_in_tree() and SkillActor.is_heard(holder)):
				_swing_audio.play()
			_spawn(path)


## Shakes and shoves the trails where they lie; the screen stays still.
func jolt(strength: float, push := Vector3.ZERO) -> void:
	_jolt.hit(strength)
	if push != Vector3.ZERO:
		_jolt.shove(push)


## Draws one trail of the first swing that has one, which fades out on its own; for the run's
## warm-up rehearsal, so the trail's shaders compile before the first real swing.
func spawn_sample() -> void:
	if not _paths.is_empty():
		_spawn(_paths[_paths.keys()[0]])


func _spawn(path: Dictionary) -> void:
	var mesh := ImmediateMesh.new()
	var base: PackedVector3Array = path.base
	var tip: PackedVector3Array = path.tip
	var xf := fox.global_transform
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := tip.size()
	for i in n:
		var s := float(i) / float(maxi(n - 1, 1))
		mesh.surface_set_uv(Vector2(s, 0.0))
		mesh.surface_add_vertex(xf * base[i])
		mesh.surface_set_uv(Vector2(s, 1.0))
		mesh.surface_add_vertex(xf * tip[i])
	mesh.surface_end()
	_add_wind(mesh, base, tip, xf)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"support_color", support_color)
	mat.set_shader_parameter(&"seed", randf() * 100.0)
	var finisher := _clip == LAST_BLOW
	if finisher:
		mat.set_shader_parameter(&"base_length", 0.29)
		mat.set_shader_parameter(&"base_from", 0.56)
		mat.set_shader_parameter(&"support_opacity", 0.50)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	# Hit stop can zero the playback speed on the exact frame the ribbon spawns.
	# Use normal clip time then, and bound the lifetime even during a near-stop.
	var speed := absf(player.get_playing_speed())
	if is_zero_approx(speed):
		speed = FINISHER_SWING_SPEED if finisher else 1.0
	var run := minf((float(path.t1) - float(path.t0)) / speed, 0.5)
	if sweep_time > 0.0:
		run = sweep_time
	_effects.append([node, mat, 0.0, maxf(run, 0.05), fade_time + (0.1 if finisher else 0.0)])


func _spawn_floor_impact() -> void:
	var impact := Node3D.new()
	add_child(impact)
	impact.global_position = fox.to_global(_floor_point) + Vector3.UP * 0.02

	var ring := MeshInstance3D.new()
	var rim := TorusMesh.new()
	rim.inner_radius = 0.43
	rim.outer_radius = 0.47
	rim.rings = 32
	rim.ring_segments = 6
	ring.mesh = rim
	ring.scale = Vector3(0.18, 0.2, 0.18)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = support_color.lerp(Color.WHITE, 0.62)
	ring.material_override = glow
	ring.visible = plain_cuts
	impact.add_child(ring)

	var dust := CPUParticles3D.new()
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.amount = 18
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.lifetime = 0.35
	dust.direction = Vector3.UP
	dust.spread = 82.0
	dust.initial_velocity_min = 1.6
	dust.initial_velocity_max = 3.3
	dust.gravity = Vector3.DOWN * 9.0
	var fleck := BoxMesh.new()
	fleck.size = Vector3(0.043, 0.027, 0.035)
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color(0.68, 0.57, 0.45)
	fleck.material = earth
	dust.mesh = fleck
	impact.add_child(dust)
	dust.emitting = true

	var fade := impact.create_tween().set_parallel()
	fade.tween_property(ring, "scale", Vector3(2.5, 0.2, 2.5), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fade.tween_property(glow, "albedo_color:a", 0.0, 0.24)
	fade.chain().tween_interval(0.16)
	fade.chain().tween_callback(impact.queue_free)


func _add_wind(mesh: ImmediateMesh, base: PackedVector3Array, tip: PackedVector3Array, xf: Transform3D) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in tip.size():
		var u := float(i) / float(tip.size() - 1)
		var out := (xf.basis * (tip[i] - base[i])).normalized()
		var edge := xf * tip[i]
		mesh.surface_set_normal(out)
		mesh.surface_set_uv(Vector2(u, 1.01))
		mesh.surface_add_vertex(edge + out * 0.015)
		mesh.surface_set_normal(out)
		mesh.surface_set_uv(Vector2(u, 1.99))
		mesh.surface_add_vertex(edge + out * 0.23)
	mesh.surface_end()
	if tip.size() < 4:
		return
	# Tiny tapered flecks are released in order along the outer edge of the cut.
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, 9):
		var u := (float(i) + randf_range(-0.25, 0.25)) / 10.0
		var idx := clampi(roundi(u * (tip.size() - 1)), 1, tip.size() - 2)
		var out := (xf.basis * (tip[idx] - base[idx])).normalized()
		var tangent := (xf.basis * (tip[idx + 1] - tip[idx - 1])).normalized()
		var point := xf * tip[idx] + out * randf_range(0.035, 0.15)
		var length := randf_range(0.025, 0.055)
		var ends := [point - tangent * length, point + tangent * length,
			point + out * 0.013, point - out * 0.013]
		for corner: int in [0, 2, 1, 0, 1, 3]:
			mesh.surface_set_normal(out)
			mesh.surface_set_uv(Vector2(u, 2.4))
			mesh.surface_add_vertex(ends[corner])
	mesh.surface_end()


func _tick(delta: float) -> void:
	for i in range(_effects.size() - 1, -1, -1):
		var e: Array = _effects[i]
		e[2] += delta
		var age: float = e[2]
		var run: float = e[3]
		var mat: ShaderMaterial = e[1]
		var k := clampf(age / run, 0.0, 1.0)
		mat.set_shader_parameter(&"head", k + 0.0001)
		var f := clampf((age - run) / float(e[4]), 0.0, 1.0)
		mat.set_shader_parameter(&"fade", f)
		if f >= 1.0:
			(e[0] as Node).queue_free()
			_effects.remove_at(i)
