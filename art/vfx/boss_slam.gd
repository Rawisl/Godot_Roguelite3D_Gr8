class_name BossSlam
extends Node3D
## Reusable Bulwark ground slam presentation: brief contact glow, fixed branching dark cracks fading
## out, a broad pressure band with wind streaks that ends exactly at the slam radius, soft ash-grey
## dust puffs, and one unshaded rock chip burst. Floor content stays inside the slam radius.

@export_group("Timing")
@export var total_lifetime: float = 2.5
@export var flash_peak_time: float = 0.04
@export var flash_end_time: float = 0.22
@export var crack_reveal_start: float = 0.02
@export var crack_reveal_end: float = 0.18
@export var crack_cool_start: float = 0.25
@export var crack_cool_end: float = 0.70
@export var crack_stone_time: float = 1.00
@export var crack_faint_time: float = 1.80
@export var crack_end_time: float = 2.50
@export var air_start_time: float = 0.08
@export var air_peak_time: float = 0.18
@export var air_fade_time: float = 0.45
@export var air_end_time: float = 0.47
@export var dust_start_time: float = 0.10
@export var dust_rise_time: float = 0.24
@export var dust_broad_time: float = 0.55
@export var dust_settle_time: float = 1.00
@export var dust_end_time: float = 2.50
@export var rock_emit_time: float = 0.10
@export var rock_max_lifetime: float = 1.45

@export_group("Layout")
@export var base_radius: float = 3.0
@export var ground_padding_ratio: float = 1.15
@export var ground_y_offset: float = 0.025
@export var crack_count: int = 6
@export var dust_lobe_count: int = 8
@export var dust_lobe_min_radius: float = 0.30
@export var dust_lobe_max_radius: float = 0.55

@export_group("Sizes")
@export var flash_diameter: float = 0.36
@export var crack_main_width: float = 0.042
@export var crack_fork_width: float = 0.018
@export var crack_halo_width: float = 0.036
@export var crack_min_reach_ratio: float = 0.55
@export var crack_max_reach_ratio: float = 0.85
@export var air_leading_width: float = 0.06
## Pressure band thickness as a ratio of the slam radius.
@export var air_trail_width: float = 0.34
@export var air_wobble_amp: float = 0.025
@export var air_streak_height: float = 0.16
@export var dust_lobe_width: float = 1.55
@export var dust_peak_height: float = 0.92
@export var dust_settled_height: float = 0.28
@export var dust_drift_start_ratio: float = 0.35
@export var dust_drift_end_ratio: float = 0.75
@export var dust_max_spread_ratio: float = 1.80

@export_group("Opacity")
@export var flash_alpha: float = 0.6
@export var crack_alpha: float = 0.95
@export var crack_halo_alpha: float = 0.45
@export var air_leading_alpha: float = 0.62
@export var air_trail_alpha: float = 0.18
@export var dust_peak_alpha: float = 0.6

@export_group("Rocks")
@export var rock_count: int = 8
@export var rock_diameter_min: float = 0.06
@export var rock_diameter_max: float = 0.11
@export var rock_hop_height: float = 0.45
@export var rock_max_travel_ratio: float = 0.72

@onready var ground_mesh: MeshInstance3D = $Ground
@onready var dust_a_mesh: MeshInstance3D = $DustA
@onready var dust_b_mesh: MeshInstance3D = $DustB
@onready var rocks: CPUParticles3D = $Rocks

var elapsed: float = 0.0
var spawn_order: int = 0

var _playing: bool = false
var _reduced: bool = false
var _origin: Vector3 = Vector3.ZERO
var _radius: float = 3.0
var _flicker: float = 1.0
var _contact_suppressed: bool = false
var _seed: float = 0.17
var _play_counter: int = 0
var _rocks_handled: bool = false
var _rocks_started: bool = false
var _rocks_end_age: float = 0.0
var _active_rock_count: int = 0
var _quad_material: ShaderMaterial = null


func _ready() -> void:
	_ensure_quad_material()
	_configure_rock_gradient()
	stop()


func _ensure_quad_material() -> void:
	if _quad_material == null:
		var source_mat: ShaderMaterial = null
		for mesh in _all_meshes():
			if mesh.material_override is ShaderMaterial:
				source_mat = mesh.material_override as ShaderMaterial
				break
		if source_mat != null:
			_quad_material = source_mat.duplicate() as ShaderMaterial
			for mesh in _all_meshes():
				mesh.material_override = _quad_material
	if _quad_material != null:
		_sync_material_config()


func _sync_material_config() -> void:
	if _quad_material == null:
		return
	_quad_material.set_shader_parameter(&"rock_mode", 0.0)
	_quad_material.set_shader_parameter(&"base_radius", base_radius)
	_quad_material.set_shader_parameter(&"ground_padding_ratio", ground_padding_ratio)
	_quad_material.set_shader_parameter(&"flash_peak_time", flash_peak_time)
	_quad_material.set_shader_parameter(&"flash_end_time", flash_end_time)
	_quad_material.set_shader_parameter(&"flash_diameter", flash_diameter)
	_quad_material.set_shader_parameter(&"flash_alpha", flash_alpha)
	_quad_material.set_shader_parameter(&"crack_reveal_start", crack_reveal_start)
	_quad_material.set_shader_parameter(&"crack_reveal_end", crack_reveal_end)
	_quad_material.set_shader_parameter(&"crack_cool_start", crack_cool_start)
	_quad_material.set_shader_parameter(&"crack_cool_end", crack_cool_end)
	_quad_material.set_shader_parameter(&"crack_stone_time", crack_stone_time)
	_quad_material.set_shader_parameter(&"crack_faint_time", crack_faint_time)
	_quad_material.set_shader_parameter(&"crack_end_time", crack_end_time)
	_quad_material.set_shader_parameter(&"crack_main_width", crack_main_width)
	_quad_material.set_shader_parameter(&"crack_fork_width", crack_fork_width)
	_quad_material.set_shader_parameter(&"crack_halo_width", crack_halo_width)
	_quad_material.set_shader_parameter(&"crack_min_reach_ratio", crack_min_reach_ratio)
	_quad_material.set_shader_parameter(&"crack_max_reach_ratio", crack_max_reach_ratio)
	_quad_material.set_shader_parameter(&"crack_alpha", crack_alpha)
	_quad_material.set_shader_parameter(&"crack_halo_alpha", crack_halo_alpha)
	_quad_material.set_shader_parameter(&"air_start_time", air_start_time)
	_quad_material.set_shader_parameter(&"air_peak_time", air_peak_time)
	_quad_material.set_shader_parameter(&"air_fade_time", air_fade_time)
	_quad_material.set_shader_parameter(&"air_end_time", air_end_time)
	_quad_material.set_shader_parameter(&"air_leading_width", air_leading_width)
	_quad_material.set_shader_parameter(&"air_trail_width", air_trail_width)
	_quad_material.set_shader_parameter(&"air_wobble_amp", air_wobble_amp)
	_quad_material.set_shader_parameter(&"air_streak_height", air_streak_height)
	_quad_material.set_shader_parameter(&"air_leading_alpha", air_leading_alpha)
	_quad_material.set_shader_parameter(&"air_trail_alpha", air_trail_alpha)
	_quad_material.set_shader_parameter(&"dust_start_time", dust_start_time)
	_quad_material.set_shader_parameter(&"dust_rise_time", dust_rise_time)
	_quad_material.set_shader_parameter(&"dust_broad_time", dust_broad_time)
	_quad_material.set_shader_parameter(&"dust_settle_time", dust_settle_time)
	_quad_material.set_shader_parameter(&"dust_end_time", dust_end_time)
	_quad_material.set_shader_parameter(&"dust_lobe_width", dust_lobe_width)
	_quad_material.set_shader_parameter(&"dust_lobe_count", dust_lobe_count)
	_quad_material.set_shader_parameter(&"dust_lobe_min_radius", dust_lobe_min_radius)
	_quad_material.set_shader_parameter(&"dust_lobe_max_radius", dust_lobe_max_radius)
	_quad_material.set_shader_parameter(&"dust_peak_height", dust_peak_height)
	_quad_material.set_shader_parameter(&"dust_settled_height", dust_settled_height)
	_quad_material.set_shader_parameter(&"dust_drift_start_ratio", dust_drift_start_ratio)
	_quad_material.set_shader_parameter(&"dust_drift_end_ratio", dust_drift_end_ratio)
	_quad_material.set_shader_parameter(&"dust_max_spread_ratio", dust_max_spread_ratio)
	_quad_material.set_shader_parameter(&"dust_peak_alpha", dust_peak_alpha)


func _configure_rock_gradient() -> void:
	if rocks == null:
		return
	var ramp := rocks.color_ramp
	if ramp == null:
		ramp = Gradient.new()
		rocks.color_ramp = ramp
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 0.82, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.25),
		Color(1.0, 1.0, 1.0, 0.0),
	])


func _all_meshes() -> Array[MeshInstance3D]:
	var list: Array[MeshInstance3D] = []
	for m in [ground_mesh, dust_a_mesh, dust_b_mesh]:
		if m != null:
			list.append(m)
	return list


## Starts one slam presentation at the captured world contact point and radius.
func play(position: Vector3, radius: float, reduced: bool, flicker: float) -> void:
	stop()
	_ensure_quad_material()
	_play_counter += 1
	_seed = fposmod(sin(float(_play_counter) * 12.9898 + 0.713) * 43758.5453, 1.0)
	_origin = position
	_radius = maxf(radius, 0.1)
	_reduced = reduced
	_flicker = clampf(flicker, 0.0, 1.0)
	_contact_suppressed = _flicker < 0.5
	_playing = true
	elapsed = 0.0
	_rocks_handled = reduced
	_rocks_started = false
	_rocks_end_age = 0.0
	_active_rock_count = 0
	global_position = _origin
	visible = true
	_apply_visuals()


## Advances playback by delta game seconds.
func advance(delta: float) -> void:
	if not _playing:
		return
	elapsed += delta
	if elapsed >= total_lifetime:
		stop()
		return
	var t_scale := _time_scale()
	if not _reduced and not _rocks_handled and elapsed >= (rock_emit_time + rock_max_lifetime) * t_scale:
		_rocks_handled = true
	_apply_visuals()


## Immediately hides and resets every quad and particle emitter so the slot is clean for reuse.
func stop() -> void:
	_playing = false
	_rocks_handled = false
	_rocks_started = false
	_rocks_end_age = 0.0
	_active_rock_count = 0
	_contact_suppressed = false
	elapsed = 0.0
	visible = false
	for i in _all_meshes().size():
		var mesh := _all_meshes()[i]
		mesh.visible = false
		mesh.set_instance_shader_parameter(&"fx_state", Vector4(0.0, 0.0, _flicker, float(i)))
		mesh.set_instance_shader_parameter(&"fx_shape", Vector4(_seed, 1.0, 0.0, 0.0))
	if rocks != null:
		rocks.emitting = false
		rocks.restart()
		rocks.emitting = false
		rocks.visible = false


func is_playing() -> bool:
	return _playing


## Updates flicker live when reduce_flash turns on, without re-enabling a suppressed contact mid-play.
func set_flicker(flicker: float) -> void:
	var clamped := clampf(flicker, 0.0, 1.0)
	if _playing:
		if clamped < 0.5:
			_flicker = 0.0
			_contact_suppressed = true
			_apply_visuals()
		elif not _contact_suppressed:
			_flicker = clamped
			_apply_visuals()
	else:
		_flicker = clamped


## True once the single rock burst time is reached and the manager has not yet adjudicated budget.
func wants_rocks() -> bool:
	if not _playing or _reduced or _rocks_handled:
		return false
	var ref_age := get_reference_age()
	return ref_age >= rock_emit_time and ref_age < (rock_emit_time + rock_max_lifetime)


## Triggers the rock burst if allowed by the global budget; permanently skips for this play if denied.
func start_rocks(allowed: bool) -> void:
	_rocks_handled = true
	if not allowed or not _playing or _reduced or rocks == null:
		_active_rock_count = 0
		return
	var s := _radius_scale()
	var t_scale := _time_scale()
	var count := get_rock_budget_cost()
	var life_s := clampf(rock_max_lifetime * t_scale, 0.05, maxf(total_lifetime - elapsed, 0.05))
	var hop_h := clampf(rock_hop_height, 0.25, 0.60) * s
	var grav := 2.4 * s / (t_scale * t_scale)
	var v_up := sqrt(2.0 * grav * hop_h) * 1.45
	var max_horiz := rock_max_travel_ratio * _radius
	var damp := 1.5 / t_scale
	var v_max := minf(v_up * 1.15, max_horiz * damp * 1.35)
	var v_min := v_max * 0.74

	rocks.amount = count
	rocks.lifetime = life_s
	rocks.speed_scale = 1.0
	rocks.emission_sphere_radius = clampf(0.18 * _radius, 0.05, 0.30 * _radius)
	rocks.direction = Vector3(0.0, 1.0, 0.0)
	rocks.spread = 45.0
	rocks.gravity = Vector3(0.0, -grav, 0.0)
	rocks.damping_min = damp * 0.9
	rocks.damping_max = damp * 1.25
	rocks.initial_velocity_min = v_min
	rocks.initial_velocity_max = maxf(v_max, v_min + 0.05)
	var base_diam := 0.09
	rocks.scale_amount_min = (rock_diameter_min / base_diam) * s
	rocks.scale_amount_max = (rock_diameter_max / base_diam) * s
	_configure_rock_gradient()
	rocks.global_position = _origin + Vector3.UP * (0.08 * s)
	rocks.visible = true
	rocks.restart()
	rocks.emitting = true
	_rocks_started = true
	_active_rock_count = count
	_rocks_end_age = elapsed + life_s


## Conservative live particle count while the burst's particles can still be visible.
func active_particles() -> int:
	if not _playing or not _rocks_started:
		return 0
	if elapsed >= _rocks_end_age:
		return 0
	return _active_rock_count


func get_rock_budget_cost() -> int:
	return clampi(rock_count, 6, 8)


func get_reference_age() -> float:
	return elapsed / _time_scale()


func is_past_air_phase() -> bool:
	return _playing and get_reference_age() >= air_end_time


func get_seed() -> float:
	return _seed


func _time_scale() -> float:
	return maxf(total_lifetime, 0.001) / 2.5


func _radius_scale() -> float:
	return _radius / maxf(base_radius, 0.001)


func _apply_visuals() -> void:
	var s := _radius_scale()
	var ref_age := get_reference_age()
	var axes := _billboard_axes()
	var up: Vector3 = axes.up
	var normal: Vector3 = axes.normal
	var cam_basis: Basis = axes.basis

	_update_ground(ref_age, s)
	_update_dust(dust_a_mesh, 1, ref_age, s, cam_basis, up, normal, _dust_offset(1), true)
	_update_dust(dust_b_mesh, 2, ref_age, s, cam_basis, up, normal, _dust_offset(2), not _reduced)


func _update_ground(ref_age: float, s: float) -> void:
	if ground_mesh == null:
		return
	var quad_size := 2.0 * _radius * ground_padding_ratio
	ground_mesh.visible = true
	ground_mesh.global_position = _origin + Vector3(0.0, ground_y_offset, 0.0)
	ground_mesh.global_basis = Basis.from_scale(Vector3(quad_size, 1.0, quad_size))
	_set_quad_uniforms(ground_mesh, 0, ref_age, 1.0, s, 1.0)


func _update_dust(mesh: MeshInstance3D, layer_id: int, ref_age: float, s: float,
		cam_basis: Basis, up: Vector3, normal: Vector3, offset: Vector3, enabled: bool) -> void:
	if mesh == null:
		return
	if not enabled or ref_age < minf(air_start_time, dust_start_time) or ref_age >= dust_end_time:
		mesh.visible = false
		_set_quad_uniforms(mesh, layer_id, ref_age, 0.0, s, 0.0)
		return
	var quad_w := 2.0 * _radius * ground_padding_ratio
	var world_h := dust_peak_height * s
	var up_y := clampf(absf(up.y), 0.55, 1.0)
	var quad_h := world_h / up_y
	mesh.visible = true
	mesh.global_position = _origin + up * (quad_h * 0.5) + offset
	mesh.global_basis = cam_basis * Basis.from_scale(Vector3(quad_w, 1.0, quad_h))
	_set_quad_uniforms(mesh, layer_id, ref_age, 1.0, s, 1.0)


## Seeded floor offset of a dust quad around the impact centre. The two quads sit at different
## angles (roughly opposite sides) and distances so their lobes overlap without lining up.
func _dust_offset(layer_id: int) -> Vector3:
	var h := fposmod(sin((_seed * 91.7 + float(layer_id) * 37.3) * 12.9898) * 43758.5453, 1.0)
	var h2 := fposmod(sin((_seed * 53.1 + float(layer_id) * 17.9) * 78.233) * 43758.5453, 1.0)
	var angle := _seed * TAU + (0.0 if layer_id == 1 else PI) + (h - 0.5) * 1.2
	var dist := (0.15 + 0.30 * h2) * _radius
	return Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)


func _set_quad_uniforms(mesh: MeshInstance3D, layer_id: int, ref_age: float,
		opacity: float, s: float, intensity: float) -> void:
	mesh.set_instance_shader_parameter(&"fx_state", Vector4(ref_age, opacity, _flicker, float(layer_id)))
	mesh.set_instance_shader_parameter(&"fx_shape", Vector4(_seed, s, intensity, 0.0))


func _billboard_axes() -> Dictionary:
	var to_cam := Vector3(0.0, 0.6, 0.8).normalized()
	var up_hint := Vector3.UP
	var viewport := get_viewport() if is_inside_tree() else null
	var cam := viewport.get_camera_3d() if viewport != null else null
	if cam != null and is_instance_valid(cam):
		if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
			to_cam = cam.global_basis.z.normalized()
		else:
			var diff := cam.global_position - _origin
			to_cam = diff.normalized() if diff.length_squared() > 0.0001 else cam.global_basis.z.normalized()
		up_hint = cam.global_basis.y.normalized()
	if absf(to_cam.dot(up_hint)) > 0.999:
		up_hint = Vector3.FORWARD if absf(to_cam.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var right := up_hint.cross(to_cam).normalized()
	var up := to_cam.cross(right).normalized()
	return {"right": right, "up": up, "normal": to_cam, "basis": Basis(right, to_cam, -up)}
