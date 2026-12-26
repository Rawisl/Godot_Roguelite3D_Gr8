class_name TownMarkers
extends RefCounted
## World markers for the fortress quarter's interactable spots: a glowing beacon floating over a
## spot that can be used, and the key hint written on the ground once the commander is in reach.
## The HUD prompts own them and park them under the TownArea, so they move and hide with the level.

## Group of every key hint lying on the ground, so the enemy route can leave them clear.
const GROUND_HINT_GROUP := &"ground_hint"
const TEXT_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const TEXT_COLOR := Color.WHITE
const OUTLINE_COLOR := Color(0.02, 0.02, 0.03, 1)
## Ground text: world metres per font pixel and how high over the ground it is printed.
const TEXT_PIXEL_SIZE := 0.008
const TEXT_LIFT := 0.08
## How quickly the ground text turns to the commander (1/s); higher is snappier.
const TEXT_TURN := 3.0
## Most the ground text leans away from the camera's view, in radians (about 40 degrees).
const TEXT_LEAN := 0.7
## Beacon: size in metres, how high it bobs and how fast.
const BEACON_SIZE := 1.6
## How far from a stall spot its building may stand, for building_at().
const ROOF_REACH := 4.0
## Buildings taller than this get the beacon on the front slope of the roof instead of the peak.
const ROOF_TALL := 3.0
## How far toward the camera, as a share of the building's depth, and how far down, as a share of
## its height, the front slope spot sits from the peak.
const ROOF_FRONT := 0.22
const ROOF_DROP := 0.22
const BEACON_BOB := 0.18
const BEACON_BOB_SPEED := 2.2
## Building outline: thickness in metres and how quickly it fades in and out (1/s).
const OUTLINE_WIDTH := 0.09
const OUTLINE_FADE := 10.0

## A golden four-point star with a soft halo and a slowly turning glint, always facing the camera
## and drawn over the walls so a spot behind a roof still shows.
const BEACON_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.93, 0.7, 1.0);
uniform float strength = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

float star(vec2 p, float thin) {
	vec2 a = abs(p);
	return max(0.0, 1.0 - (a.x * a.y * thin + max(a.x, a.y)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float pulse = 0.85 + 0.15 * sin(TIME * 3.0);
	float r = length(p);
	// Diamond core, a four-point star around it and a turning glint behind both.
	float d = abs(p.x) + abs(p.y);
	float diamond = smoothstep(0.40, 0.35, d);
	// A dark rim keeps the diamond readable on sand and pale stone.
	float rim = smoothstep(0.48, 0.43, d) - diamond;
	float rays = pow(star(p * 0.95, 12.0), 1.5);
	float angle = TIME * 0.7;
	mat2 turn = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	float glint = pow(star(turn * p * 1.6, 40.0), 3.0) * 0.6;
	float halo = pow(smoothstep(0.95, 0.2, r), 1.2) * 0.8 * pulse;
	// A ring that keeps spreading out from the diamond, the "look here" ping.
	float wave = fract(TIME * 0.55);
	float ring = smoothstep(0.08, 0.0, abs(r - mix(0.45, 0.98, wave))) * (1.0 - wave * wave);
	float light = max(max(rays * pulse, glint), ring);
	vec3 color = mix(glow_color.rgb, core_color.rgb, clamp(diamond + light, 0.0, 1.0));
	color = mix(color, vec3(0.24, 0.13, 0.04), rim);
	ALBEDO = color;
	ALPHA = clamp(max(diamond + rim, max(light, halo)), 0.0, 1.0) * strength;
}
"""

## A white shell drawn just outside a building, back faces only, so only its rim shows around the
## building. It grows out from the building's middle instead of along the normals, so the hard edges
## of low poly houses do not split it apart.
const OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;

uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec3 middle = vec3(0.0);
uniform float width = 0.09;
uniform float strength = 0.0;

void vertex() {
	VERTEX += normalize(VERTEX - middle) * width;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a * strength * (0.8 + 0.2 * sin(TIME * 4.0));
}
"""

## A gold ring lying on the ground round a stall that a tap opens: it keeps growing out and drawing
## back in, the phone's "tap me" sign.
const TAP_RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.784, 0.239, 1.0);
uniform float speed = 3.4;
uniform float small = 0.62;
uniform float big = 0.86;
uniform float width = 0.07;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float breath = 0.5 - 0.5 * cos(TIME * speed);
	float at = mix(small, big, breath);
	float ring = smoothstep(width, 0.0, abs(r - at));
	// A soft glow inside the ring so it reads on pale stone too.
	float fill = smoothstep(at, at - 0.25, r) * smoothstep(0.0, at, r) * 0.22;
	ALBEDO = color.rgb;
	ALPHA = clamp(max(ring, fill), 0.0, 1.0) * color.a * (0.75 + 0.25 * breath);
}
"""
## The tap ring: how far it reaches past the building's footprint and how high over the ground.
const TAP_RING_MARGIN := 1.25
const TAP_RING_LIFT := 0.06

static var _beacon_shader: Shader
static var _outline_shader: Shader
static var _tap_ring_shader: Shader


## The key hint lying flat on the ground. Hidden until place_text() puts it somewhere.
static func make_ground_text() -> Label3D:
	var label := Label3D.new()
	label.name = "GroundHint"
	label.add_to_group(GROUND_HINT_GROUP)
	label.font = TEXT_FONT
	label.font_size = 72
	label.outline_size = 22
	label.outline_modulate = OUTLINE_COLOR
	label.modulate = TEXT_COLOR
	label.pixel_size = TEXT_PIXEL_SIZE
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.double_sided = true
	# Printed on the ground: the commander and anything standing on it cover it.
	label.no_depth_test = false
	label.shaded = false
	label.render_priority = 2
	label.outline_render_priority = 1
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.visible = false
	return label


## Prints the text on the ground at the spot, where it stays, its lines laid across the facing
## direction as if written for someone coming from there to read. It is turned half way round when
## it would read upside down from the camera, and never leans more than TEXT_LEAN away from the
## camera's view, so it never reads sideways. The turn eases; a text that was hidden last frame
## starts already turned.
static func place_text(label: Label3D, facing: Vector3, spot: Vector3, camera: Camera3D, delta: float) -> void:
	facing.y = 0.0
	var view := -camera.global_transform.basis.z
	view.y = 0.0
	view = view.normalized() if view.length_squared() > 0.0001 else Vector3.FORWARD
	var top := facing.normalized() if facing.length_squared() > 0.04 else view
	if top.dot(view) < 0.0:
		top = -top
	var view_yaw := atan2(view.x, view.z)
	var target_yaw := view_yaw + clampf(angle_difference(view_yaw, atan2(top.x, top.z)), -TEXT_LEAN, TEXT_LEAN)
	var frame := Engine.get_process_frames()
	var fresh := int(label.get_meta(&"frame", -10)) < frame - 1
	label.set_meta(&"frame", frame)
	var yaw := target_yaw
	if not fresh:
		yaw = lerp_angle(float(label.get_meta(&"yaw", target_yaw)), target_yaw, 1.0 - exp(-delta * TEXT_TURN))
	label.set_meta(&"yaw", yaw)
	var up := Vector3(sin(yaw), 0.0, cos(yaw))
	label.global_transform = Transform3D(Basis(up.cross(Vector3.UP), up, Vector3.UP), spot + Vector3.UP * TEXT_LIFT)


## The glowing beacon over an interactable spot.
static func make_beacon() -> MeshInstance3D:
	if _beacon_shader == null:
		_beacon_shader = Shader.new()
		_beacon_shader.code = BEACON_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * BEACON_SIZE
	var material := ShaderMaterial.new()
	material.shader = _beacon_shader
	material.render_priority = 3
	var beacon := MeshInstance3D.new()
	beacon.name = "Beacon"
	beacon.mesh = quad
	beacon.material_override = material
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.visible = false
	return beacon


## Floats the beacon over its spot with a gentle bob; each beacon gets its own phase.
static func place_beacon(beacon: MeshInstance3D, spot: Vector3, height: float, phase: float) -> void:
	var bob := sin(TimeManager.real_time * BEACON_BOB_SPEED + phase) * BEACON_BOB
	beacon.global_position = spot + Vector3.UP * (height + bob)


## The gold ring a phone shows round a stall it can tap. Hidden until place_tap_ring() puts it down.
static func make_tap_ring() -> MeshInstance3D:
	if _tap_ring_shader == null:
		_tap_ring_shader = Shader.new()
		_tap_ring_shader.code = TAP_RING_SHADER
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = _tap_ring_shader
	material.render_priority = 1
	var ring := MeshInstance3D.new()
	ring.name = "TapRing"
	ring.mesh = plane
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	return ring


## Lays the tap ring on the ground round the building's footprint, or round the spot without one.
static func place_tap_ring(ring: MeshInstance3D, building: GeometryInstance3D, spot: Vector3) -> void:
	var centre := spot
	var across := 3.0
	if building != null:
		var box := building.global_transform * box_of(building)
		centre = Vector3(box.get_center().x, spot.y, box.get_center().z)
		across = maxf(box.size.x, box.size.z)
	var size := across + TAP_RING_MARGIN * 2.0
	ring.global_transform = Transform3D(Basis.from_scale(Vector3(size, 1.0, size)), centre + Vector3.UP * TAP_RING_LIFT)


## The screen rect a tap on a building (and the ring round it) lands in, in viewport pixels.
static func tap_rect(camera: Camera3D, building: GeometryInstance3D, ring: MeshInstance3D) -> Rect2:
	var points: PackedVector2Array = []
	var boxes: Array[AABB] = [ring.global_transform * ring.get_aabb()]
	if building != null:
		boxes.append(building.global_transform * box_of(building))
	for box in boxes:
		for i in 8:
			var corner := box.get_endpoint(i)
			if not camera.is_position_behind(corner):
				points.append(camera.unproject_position(corner))
	if points.is_empty():
		return Rect2()
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	return rect


## True when the point is on screen, at least margin pixels in from the edges.
static func on_screen(camera: Camera3D, point: Vector3, margin: float = 40.0) -> bool:
	if camera.is_position_behind(point):
		return false
	var rect := camera.get_viewport().get_visible_rect().grow(-margin)
	return rect.has_point(camera.unproject_position(point))


## The building that stands at a stall: the tallest visible mesh whose middle is within reach metres
## of the spot on the ground. Null when none stands there.
static func building_at(spot: Vector3, tree: SceneTree, reach: float = ROOF_REACH) -> MeshInstance3D:
	var best: MeshInstance3D = null
	var top := spot.y
	for mesh: MeshInstance3D in tree.root.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null or mesh.get_parent() is TownArea \
				or mesh.is_in_group(Townsfolk.MESH_GROUP):
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		var middle := box.get_center()
		if Vector2(middle.x - spot.x, middle.z - spot.z).length() > reach or box.end.y <= top:
			continue
		best = mesh
		top = box.end.y
	return best


## The box of a building in its own space. KitPieces has its own; naming the class here would load its kit on every map.
static func box_of(building: GeometryInstance3D) -> AABB:
	if building.has_method(&"box"):
		return building.call(&"box")
	return building.get_aabb()


## A spot on the roof of a building, on the slope that faces the camera so a tall roof does not push
## the beacon off the top of the screen. The spot itself when there is no building.
static func roof_over(building: GeometryInstance3D, spot: Vector3, toward: Vector3) -> Vector3:
	if building == null:
		return spot
	var box := building.global_transform * box_of(building)
	var peak := Vector3(box.get_center().x, box.end.y, box.get_center().z)
	if box.size.y <= ROOF_TALL:
		return peak
	var depth := absf(toward.x) * box.size.x + absf(toward.z) * box.size.z
	return peak + toward * depth * ROOF_FRONT - Vector3.UP * box.size.y * ROOF_DROP


## Gives a building its outline shell, faded out; set_outline() shows it.
static func add_outline(building: GeometryInstance3D) -> void:
	if building == null or building.material_overlay != null:
		return
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = OUTLINE_SHADER
	var material := ShaderMaterial.new()
	material.shader = _outline_shader
	material.set_shader_parameter(&"middle", (building.global_transform * box_of(building)).get_center())
	material.set_shader_parameter(&"width", OUTLINE_WIDTH)
	material.set_shader_parameter(&"strength", 0.0)
	building.material_overlay = material


## Fades a building's outline toward shown or hidden.
static func set_outline(building: GeometryInstance3D, shown: bool, delta: float) -> void:
	var material := building.material_overlay as ShaderMaterial if building != null else null
	if material == null or material.shader != _outline_shader:
		return
	var strength: float = material.get_shader_parameter(&"strength")
	strength = move_toward(strength, 1.0 if shown else 0.0, delta * OUTLINE_FADE)
	material.set_shader_parameter(&"strength", strength)


## Frees a marker its owner is done with: at the end of the frame while it is parked in the town,
## at once when it never was, since a node out of the tree would otherwise stay behind.
static func drop(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.is_inside_tree():
		node.queue_free()
	else:
		node.free()


## Puts a marker under the TownArea once it exists. False while there is none yet.
static func park(node: Node3D, area: TownArea) -> bool:
	if area == null:
		return false
	if node.get_parent() != area:
		if node.get_parent() != null:
			node.reparent(area, false)
		else:
			area.add_child(node)
	return true


## The ground text by a gate or a stall: "[E]  name" with keys, and on phones which button to tap,
## named by its phone.interact.* label.
static func interact_text(action: StringName, name: String, phone_button: StringName) -> String:
	if PhoneInput.enabled:
		return UiFormat.tr_fmt(&"phone.interact.tap", {"button": TranslationServer.translate(phone_button)})
	return "[%s]  %s" % [interact_key(action), name]


## The key bound to the interact action, as the ground text shows it.
static func interact_key(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return ""
