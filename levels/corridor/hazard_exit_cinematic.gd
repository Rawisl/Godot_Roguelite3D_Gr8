class_name HazardExitCinematic
extends CanvasLayer
## Plays when the Hazard room fight ends. The game is paused meanwhile (TimeManager reason
## HAZARD_OUTRO) and the HUD hidden. play() runs up to the moment the commander can be moved back
## to the arena behind a full cover; finish() then opens on the arena and frees the node.
##
## Boss down: glitch bursts, the picture drains to black and white, a camera pulls out until the
## whole island shows, a black shape drops onto the middle, a shock ring runs out over the island
## and off its edge, and black water rises around it. As the water nears the floor the camera
## closes in on the commander, at the arena camera's own framing, and the picture glitches into
## inverted colours and freezes. finish(): a ring with a wavy, glowing edge opens on the ground
## from the commander's feet onto the arena, like the ring of the way in.
##
## Commander down: the picture drains to black and white and freezes; the camera does not move.
## finish(): the same ring opens at once on the ground from the commander's feet onto the arena,
## where the game's own fall and revive take over.
##
## Reduced motion keeps the boss-down camera still and skips the shape, the ring and the water.
## Reduce flashing keeps the glitch faint and does not flicker the inversion.

const SCREEN_SHADER := preload("res://art/shaders/hazard_exit_screen.gdshader")
const RIPPLE_SHADER := preload("res://art/shaders/hazard_exit_ripple.gdshader")
const RING_SHADER := preload("res://art/shaders/hazard_exit_ring.gdshader")
const BLACK_MATERIAL := preload("res://art/materials/hazard_exit_black.tres")
## Floor and pads of the island fit inside this radius around the room's origin.
const ISLAND_RADIUS := 21.0
const LAYER := 70
## Ground radius the rings grow to, in metres: past every corner of the screen.
const COVER_RADIUS := 60.0

@export_group("Boss down")
@export var glitch_burst_time := 0.12
@export var glitch_bursts := 3
@export var grey_time := 0.45
@export var pull_out_time := 1.6
@export var drop_time := 0.5
@export var ripple_time := 1.1
@export var flood_time := 1.5
## Share of the flood after which the camera starts closing in on the commander.
@export var close_in_at := 0.55
@export var close_in_time := 1.0
@export var invert_time := 0.5
@export var ring_open_time := 1.0
@export_group("Commander down")
@export var death_grey_time := 0.3
@export var death_open_time := 0.9

var _rect: ColorRect
var _material: ShaderMaterial
var _camera: Camera3D
var _previous_camera: Camera3D
var _hidden_layers: Array[CanvasLayer] = []
var _props: Array[Node3D] = []
var _reduced_motion := false
var _faint_glitch := false
var _hero_died := false
var _frozen: ImageTexture


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER


## Runs up to the full cover. `room` is the HazardRoom; `hero_died` picks the commander-down cut.
func play(room: Node3D, hero_died: bool) -> void:
	_hero_died = hero_died
	_reduced_motion = _setting(&"reduced_motion")
	_faint_glitch = _setting(&"reduce_flash")
	# The game is paused from here, so a skill's impact frame would stay on screen over the cut.
	var skill_fx := get_tree().get_first_node_in_group(&"skill_fx") as SkillFxManager
	if skill_fx != null and skill_fx.area_fx() != null:
		skill_fx.area_fx().end_impacts()
	_hide_other_layers()
	_rect = _full_rect()
	_material = ShaderMaterial.new()
	_material.shader = SCREEN_SHADER
	_rect.material = _material
	if hero_died:
		await _play_death()
	else:
		await _play_boss_down(room)


## The commander is back in the arena: open on it, then go.
func finish() -> void:
	_restore_camera()
	for prop in _props:
		if is_instance_valid(prop):
			prop.queue_free()
	_props.clear()
	await _open_ring()
	_show_other_layers()
	queue_free()


#region Boss down
func _play_boss_down(room: Node3D) -> void:
	if not _reduced_motion:
		for i in glitch_bursts:
			await _burst(0.9 if i == glitch_bursts - 1 else 0.6)
	var grey := _tween()
	grey.tween_method(_set_saturation, 1.0, 0.0, grey_time)
	grey.parallel().tween_method(_set_contrast, 1.0, 1.35, grey_time)
	await _run(grey)

	if room != null and not _reduced_motion:
		var centre := room.global_position
		_pull_out(centre)
		await _wait(pull_out_time * 0.85)
		await _drop_shape(centre)
		_ripple(centre)
		await _wait(ripple_time * 0.6)
		var flood := _flood(centre)
		await _wait(flood_time * close_in_at)
		var close_in := _close_in()
		await _run(flood)
		await _run(close_in)

	await _invert_glitch()
	await _freeze()


## Flickers into inverted colours with a glitch and holds there.
func _invert_glitch() -> void:
	_material.set_shader_parameter(&"seed", randf() * 100.0)
	var flick := _tween()
	if not _faint_glitch:
		flick.tween_method(_set_glitch, 0.0, 0.8, invert_time * 0.2)
		for i in 3:
			flick.tween_callback(_set_invert.bind(1.0))
			flick.tween_interval(invert_time * 0.08)
			flick.tween_callback(_set_invert.bind(0.0))
			flick.tween_interval(invert_time * 0.06)
	flick.tween_callback(_set_invert.bind(1.0))
	flick.tween_method(_set_glitch, 0.8 if not _faint_glitch else 0.0, 0.0, invert_time * 0.3)
	await _run(flick)
#endregion


#region Commander down
func _play_death() -> void:
	var grey := _tween()
	grey.tween_method(_set_saturation, 1.0, 0.0, death_grey_time)
	grey.parallel().tween_method(_set_contrast, 1.0, 1.3, death_grey_time)
	await _run(grey)
	await _freeze()
#endregion


## The live pass is done: the frozen picture covers the screen and a ring opens on the ground from
## the commander's feet straight onto the arena.
func _open_ring() -> void:
	_rect.material = null
	_rect.color = Color(0, 0, 0, 0)
	var ring := _ring_rect(false)
	ring.set_shader_parameter(&"use_frame", true)
	ring.set_shader_parameter(&"frame", _frozen)
	if _hero_died:
		ring.set_shader_parameter(&"rim_color", Color(0.85, 0.85, 0.85, 1.0))
	var open := _tween()
	var open_time := death_open_time if _hero_died else ring_open_time
	open.tween_method(_grow_ring.bind(ring), 0.0, COVER_RADIUS, open_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _run(open)


## Keeps the picture of this frame, as the cinematic's pass draws it, to cover the move back.
func _freeze() -> void:
	await get_tree().process_frame
	_frozen = ImageTexture.create_from_image(get_viewport().get_texture().get_image())



#region Boss-down steps
func _burst(strength: float) -> void:
	if _faint_glitch:
		strength *= 0.3
	_material.set_shader_parameter(&"seed", randf() * 100.0)
	var burst := _tween()
	burst.tween_method(_set_glitch, 0.0, strength, glitch_burst_time * 0.3)
	burst.tween_method(_set_glitch, strength, 0.0, glitch_burst_time * 0.7)
	burst.tween_interval(glitch_burst_time * 0.6)
	await _run(burst)


## A camera of its own takes over from where the game camera stands and pulls up and back until
## the whole island shows, from the same side.
func _pull_out(centre: Vector3) -> void:
	_previous_camera = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.name = "HazardExitCamera"
	_camera.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene.add_child(_camera)
	var start := Transform3D(Basis.IDENTITY, centre + Vector3(0.0, 20.0, 20.0))
	if _previous_camera != null:
		for property: StringName in [&"projection", &"size", &"fov", &"near", &"far", &"environment", &"attributes", &"cull_mask"]:
			_camera.set(property, _previous_camera.get(property))
		start = _previous_camera.global_transform
	_camera.far = maxf(_camera.far, 400.0)
	_camera.global_transform = start
	_camera.make_current()
	var back := (start.origin - centre) * Vector3(1, 0, 1)
	back = back.normalized() if back.length() > 0.1 else Vector3.BACK
	var end_origin := centre + back * ISLAND_RADIUS * 1.25 + Vector3.UP * ISLAND_RADIUS * 1.55
	var end := Transform3D(Basis.looking_at(centre - end_origin, Vector3.UP), end_origin)
	var pull := _tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	pull.tween_property(_camera, ^"global_transform", end, pull_out_time)
	if _camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		pull.parallel().tween_property(_camera, ^"size", ISLAND_RADIUS * 2.4, pull_out_time)


## Closes in on the commander at the framing the arena camera will have: the rig's own camera
## offset and turn, and its frontline zoom.
func _close_in() -> Tween:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var rig := _camera_rig()
	if _camera == null or commander == null or rig == null:
		return null
	var arena_camera: Camera3D = rig.get(&"_camera")
	var local: Transform3D = rig.get(&"_arena_camera")
	var home: Vector3 = rig.get(&"_home")
	var yaw: float = rig.get(&"_home_yaw")
	var focus := Vector3(commander.global_position.x, home.y, commander.global_position.z)
	var target := Transform3D(Basis(Vector3.UP, yaw), focus) * local
	var close := _tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	close.tween_property(_camera, ^"global_transform", target, close_in_time)
	if arena_camera != null:
		if arena_camera.projection == _camera.projection and _camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
			close.parallel().tween_property(_camera, ^"size", float(rig.call(&"_target_size")), close_in_time)
		elif arena_camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
			close.parallel().tween_property(_camera, ^"fov", arena_camera.fov, close_in_time)
	return close


## A black shape drops from the sky onto the middle of the island and squashes there.
func _drop_shape(centre: Vector3) -> void:
	var shape := MeshInstance3D.new()
	shape.name = "FallingShadow"
	var capsule := CapsuleMesh.new()
	capsule.radius = 1.8
	capsule.height = 7.0
	shape.mesh = capsule
	shape.material_override = _black_material()
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_prop(shape)
	shape.global_position = centre + Vector3.UP * 24.0
	var drop := _tween()
	drop.tween_property(shape, ^"global_position", centre + Vector3.UP * 3.5, drop_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(shape, ^"scale", Vector3(2.4, 0.12, 2.4), 0.08)
	drop.parallel().tween_property(shape, ^"global_position", centre + Vector3.UP * 0.1, 0.08)
	drop.tween_callback(func() -> void: shape.visible = false)
	await _run(drop)
	if not _reduced_motion:
		_burst(0.5)


## The ring runs out over the island, and once past its edge it falls away below it.
func _ripple(centre: Vector3) -> void:
	var ring := MeshInstance3D.new()
	ring.name = "ShockRing"
	var plane := PlaneMesh.new()
	var half := ISLAND_RADIUS * 1.5
	plane.size = Vector2.ONE * half * 2.0
	ring.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = RIPPLE_SHADER
	material.set_shader_parameter(&"half_size", half)
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_prop(ring)
	ring.global_position = centre + Vector3.UP * 0.12
	var run := _tween()
	run.tween_method(func(r: float) -> void: material.set_shader_parameter(&"radius", r), 0.0, half, ripple_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	run.parallel().tween_property(ring, ^"global_position:y", centre.y - 6.0, ripple_time * 0.45) \
			.set_delay(ripple_time * 0.55).set_ease(Tween.EASE_IN)
	run.parallel().tween_method(func(v: float) -> void: material.set_shader_parameter(&"fade", v), 1.0, 0.0, ripple_time * 0.35) \
			.set_delay(ripple_time * 0.65)


## Black water rises from far below until it is level with the island's floor.
func _flood(centre: Vector3) -> Tween:
	var water := MeshInstance3D.new()
	water.name = "DarkFlood"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 600.0
	water.mesh = plane
	water.material_override = _black_material()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_prop(water)
	water.global_position = centre + Vector3.DOWN * 30.0
	var rise := _tween()
	rise.tween_property(water, ^"global_position:y", centre.y - 0.05, flood_time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return rise
#endregion


#region Helpers
func _tween() -> Tween:
	return create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)


func _run(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		await tween.finished


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _full_rect() -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rect)
	return rect


## A full-screen rect with the ring shader. Its ground rays are set as it grows (_grow_ring).
func _ring_rect(inside: bool) -> ShaderMaterial:
	var rect := _full_rect()
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	material.set_shader_parameter(&"inside", inside)
	var theme := HazardTheme.current(get_tree())
	if theme != null:
		material.set_shader_parameter(&"rim_color", theme.exit_ring)
	rect.material = material
	return material


## Sets the ring's radius on the ground, and its camera rays from this frame's camera and the
## commander's feet, since the arena camera may still be settling on the commander.
func _grow_ring(radius: float, material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"radius", radius)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var feet := commander.global_position if commander != null else Vector3.ZERO
	var rect := get_viewport().get_visible_rect()
	var start := rect.position
	var right := start + Vector2(rect.size.x, 0.0)
	var down := start + Vector2(0.0, rect.size.y)
	var first := camera.project_ray_origin(start)
	var direction := camera.project_ray_normal(start)
	material.set_shader_parameter(&"ray_origin", first - feet)
	material.set_shader_parameter(&"origin_right", camera.project_ray_origin(right) - first)
	material.set_shader_parameter(&"origin_down", camera.project_ray_origin(down) - first)
	material.set_shader_parameter(&"ray_direction", direction)
	material.set_shader_parameter(&"direction_right", camera.project_ray_normal(right) - direction)
	material.set_shader_parameter(&"direction_down", camera.project_ray_normal(down) - direction)


## Unshaded black, both faces. A file, so the web shader warm-up compiles it before the run.
func _black_material() -> StandardMaterial3D:
	return BLACK_MATERIAL


func _add_prop(node: Node3D) -> void:
	node.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene.add_child(node)
	_props.append(node)


func _camera_rig() -> Node:
	for node in get_tree().current_scene.find_children("*", "Node3D", true, false):
		if node.has_method(&"_target_size") and node.get(&"_arena_camera") != null:
			return node
	return null


func _restore_camera() -> void:
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	if is_instance_valid(_camera):
		_camera.queue_free()
	_camera = null


func _hide_other_layers() -> void:
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var canvas := node as CanvasLayer
		if canvas != self and canvas.visible:
			canvas.hide()
			_hidden_layers.append(canvas)


func _show_other_layers() -> void:
	for canvas in _hidden_layers:
		if is_instance_valid(canvas):
			canvas.show()
	_hidden_layers.clear()


func _setting(key: StringName) -> bool:
	var game_state := get_node_or_null(^"/root/GameState")
	return game_state != null and game_state.get_setting(key, false) == true


func _set_glitch(value: float) -> void:
	_material.set_shader_parameter(&"glitch", value)


func _set_saturation(value: float) -> void:
	_material.set_shader_parameter(&"saturation", value)


func _set_contrast(value: float) -> void:
	_material.set_shader_parameter(&"contrast", value)


func _set_invert(value: float) -> void:
	_material.set_shader_parameter(&"invert", value)
#endregion
