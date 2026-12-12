extends Node3D
## Sword slash effect that runs on its own along each hit's sweep path, not glued to the
## blade. At start it plays every combo clip on a hidden copy of the model and records its sweep.
## Most hits use the fast part of the arc. The finisher follows the tip through the floor.
## When a clip reaches its sweep, a ribbon is laid on the recorded path. The shader runs a head
## along it over `sweep_time` seconds, then erodes it over `fade_time`.

const SHADER := preload("res://art/vfx/fox_commander/combo7_trail.gdshader")
const SWING_SOUND := preload("res://audio/sfx/skills/sword.ogg")
const FINISHER_SOUND := preload("res://audio/sfx/skills/sword_long.ogg")
const SKILL_SFX := preload("res://audio/skill_sfx.gd")
const FLOOR_SOUND := preload("res://audio/sfx/skills/ground_pound_1.ogg")
const FINISHER_SWEEP_START := 0.17
const FINISHER_SWING_SPEED := 1.45

@export var support_color := Color(0.5412, 0.5922, 0.651)
## Part of the blade the ribbon covers, 0 at the hand and 1 at the tip.
@export var from := 0.15
@export var min_speed := 3.0
## Seconds the head takes to run the path (0 or less: as long as the blade took).
@export var sweep_time := 0.0
@export var fade_time := 0.36

var model: PackedScene
var player: AnimationPlayer
var fox: Node3D

var _paths := {}            # clip -> {t0, t1, base: PackedVector3Array, tip: PackedVector3Array}
var _clip := StringName()
var _spawned := false
var _swing_audio: AudioStreamPlayer
var _floor_audio: AudioStreamPlayer
var _floor_time := INF
var _floor_point := Vector3.ZERO
var _floor_played := false
var _effects: Array = []    # [mesh_instance, material, age, run, fade]


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	_swing_audio = AudioStreamPlayer.new()
	_swing_audio.bus = &"SFX"
	_swing_audio.volume_db = -8.0
	add_child(_swing_audio)
	_floor_audio = AudioStreamPlayer.new()
	_floor_audio.stream = FLOOR_SOUND
	_floor_audio.bus = &"SFX"
	_floor_audio.volume_db = -17.0
	_floor_audio.pitch_scale = 0.88
	add_child(_floor_audio)
	_record_paths()


func _record_paths() -> void:
	var ghost := model.instantiate() as Node3D
	ghost.visible = false
	add_child(ghost)
	var ap := ghost.find_child("AnimationPlayer", true, false) as AnimationPlayer
	# Sample the same clips that the visible fox plays.
	ap.remove_animation_library(&"")
	ap.add_animation_library(&"", player.get_animation_library(&""))
	var sw := ghost.find_child("FoxSword", true, false) as MeshInstance3D
	var box := sw.mesh.get_aabb()
	var axis := 0
	for i in 3:
		if box.size[i] > box.size[axis]:
			axis = i
	var tip_l := box.get_center()
	var base_l := box.get_center()
	tip_l[axis] = box.end[axis]
	base_l[axis] = box.position[axis]
	# The sword hangs off a bone attachment, which only follows the skeleton on its next update,
	# so the blade is placed from the hand bone's pose straight away instead.
	var skel := ghost.find_child("Skeleton3D", true, false) as Skeleton3D
	var bone := skel.find_bone("hand.R")
	var attach := sw.get_parent() as Node3D
	var rel := attach.global_transform.affine_inverse() * sw.global_transform
	var bone_rest := skel.global_transform.affine_inverse() * attach.global_transform
	var offset := skel.get_bone_global_pose(bone).affine_inverse() * bone_rest
	var step := 1.0 / 120.0
	for clip in ap.get_animation_list():
		if not String(clip).begins_with("Combo7_") or String(clip).ends_with("_src"):
			continue
		ap.play(clip)
		var length := ap.get_animation(clip).length
		var times: Array = []
		var bases: Array = []
		var tips: Array = []
		var t := 0.0
		while t <= length:
			ap.seek(t, true)
			var xf := ghost.global_transform.affine_inverse() * skel.global_transform \
				* skel.get_bone_global_pose(bone) * offset * rel
			times.append(t)
			bases.append(xf * base_l)
			tips.append(xf * tip_l)
			t += step
		# The sweep is the longest stretch near the clip's top blade speed (the wind-up and the
		# recovery move too, but much slower).
		var speeds: Array = [0.0]
		var top := 0.0
		for i in range(1, tips.size()):
			var v: float = (tips[i] as Vector3).distance_to(tips[i - 1]) / step
			speeds.append(v)
			top = maxf(top, v)
		var gate := maxf(min_speed, top * 0.4)
		var best := Vector2i(-1, -1)
		var run_start := -1
		for i in range(1, tips.size()):
			var fast: bool = float(speeds[i]) >= gate
			if fast and run_start < 0:
				run_start = i - 1
			if (not fast or i == tips.size() - 1) and run_start >= 0:
				var end := i if fast else i - 1
				if end - run_start > best.y - best.x:
					best = Vector2i(run_start, end)
				run_start = -1
		if clip == &"Combo7_7":
			var crossing := _floor_crossing(tips)
			if crossing >= 0:
				var first := mini(times.bsearch(FINISHER_SWEEP_START), crossing - 1)
				best = _floor_sweep(tips, crossing, first)
				var above: Vector3 = tips[crossing - 1]
				var below: Vector3 = tips[crossing]
				var weight := above.y / (above.y - below.y)
				_floor_time = lerpf(times[crossing - 1], times[crossing], weight)
				_floor_point = above.lerp(below, weight)
		if best.x < 0:
			continue
		var b := PackedVector3Array()
		var p := PackedVector3Array()
		for i in range(best.x, best.y + 1):
			b.append((bases[i] as Vector3).lerp(tips[i], from))
			p.append(tips[i])
		_paths[clip] = {"t0": times[best.x], "t1": times[best.y], "base": b, "tip": p}
	ghost.queue_free()


func _floor_crossing(tips: Array) -> int:
	for i in range(1, tips.size()):
		if (tips[i - 1] as Vector3).y > 0.0 and (tips[i] as Vector3).y <= 0.0:
			return i
	return -1


func _floor_sweep(tips: Array, crossing: int, first: int) -> Vector2i:
	# Continue the trail until the sword emerges or the clip ends below the floor.
	for i in range(crossing + 1, tips.size()):
		if (tips[i] as Vector3).y > 0.0:
			return Vector2i(first, i)
	return Vector2i(first, tips.size() - 1)


func _process(delta: float) -> void:
	_tick(delta)
	if player == null or fox == null:
		return
	if player.current_animation != _clip:
		_clip = player.current_animation
		_spawned = false
		_floor_played = false
	if _clip == &"Combo7_7" and not _floor_played and player.current_animation_position >= _floor_time:
		_floor_played = true
		_spawn_floor_impact()
	if _spawned or not _paths.has(_clip):
		return
	var path: Dictionary = _paths[_clip]
	if player.current_animation_position >= float(path.t0):
		_spawned = true
		var finisher := _clip == &"Combo7_7"
		_swing_audio.stream = FINISHER_SOUND if finisher else SWING_SOUND
		var pitch := 1.0 - SKILL_SFX.PITCH_JITTER
		_swing_audio.pitch_scale = randf_range(pitch, 1.0 + SKILL_SFX.PITCH_JITTER)
		if finisher:
			_swing_audio.pitch_scale *= SKILL_SFX.FINISHER_PITCH
		_swing_audio.play()
		_spawn(path)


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
	var finisher := _clip == &"Combo7_7"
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
	_floor_audio.play()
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
	impact.add_child(ring)

	var dust := CPUParticles3D.new()
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.amount = 18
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
