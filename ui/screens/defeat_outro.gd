extends CanvasLayer
## The fortress falls on the frozen battlefield. RunOutro follows it before the run summary.
const CAMERA_TRAVEL_SECONDS := 3.0
const COLLAPSE_SECONDS := 1.35
const BLACK_AT_COLLAPSE_DEPTH := 0.9
## Metres everything sinks.
const FALL_DEPTH := 10.0

## Whether the fall ends in black, for a run that leaves from here without a RunOutro.
var ends_black := true

func play(fortress: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	var battlefield := get_parent()
	for node in battlefield.find_children("*", "CanvasLayer", true, false):
		if node != self:
			(node as CanvasLayer).hide()
	# It keeps running while paused and would fade the fortress for a commander standing behind it.
	for manager in battlefield.find_children("*", "OcclusionManager", true, false):
		(manager as OcclusionManager).enabled = false
	var dim := ColorRect.new()
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.0)
	var reduced_motion: bool = GameState.get_setting(&"reduced_motion", false) == true
	var camera: Camera3D
	if not reduced_motion and is_instance_valid(fortress):
		var travel := create_tween().set_ignore_time_scale(true).set_parallel()
		camera = _travel_to_fortress(fortress, travel)
		await travel.finished
	if reduced_motion or not is_instance_valid(fortress):
		if not ends_black:
			return
		var fade := create_tween().set_ignore_time_scale(true)
		fade.tween_property(dim, "color:a", 1.0, COLLAPSE_SECONDS)
		await fade.finished
		return

	var dust := CPUParticles3D.new()
	fortress.get_parent().add_child(dust)
	dust.process_mode = Node.PROCESS_MODE_ALWAYS
	dust.global_position = fortress.global_position + Vector3.UP * 0.45
	dust.emitting = false
	dust.one_shot = true
	dust.amount = 125
	dust.lifetime = 1.3
	dust.explosiveness = 0.75
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(2.5, 0.3, 13.0)
	dust.direction = Vector3.UP
	dust.spread = 76.0
	dust.initial_velocity_min = 2.5
	dust.initial_velocity_max = 7.0
	dust.gravity = Vector3(0, -3.0, 0)
	dust.scale_amount_min = 0.7
	dust.scale_amount_max = 2.8

	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.6, 1.6)
	var puff := StandardMaterial3D.new()
	puff.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("ae93777a"), Color("ae937700")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	puff.albedo_texture = texture
	puff.vertex_color_use_as_albedo = true
	var lifetime_color := Gradient.new()
	lifetime_color.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	dust.color_ramp = lifetime_color
	mesh.material = puff
	dust.mesh = mesh
	dust.emitting = true

	var rest := Vector2.ZERO
	var shake: float = clampf(float(GameState.get_setting(&"screen_shake", 1.0)), 0.0, 1.0)
	var fall := create_tween().set_ignore_time_scale(true).set_parallel()
	# The fortress uses cubic ease-in, so depth is the cube of elapsed progress.
	var fade_duration := COLLAPSE_SECONDS * pow(BLACK_AT_COLLAPSE_DEPTH, 1.0 / 3.0)
	if ends_black:
		fall.tween_property(dim, "color:a", 1.0, fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for part in _falling_parts(fortress):
		fall.tween_property(part, "position:y", part.position.y - FALL_DEPTH, COLLAPSE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if camera and shake > 0.0:
		fall.tween_method(_shake.bind(camera, rest, shake), 0.0, 1.0, COLLAPSE_SECONDS)
	await fall.finished
	if is_instance_valid(camera):
		camera.h_offset = rest.x
		camera.v_offset = rest.y


## The fortress, and what stands on its wall without being part of it: the wall slots with their
## towers, and the masonry blocks under them.
func _falling_parts(fortress: Node3D) -> Array[Node3D]:
	var parts: Array[Node3D] = [fortress]
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null and slot.zone == Enums.SlotZone.WALL:
			parts.append(slot)
	for node in get_tree().get_nodes_in_group(&"wall_slot_plinths"):
		parts.append(node as Node3D)
	return parts


func _shake(progress: float, camera: Camera3D, rest: Vector2, strength: float) -> void:
	if not is_instance_valid(camera):
		return
	var gain := (1.0 - progress) * strength
	camera.h_offset = rest.x + sin(progress * 103.0) * 0.35 * gain
	camera.v_offset = rest.y + sin(progress * 79.0) * 0.24 * gain


func _travel_to_fortress(fortress: Node3D, travel: Tween) -> Camera3D:
	var previous := get_viewport().get_camera_3d()
	var camera := Camera3D.new()
	fortress.get_parent().add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var target := fortress.global_position + Vector3.UP * 2.5
	var end_position := target + Vector3(16.0, 14.0, 11.0)
	var end_transform := Transform3D(Basis.IDENTITY, end_position).looking_at(target)
	camera.global_transform = previous.global_transform if previous else end_transform
	camera.size = previous.size if previous else 22.0
	if previous:
		camera.environment = previous.environment
		camera.far = previous.far
	camera.make_current()
	travel.tween_property(camera, "global_transform", end_transform, CAMERA_TRAVEL_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	travel.tween_property(camera, "size", 22.0, CAMERA_TRAVEL_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return camera
