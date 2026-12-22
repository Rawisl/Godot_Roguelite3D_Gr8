class_name BossSlam
extends Node3D
## Reusable Bulwark ground slam presentation: brief contact glow, fixed branching dark cracks fading
## out, a broad pressure band with wind streaks that ends exactly at the slam radius, edge-on air
## streaks on one small upright quad, a one-shot burst of soft ash-grey 3D smoke puffs, and one
## unshaded rock chip burst. Floor content stays inside the slam radius.
## Skills reuse it too: the Layers flags turn single parts off, and apply_palette recolours one
## instance from a SkillPalette (on its own material copies, so the boss keeps its colours).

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
## Seconds (on the same timeline) the pressure band stays at the slam radius after air_end_time,
## fading out over them; 0 = it is gone as its front gets there.
@export var air_linger_time: float = 0.0
@export var dust_start_time: float = 0.10
@export var dust_end_time: float = 2.50
@export var rock_emit_time: float = 0.10
@export var rock_max_lifetime: float = 1.45

@export_group("Layout")
@export var base_radius: float = 3.0
@export var ground_padding_ratio: float = 1.15
@export var ground_y_offset: float = 0.025
@export var crack_count: int = 6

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
## Height in metres (at R = 3) of the upright quad carrying the air streaks.
@export var streak_quad_height: float = 0.5

@export_group("Opacity")
@export var flash_alpha: float = 0.6
@export var crack_alpha: float = 0.95
@export var crack_halo_alpha: float = 0.45
@export var air_leading_alpha: float = 0.62
@export var air_trail_alpha: float = 0.18

@export_group("Dust")
## Puffs per slam; clamped to 24..32 and requested from the particle budget as one secondary burst.
@export var dust_count: int = 32
## Puff emission disc radius as a ratio of the slam radius (puff size and drift keep it inside R).
@export var dust_emission_ratio: float = 0.55
## Emission disc centre height and vertical thickness in metres at R = 3.
@export var dust_start_height: float = 0.10
@export var dust_height_range: float = 0.20
## Puff diameter range in metres at R = 3 once fully grown (the colour ramp fades them out).
@export var dust_diameter_min: float = 1.20
@export var dust_diameter_max: float = 1.80
## Initial puff speed and drag at R = 3 (m/s and m/s^2).
@export var dust_speed_min: float = 0.35
@export var dust_speed_max: float = 0.70
@export var dust_drag_min: float = 0.80
@export var dust_drag_max: float = 1.20

@export_group("Rocks")
@export var rock_count: int = 8
@export var rock_diameter_min: float = 0.06
@export var rock_diameter_max: float = 0.11
@export var rock_hop_height: float = 0.45
@export var rock_max_travel_ratio: float = 0.72

@export_group("Layers")
## Parts drawn by this instance. The boss uses them all.
@export var show_cracks: bool = true
@export var show_flash: bool = true
@export var show_air: bool = true
@export var show_dust: bool = true
@export var show_rocks: bool = true
## Puff size multiplier on top of the dust diameters, for a thicker cloud.
@export var dust_size_scale: float = 1.0
## How far apply_palette pulls the grey dust towards the palette's mid colour, 0..1.
@export_range(0.0, 1.0) var dust_tint: float = 0.35

@onready var ground_mesh: MeshInstance3D = $Ground
@onready var streaks_mesh: MeshInstance3D = $Streaks
@onready var dust: CPUParticles3D = $Dust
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
var _dust_handled: bool = false
var _dust_started: bool = false
var _dust_end_age: float = 0.0
var _active_dust_count: int = 0
## One material copy per quad, so the ground and the air streaks keep their own packed state.
var _quad_materials: Array[ShaderMaterial] = []


func _ready() -> void:
	_ensure_quad_material()
	_configure_rock_gradient()
	stop()


func _ensure_quad_material() -> void:
	if _quad_materials.is_empty():
		var source_mat: ShaderMaterial = null
		for mesh in _all_meshes():
			if mesh.material_override is ShaderMaterial:
				source_mat = mesh.material_override as ShaderMaterial
				break
		if source_mat != null:
			for mesh in _all_meshes():
				var copy := source_mat.duplicate() as ShaderMaterial
				mesh.material_override = copy
				_quad_materials.append(copy)
	if not _quad_materials.is_empty():
		_sync_material_config()


## Writes a packed value on the quad's own material copy (made in _ensure_quad_material).
func _set_quad_param(mesh: MeshInstance3D, name: StringName, value: Variant) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material != null:
		material.set_shader_parameter(name, value)


func _sync_material_config() -> void:
	for material in _quad_materials:
		_sync_one_material(material)


func _sync_one_material(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"rock_mode", 0.0)
	material.set_shader_parameter(&"base_radius", base_radius)
	material.set_shader_parameter(&"ground_padding_ratio", ground_padding_ratio)
	material.set_shader_parameter(&"flash_peak_time", flash_peak_time)
	material.set_shader_parameter(&"flash_end_time", flash_end_time)
	material.set_shader_parameter(&"flash_diameter", flash_diameter)
	material.set_shader_parameter(&"flash_alpha", flash_alpha)
	material.set_shader_parameter(&"crack_reveal_start", crack_reveal_start)
	material.set_shader_parameter(&"crack_reveal_end", crack_reveal_end)
	material.set_shader_parameter(&"crack_cool_start", crack_cool_start)
	material.set_shader_parameter(&"crack_cool_end", crack_cool_end)
	material.set_shader_parameter(&"crack_stone_time", crack_stone_time)
	material.set_shader_parameter(&"crack_faint_time", crack_faint_time)
	material.set_shader_parameter(&"crack_end_time", crack_end_time)
	material.set_shader_parameter(&"crack_main_width", crack_main_width)
	material.set_shader_parameter(&"crack_fork_width", crack_fork_width)
	material.set_shader_parameter(&"crack_halo_width", crack_halo_width)
	material.set_shader_parameter(&"crack_min_reach_ratio", crack_min_reach_ratio)
	material.set_shader_parameter(&"crack_max_reach_ratio", crack_max_reach_ratio)
	material.set_shader_parameter(&"crack_alpha", crack_alpha)
	material.set_shader_parameter(&"crack_halo_alpha", crack_halo_alpha)
	material.set_shader_parameter(&"air_start_time", air_start_time)
	material.set_shader_parameter(&"air_peak_time", air_peak_time)
	material.set_shader_parameter(&"air_fade_time", air_fade_time)
	material.set_shader_parameter(&"air_end_time", air_end_time)
	material.set_shader_parameter(&"air_linger_time", air_linger_time)
	material.set_shader_parameter(&"air_leading_width", air_leading_width)
	material.set_shader_parameter(&"air_trail_width", air_trail_width)
	material.set_shader_parameter(&"air_wobble_amp", air_wobble_amp)
	material.set_shader_parameter(&"air_streak_height", air_streak_height)
	material.set_shader_parameter(&"air_leading_alpha", air_leading_alpha)
	material.set_shader_parameter(&"air_trail_alpha", air_trail_alpha)
	material.set_shader_parameter(&"streak_quad_height", streak_quad_height)
	material.set_shader_parameter(&"crack_mix", 1.0 if show_cracks else 0.0)
	material.set_shader_parameter(&"flash_mix", 1.0 if show_flash else 0.0)
	material.set_shader_parameter(&"air_mix", 1.0 if show_air else 0.0)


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


## Recolours this instance from a skill palette: flash core, glowing crack edges, the air rush,
## the rock chips, and the dust pulled dust_tint of the way towards the palette. Call it after the
## node is in the tree; the rock mesh and the dust ramp are copied first, so other slams keep theirs.
func apply_palette(palette: SkillPalette) -> void:
	if palette == null:
		return
	_ensure_quad_material()
	for material in _quad_materials:
		material.set_shader_parameter(&"core_color", palette.core)
		material.set_shader_parameter(&"crack_rim_color", palette.band)
		material.set_shader_parameter(&"crack_halo_color", palette.mid)
		material.set_shader_parameter(&"crack_stone_color", palette.tail)
		material.set_shader_parameter(&"shockwave_color", palette.rim)
	set_rock_color(palette.shard)
	if dust != null and dust.color_ramp != null:
		var ramp := dust.color_ramp.duplicate() as Gradient
		for i in ramp.get_point_count():
			var c := ramp.get_color(i)
			var tinted := Color(c.r, c.g, c.b).lerp(palette.mid, dust_tint)
			ramp.set_color(i, Color(tinted, c.a))
		dust.color_ramp = ramp


## Colours of the cracks alone (their glowing edge, the halo round them and their dark core), on
## this instance's own material copies; call it after apply_palette to keep the rest of the palette.
func set_crack_colors(edge: Color, halo: Color, core: Color) -> void:
	_ensure_quad_material()
	for material in _quad_materials:
		material.set_shader_parameter(&"crack_rim_color", edge)
		material.set_shader_parameter(&"crack_halo_color", halo)
		material.set_shader_parameter(&"crack_stone_color", core)


## Colour of the rock chips alone, on this instance's own copy of the mesh and material; call it
## after apply_palette to keep the rest of the palette.
func set_rock_color(color: Color) -> void:
	if rocks != null and rocks.mesh != null:
		var rock_mesh := rocks.mesh.duplicate() as PrimitiveMesh
		var rock_mat := rock_mesh.material.duplicate() as ShaderMaterial if rock_mesh.material is ShaderMaterial else null
		if rock_mat != null:
			rock_mat.set_shader_parameter(&"rock_color", color)
			rock_mesh.material = rock_mat
		rocks.mesh = rock_mesh


func _all_meshes() -> Array[MeshInstance3D]:
	var list: Array[MeshInstance3D] = []
	for m in [ground_mesh, streaks_mesh]:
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
	_rocks_handled = reduced or not show_rocks
	_rocks_started = false
	_rocks_end_age = 0.0
	_active_rock_count = 0
	_dust_handled = reduced or not show_dust
	_dust_started = false
	_dust_end_age = 0.0
	_active_dust_count = 0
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
	if not _reduced and not _dust_handled and get_reference_age() >= dust_end_time:
		_dust_handled = true
	_apply_visuals()


## Immediately hides and resets every quad and particle emitter so the slot is clean for reuse.
func stop() -> void:
	_playing = false
	_rocks_handled = false
	_rocks_started = false
	_rocks_end_age = 0.0
	_active_rock_count = 0
	_dust_handled = false
	_dust_started = false
	_dust_end_age = 0.0
	_active_dust_count = 0
	_contact_suppressed = false
	elapsed = 0.0
	visible = false
	for i in _all_meshes().size():
		var mesh := _all_meshes()[i]
		mesh.visible = false
		_set_quad_param(mesh, &"fx_state", Vector4(0.0, 0.0, _flicker, float(i)))
		_set_quad_param(mesh, &"fx_shape", Vector4(_seed, 1.0, 0.0, 0.0))
	if rocks != null:
		rocks.emitting = false
		rocks.restart()
		rocks.emitting = false
		rocks.visible = false
	if dust != null:
		dust.emitting = false
		dust.restart()
		dust.emitting = false
		dust.visible = false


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


## True once the dust start time is reached and the manager has not yet adjudicated budget.
func wants_dust() -> bool:
	if not _playing or _reduced or _dust_handled:
		return false
	var ref_age := get_reference_age()
	return ref_age >= dust_start_time and ref_age < dust_end_time


## Triggers the dust burst if allowed by the global budget; permanently skips for this play if denied.
func start_dust(allowed: bool) -> void:
	_dust_handled = true
	if not allowed or not _playing or _reduced or dust == null:
		_active_dust_count = 0
		return
	var s := _radius_scale()
	var t_scale := _time_scale()
	var count := get_dust_budget_cost()
	var life_s := clampf((dust_end_time - dust_start_time) * t_scale, 0.05, maxf(total_lifetime - elapsed, 0.05))

	dust.amount = count
	dust.lifetime = life_s
	dust.speed_scale = 1.0
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = get_dust_emission_radius()
	dust.emission_ring_inner_radius = 0.0
	dust.emission_ring_height = dust_height_range * s
	dust.direction = Vector3.UP
	dust.spread = 75.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = dust_speed_min * s / t_scale
	dust.initial_velocity_max = maxf(dust_speed_max * s / t_scale, dust.initial_velocity_min + 0.01)
	dust.damping_min = dust_drag_min * s / (t_scale * t_scale)
	dust.damping_max = maxf(dust_drag_max * s / (t_scale * t_scale), dust.damping_min + 0.01)
	dust.scale_amount_min = dust_diameter_min * s * dust_size_scale
	dust.scale_amount_max = maxf(dust_diameter_max * s * dust_size_scale, dust.scale_amount_min)
	dust.global_position = _origin + Vector3.UP * (dust_start_height * s)
	dust.visible = true
	dust.restart()
	dust.emitting = true
	_dust_started = true
	_active_dust_count = count
	_dust_end_age = elapsed + life_s


## Conservative live particle count (rocks plus dust) while a burst's particles can still be visible.
func active_particles() -> int:
	if not _playing:
		return 0
	var total := 0
	if _rocks_started and elapsed < _rocks_end_age:
		total += _active_rock_count
	if _dust_started and elapsed < _dust_end_age:
		total += _active_dust_count
	return total


func get_dust_budget_cost() -> int:
	return clampi(dust_count, 24, 32)


## Radius of the disc puffs are emitted in, scaled with the slam radius.
func get_dust_emission_radius() -> float:
	return dust_emission_ratio * _radius


func get_rock_budget_cost() -> int:
	return clampi(rock_count, 6, 8)


func get_reference_age() -> float:
	return elapsed / _time_scale()


func is_past_air_phase() -> bool:
	return _playing and get_reference_age() >= air_end_time + air_linger_time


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
	var cam_basis: Basis = axes.basis

	_update_ground(ref_age, s)
	_update_streaks(ref_age, s, cam_basis, up)


func _update_ground(ref_age: float, s: float) -> void:
	if ground_mesh == null:
		return
	var quad_size := 2.0 * _radius * ground_padding_ratio
	ground_mesh.visible = true
	ground_mesh.global_position = _origin + Vector3(0.0, ground_y_offset, 0.0)
	ground_mesh.global_basis = Basis.from_scale(Vector3(quad_size, 1.0, quad_size))
	_set_quad_uniforms(ground_mesh, 0, ref_age, 1.0, s, 1.0)


## The upright quad only exists for the air-rush streaks seen edge-on, so it hides after the band ends.
func _update_streaks(ref_age: float, s: float, cam_basis: Basis, up: Vector3) -> void:
	if streaks_mesh == null:
		return
	if ref_age < air_start_time or ref_age >= air_end_time + air_linger_time:
		streaks_mesh.visible = false
		_set_quad_uniforms(streaks_mesh, 1, ref_age, 0.0, s, 0.0)
		return
	var quad_w := 2.0 * _radius * ground_padding_ratio
	var world_h := streak_quad_height * s
	var up_y := clampf(absf(up.y), 0.55, 1.0)
	var quad_h := world_h / up_y
	streaks_mesh.visible = true
	streaks_mesh.global_position = _origin + up * (quad_h * 0.5)
	streaks_mesh.global_basis = cam_basis * Basis.from_scale(Vector3(quad_w, 1.0, quad_h))
	_set_quad_uniforms(streaks_mesh, 1, ref_age, 1.0, s, 1.0)


func _set_quad_uniforms(mesh: MeshInstance3D, layer_id: int, ref_age: float,
		opacity: float, s: float, intensity: float) -> void:
	_set_quad_param(mesh, &"fx_state", Vector4(ref_age, opacity, _flicker, float(layer_id)))
	_set_quad_param(mesh, &"fx_shape", Vector4(_seed, s, intensity, 0.0))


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
