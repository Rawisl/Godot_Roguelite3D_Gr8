extends CanvasLayer
## Plays the expanding circle in the room or composites it over a captured arena frame.

const MATERIAL_SHADER := preload("res://art/shaders/hazard_realm_transition.gdshader")
const INSTANT_ENTRY_DURATION := 1.05
const EXPANSION_DURATION := 0.86
const DESCENT_DURATION := 0.64
const LIGHT_DURATION := 0.68
const LIGHT_START := EXPANSION_DURATION + DESCENT_DURATION * 0.5
const RIM_FRAMING := 1.08
const ROOM_ZOOM_OUT := 1.16

var _snapshot: SubViewport
var _snapshot_camera: Camera3D
var _overlay: ColorRect
var _material: ShaderMaterial
var _view: Camera3D
var _room: HazardRoom
var _origin: Vector3
var _start_size: float
var _room_size: float
var _tween: Tween


func capture(camera: Camera3D) -> void:
	if _snapshot == null:
		_prepare_snapshot(camera)
	var view := camera.get_viewport()
	var capture_size := Vector2i(view.get_texture().get_size()).max(Vector2i(2, 2))
	if _snapshot.size != capture_size:
		_snapshot.size = capture_size
	if _snapshot.msaa_3d != view.msaa_3d:
		_snapshot.msaa_3d = view.msaa_3d
	# At another scale the whole arena would ask for other shader versions: a freeze of over a second on the web.
	_snapshot.scaling_3d_mode = view.scaling_3d_mode
	_snapshot.scaling_3d_scale = view.scaling_3d_scale
	if _snapshot.positional_shadow_atlas_size != view.positional_shadow_atlas_size:
		_snapshot.positional_shadow_atlas_size = view.positional_shadow_atlas_size
	for property: StringName in [&"projection", &"keep_aspect", &"size", &"fov", &"near", &"far",
			&"frustum_offset", &"h_offset", &"v_offset", &"cull_mask", &"environment", &"attributes", &"compositor"]:
		_snapshot_camera.set(property, camera.get(property))
	_snapshot_camera.global_transform = camera.get_global_transform_interpolated()
	_snapshot_camera.reset_physics_interpolation()
	_snapshot.render_target_update_mode = SubViewport.UPDATE_ONCE


func _prepare_snapshot(camera: Camera3D) -> void:
	_snapshot = SubViewport.new()
	_snapshot.world_3d = camera.get_viewport().find_world_3d()
	_snapshot.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_snapshot)
	_snapshot_camera = Camera3D.new()
	_snapshot.add_child(_snapshot_camera)
	_snapshot_camera.make_current()

	_material = ShaderMaterial.new()
	_material.shader = MATERIAL_SHADER
	_material.set_shader_parameter(&"arena_frame", _snapshot.get_texture())
	_material.set_shader_parameter(&"rim_radius", HazardRoom.OUTER_RADIUS)
	_material.set_shader_parameter(&"wall_height", HazardRoom.PAD_WALL_HEIGHT)
	var theme := HazardTheme.current(get_tree())
	if theme != null:
		_material.set_shader_parameter(&"entry_shade", theme.entry_shade)
		_material.set_shader_parameter(&"entry_glow", theme.entry_glow)
		_material.set_shader_parameter(&"entry_core", theme.entry_core)

	_overlay = ColorRect.new()
	_overlay.hide()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.material = _material
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	if _overlay != null:
		_overlay.hide()
		_snapshot.render_target_update_mode = SubViewport.UPDATE_DISABLED


func reveal(camera: Camera3D, origin: Vector3, room: HazardRoom) -> Tween:
	_view = camera
	_origin = origin
	_room = room
	_start_size = camera.size
	_room_size = maxf(_start_size, room.camera_size)
	_tween = create_tween().set_ignore_time_scale().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if not room.reveal_arena_during_entry:
		_set_pulse_progress(0.0)
		_tween.tween_method(_set_pulse_progress, 0.0, 1.0, INSTANT_ENTRY_DURATION)
	else:
		var duration := maxf(EXPANSION_DURATION + DESCENT_DURATION, LIGHT_START + LIGHT_DURATION)
		var world_to_outline := Transform3D(Basis.IDENTITY, -origin)
		_material.set_shader_parameter(&"pad_circles", room.get_pad_circles(world_to_outline))
		_set_reveal_time(0.0)
		_overlay.show()
		_tween.tween_method(_set_reveal_time, 0.0, duration, duration)
	return _tween


func _ray(camera: Camera3D, point: Vector2) -> Vector3:
	var direction := camera.project_ray_normal(point)
	return direction / direction.dot(-camera.global_basis.z.normalized())


func _set_pulse_progress(progress: float) -> void:
	if _view.projection == Camera3D.PROJECTION_ORTHOGONAL:
		_view.size = lerpf(_start_size, _room_size, smoothstep(0.18, 0.76, progress))
	_room.set_entry_progress(progress)


func _set_reveal_time(elapsed: float) -> void:
	var expansion := clampf(elapsed / EXPANSION_DURATION, 0.0, 1.0)
	var descent := clampf((elapsed - EXPANSION_DURATION) / DESCENT_DURATION, 0.0, 1.0)
	var light := clampf((elapsed - LIGHT_START) / LIGHT_DURATION, 0.0, 1.0)
	if _view.projection == Camera3D.PROJECTION_ORTHOGONAL:
		var rim_size := maxf(_room_size, _room.camera_size * RIM_FRAMING)
		var arena_size := lerpf(_start_size, rim_size, smoothstep(0.22, 0.94, expansion))
		_view.size = lerpf(arena_size, maxf(_room_size, _room.camera_size * ROOM_ZOOM_OUT),
				smoothstep(0.0, 1.0, descent))
	var rect := _view.get_viewport().get_visible_rect()
	var start := rect.position
	var right := start + Vector2(rect.size.x, 0.0)
	var down := start + Vector2(0.0, rect.size.y)
	var first := _view.project_ray_origin(start)
	var direction := _ray(_view, start)
	_material.set_shader_parameter(&"ray_origin", first - _origin)
	_material.set_shader_parameter(&"origin_right", _view.project_ray_origin(right) - first)
	_material.set_shader_parameter(&"origin_down", _view.project_ray_origin(down) - first)
	_material.set_shader_parameter(&"ray_direction", direction)
	_material.set_shader_parameter(&"direction_right", _ray(_view, right) - direction)
	_material.set_shader_parameter(&"direction_down", _ray(_view, down) - direction)
	var base := _room.to_global(HazardRoom.ISLAND_TIP)
	var backdrop_fade := smoothstep(0.0, 1.0, light)
	var sweep := Vector4(0.5, 0.5, 1.0, -1.0)
	_room.set_backdrop_sweep(sweep, backdrop_fade)
	_material.set_shader_parameter(&"base_offset", base - _origin)
	_material.set_shader_parameter(&"light_sweep", sweep)
	_material.set_shader_parameter(&"backdrop_fade", backdrop_fade)
	_material.set_shader_parameter(&"expansion_progress", expansion)
	_material.set_shader_parameter(&"descent_progress", descent)
