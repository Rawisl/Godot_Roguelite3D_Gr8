class_name EnemyExplosion
extends Node3D
## Reusable enemy detonation burst: a fast round flash at the bomb origin followed by three
## touching golden-ivory lobes, two small peripheral puffs, cooling ash puffs and one burst of
## round amber embers. All timing, transforms and shader uniforms are driven by elapsed game time.

@export_group("Timing")
@export var total_lifetime: float = 1.0
@export var flash_peak_time: float = 0.015
@export var flash_end_time: float = 0.09
@export var lobe_start_time: float = 0.02
@export var lobe_peak_time: float = 0.18
@export var lobe_cool_time: float = 0.28
@export var lobe_shrink_time: float = 0.42
@export var lobe_end_time: float = 0.80
@export var puff_start_time: float = 0.10
@export var puff_end_time: float = 0.28
@export var ember_emit_time: float = 0.08
@export var ember_max_lifetime: float = 0.85

@export_group("Layout")
@export var base_radius: float = 3.0
@export var up_bias: float = 0.1
## Offsets in the camera-facing plane (metres) whose centroid is zero.
@export var lobe_offsets: Array[Vector2] = [Vector2(0.0, 0.36), Vector2(-0.41, -0.18), Vector2(0.41, -0.18)]
@export var puff_offsets: Array[Vector2] = [Vector2(-0.72, 0.30), Vector2(0.72, -0.28)]
@export var lobe_cool_outward_drift: float = 0.32
@export var lobe_cool_downward_drift: float = 0.18

@export_group("Sizes")
@export var flash_start_diameter: float = 0.15
@export var flash_peak_diameter: float = 0.45
@export var lobe_start_diameter: float = 0.20
@export var lobe_peak_diameter: float = 1.16
@export var lobe_cool_diameter: float = 0.38
@export var lobe_end_diameter: float = 0.22
@export var puff_start_diameter: float = 0.14
@export var puff_peak_diameter: float = 0.26

@export_group("Embers")
@export var ember_count: int = 8
@export var ember_color_start: Color = Color(1.0, 0.690196, 0.180392, 1.0)
@export var ember_color_end: Color = Color(1.0, 0.690196, 0.180392, 0.0)
@export var ember_speed_min: float = 0.8
@export var ember_speed_max: float = 1.8
@export var ember_emission_radius: float = 0.35

@onready var flash_mesh: MeshInstance3D = $Flash
@onready var lobe_a: MeshInstance3D = $LobeA
@onready var lobe_b: MeshInstance3D = $LobeB
@onready var lobe_c: MeshInstance3D = $LobeC
@onready var puff_a: MeshInstance3D = $PuffA
@onready var puff_b: MeshInstance3D = $PuffB
@onready var embers: CPUParticles3D = $Embers

var elapsed: float = 0.0

var _playing: bool = false
var _reduced: bool = false
var _origin: Vector3 = Vector3.ZERO
var _radius: float = 3.0
var _damage_center: Vector3 = Vector3.ZERO
var _flicker: float = 1.0
var _embers_handled: bool = false
var _embers_started: bool = false
var _embers_end_age: float = 0.0
var _body_edge: float = 0.68
var _flash_edge: float = 0.52


func _ready() -> void:
	_cache_material_edges()
	_apply_ember_gradient()
	stop()


func _cache_material_edges() -> void:
	if flash_mesh == null:
		return
	var mat := flash_mesh.material_override as ShaderMaterial
	if mat == null:
		return
	var b: Variant = mat.get_shader_parameter(&"body_edge")
	if b is float or b is int:
		_body_edge = maxf(float(b), 0.05)
	var f: Variant = mat.get_shader_parameter(&"flash_edge")
	if f is float or f is int:
		_flash_edge = maxf(float(f), 0.05)


func _all_meshes() -> Array[MeshInstance3D]:
	var list: Array[MeshInstance3D] = []
	for m in [flash_mesh, lobe_a, lobe_b, lobe_c, puff_a, puff_b]:
		if m != null:
			list.append(m)
	return list


func _apply_ember_gradient() -> void:
	if embers == null:
		return
	var ramp := embers.color_ramp
	if ramp == null:
		ramp = Gradient.new()
		embers.color_ramp = ramp
	ramp.set_color(0, ember_color_start)
	ramp.set_color(1, ember_color_end)


## Starts one explosion at the captured bomb position with the given damage bounds.
func play(position: Vector3, radius: float, damage_center: Vector3, reduced: bool, flicker: float) -> void:
	stop()
	_cache_material_edges()
	_origin = position
	_radius = maxf(radius, 0.1)
	_damage_center = damage_center
	_reduced = reduced
	_flicker = flicker
	_playing = true
	elapsed = 0.0
	_embers_handled = false
	_embers_started = false
	_embers_end_age = 0.0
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
	_apply_visuals()


## Immediately hides and resets every quad and particle emitter so the slot is clean for reuse.
func stop() -> void:
	_playing = false
	_embers_handled = false
	_embers_started = false
	_embers_end_age = 0.0
	elapsed = 0.0
	visible = false
	for mesh in _all_meshes():
		mesh.visible = false
		mesh.set_instance_shader_parameter(&"fx_state", Vector4(0.0, 0.0, _flicker, 1.0))
	if embers != null:
		embers.emitting = false
		embers.restart()
		embers.emitting = false
		embers.visible = false


func is_playing() -> bool:
	return _playing


## Updates flicker live when the reduce_flash setting toggles during playback.
func set_flicker(flicker: float) -> void:
	_flicker = flicker
	if _playing:
		_apply_visuals()


## True once the single ember burst time is reached and the manager has not yet adjudicated budget.
func wants_embers() -> bool:
	return _playing and not _reduced and not _embers_handled and elapsed >= ember_emit_time


## Triggers the ember burst if allowed by the global budget; permanently skips for this play if denied.
func start_embers(allowed: bool) -> void:
	_embers_handled = true
	if not allowed or not _playing or _reduced or embers == null:
		return
	var scale_r := clampf(_radius / maxf(base_radius, 0.001), 0.1, 1.0)
	embers.amount = maxi(ember_count, 1)
	embers.lifetime = maxf(ember_max_lifetime, 0.05)
	embers.emission_sphere_radius = ember_emission_radius * scale_r
	embers.initial_velocity_min = ember_speed_min * scale_r
	embers.initial_velocity_max = ember_speed_max * scale_r
	_apply_ember_gradient()
	embers.global_position = _origin + Vector3.UP * up_bias * scale_r
	embers.visible = true
	embers.restart()
	embers.emitting = true
	_embers_started = true
	_embers_end_age = elapsed + ember_max_lifetime


## Conservative live particle count while the burst's particles can still be visible.
func active_particles() -> int:
	if not _playing or not _embers_started:
		return 0
	if elapsed >= _embers_end_age:
		return 0
	return ember_count


func _apply_visuals() -> void:
	var axes := _billboard_axes()
	var right: Vector3 = axes.right
	var up: Vector3 = axes.up
	var normal: Vector3 = axes.normal
	var cam_basis: Basis = axes.basis
	var size_scale := clampf(_radius / maxf(base_radius, 0.001), 0.25, 1.0)

	_update_flash(cam_basis, normal, size_scale)
	_update_lobes(cam_basis, right, up, normal, size_scale)
	_update_puffs(cam_basis, right, up, normal, size_scale)


func _update_flash(cam_basis: Basis, normal: Vector3, size_scale: float) -> void:
	if flash_mesh == null:
		return
	if elapsed >= flash_end_time:
		flash_mesh.visible = false
		flash_mesh.set_instance_shader_parameter(&"fx_state", Vector4(0.0, 0.0, _flicker, 1.0))
		return
	var diam: float
	var fade_val: float
	if elapsed <= flash_peak_time:
		var u := clampf(elapsed / maxf(flash_peak_time, 0.0001), 0.0, 1.0)
		diam = lerpf(flash_start_diameter, flash_peak_diameter, _ease_out_cubic(u)) * size_scale
		fade_val = 1.0
	else:
		var u := clampf((elapsed - flash_peak_time) / maxf(flash_end_time - flash_peak_time, 0.0001), 0.0, 1.0)
		diam = flash_peak_diameter * size_scale
		fade_val = pow(1.0 - u, 2.0)
	var quad_size := diam / _flash_edge
	flash_mesh.visible = true
	flash_mesh.global_position = _origin + normal * 0.04
	flash_mesh.global_basis = cam_basis * Basis.from_scale(Vector3(quad_size, 1.0, quad_size))
	_set_common_uniforms(flash_mesh, 0, fade_val, 0.0)


func _update_lobes(cam_basis: Basis, right: Vector3, up: Vector3, normal: Vector3, size_scale: float) -> void:
	var lobes: Array[MeshInstance3D] = [lobe_a, lobe_b, lobe_c]
	if elapsed < lobe_start_time or elapsed >= lobe_end_time:
		for lobe in lobes:
			if lobe != null:
				lobe.visible = false
				lobe.set_instance_shader_parameter(&"fx_state", Vector4(0.0, 0.0, _flicker, 1.0))
		return

	var diam := lobe_peak_diameter
	var offset_mult := 1.0
	var out_drift := 0.0
	var down_drift := 0.0
	var cool_val := 0.0
	var fade_val := 1.0

	if elapsed <= lobe_peak_time:
		var u := clampf((elapsed - lobe_start_time) / maxf(lobe_peak_time - lobe_start_time, 0.0001), 0.0, 1.0)
		var ease := _ease_out_cubic(u)
		diam = lerpf(lobe_start_diameter, lobe_peak_diameter, ease)
		offset_mult = lerpf(0.25, 1.0, ease)
	elif elapsed <= lobe_cool_time:
		var u := clampf((elapsed - lobe_peak_time) / maxf(lobe_cool_time - lobe_peak_time, 0.0001), 0.0, 1.0)
		diam = lerpf(lobe_peak_diameter, lobe_peak_diameter * 0.92, u)
		offset_mult = lerpf(1.0, 1.05, u)
		cool_val = lerpf(0.0, 0.35, u)
		fade_val = lerpf(1.0, 0.85, u)
	elif elapsed <= lobe_shrink_time:
		var u := clampf((elapsed - lobe_cool_time) / maxf(lobe_shrink_time - lobe_cool_time, 0.0001), 0.0, 1.0)
		var ease := _ease_out_cubic(u)
		diam = lerpf(lobe_peak_diameter * 0.92, lobe_cool_diameter, ease)
		offset_mult = 1.05
		out_drift = lobe_cool_outward_drift * ease
		down_drift = 0.05 * ease
		cool_val = lerpf(0.35, 0.78, ease)
		fade_val = lerpf(0.85, 0.24, ease)
	else:
		var u := clampf((elapsed - lobe_shrink_time) / maxf(lobe_end_time - lobe_shrink_time, 0.0001), 0.0, 1.0)
		diam = lerpf(lobe_cool_diameter, lobe_end_diameter, u)
		offset_mult = 1.05
		out_drift = lerpf(lobe_cool_outward_drift, lobe_cool_outward_drift + 0.04, u)
		down_drift = lerpf(0.05, lobe_cool_downward_drift, u)
		cool_val = lerpf(0.78, 1.0, clampf(u * 1.5, 0.0, 1.0))
		fade_val = 0.24 * pow(1.0 - u, 1.6)

	var quad_size := (diam * size_scale) / _body_edge
	var active_count := 2 if _reduced else 3
	for i in lobes.size():
		var lobe := lobes[i]
		if lobe == null:
			continue
		if i >= active_count:
			lobe.visible = false
			lobe.set_instance_shader_parameter(&"fx_state", Vector4(0.0, 0.0, _flicker, 1.0))
			continue
		var base_off := lobe_offsets[i] if i < lobe_offsets.size() else Vector2.ZERO
		var dir2 := base_off.normalized() if base_off.length_squared() > 0.0001 else Vector2.ZERO
		var off := (base_off * offset_mult + dir2 * out_drift) * size_scale
		var depth := float(i) * 0.01
		lobe.visible = true
		lobe.global_position = _origin + right * off.x + up * off.y + Vector3.UP * ((up_bias - down_drift) * size_scale) + normal * depth
		lobe.global_basis = cam_basis * Basis.from_scale(Vector3(quad_size, 1.0, quad_size))
		_set_common_uniforms(lobe, 1, fade_val, cool_val)


func _update_puffs(cam_basis: Basis, right: Vector3, up: Vector3, normal: Vector3, size_scale: float) -> void:
	var puffs: Array[MeshInstance3D] = [puff_a, puff_b]
	if _reduced or elapsed < puff_start_time or elapsed >= puff_end_time:
		for puff in puffs:
			if puff != null:
				puff.visible = false
				puff.set_instance_shader_parameter(&"fx_state", Vector4(0.0, 0.0, _flicker, 1.0))
		return

	var u := clampf((elapsed - puff_start_time) / maxf(puff_end_time - puff_start_time, 0.0001), 0.0, 1.0)
	var grow := _ease_out_cubic(clampf(u / 0.4, 0.0, 1.0))
	var diam := lerpf(puff_start_diameter, puff_peak_diameter, grow) * size_scale
	var fade_val := 1.0 - _smoothstep(0.35, 1.0, u)
	var cool_val := lerpf(0.15, 0.65, u)
	var quad_size := diam / _body_edge

	for i in puffs.size():
		var puff := puffs[i]
		if puff == null:
			continue
		var base_off := puff_offsets[i] if i < puff_offsets.size() else Vector2.ZERO
		var off := base_off * lerpf(0.8, 1.08, u) * size_scale
		var depth := 0.015 + float(i) * 0.01
		puff.visible = true
		puff.global_position = _origin + right * off.x + up * off.y + Vector3.UP * (up_bias * size_scale) + normal * depth
		puff.global_basis = cam_basis * Basis.from_scale(Vector3(quad_size, 1.0, quad_size))
		_set_common_uniforms(puff, 2, fade_val, cool_val)


func _set_common_uniforms(mesh: MeshInstance3D, layer_id: int, fade_val: float, cool_val: float) -> void:
	mesh.set_instance_shader_parameter(&"fx_state", Vector4(fade_val, cool_val, _flicker, float(layer_id)))
	mesh.set_instance_shader_parameter(&"fx_bounds", Vector4(_damage_center.x, _damage_center.z, _radius, _damage_center.y))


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


func _ease_out_cubic(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)


func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
