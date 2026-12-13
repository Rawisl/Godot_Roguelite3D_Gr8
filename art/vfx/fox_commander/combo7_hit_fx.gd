extends Node3D
## Sword contact effect. In preview mode, A dummy stands in front of the fox; the first frame
## of each hit where the blade crosses the dummy spawns, at the contact point:
## - a thin band of light along the cut (white core over the sword colour), opening then fading,
## - a white flash that pops and shrinks,
## - white sparks flying out along the swing.

@export var sword_color := Color(0.161, 0.725, 0.91)
@export var dummy_position := Vector3(0.0, 0.0, 1.35)
@export var dummy_radius := 0.32
@export var dummy_height := 1.1
@export var band_length := 2.25
@export var band_width := 0.055
@export var band_life := 0.27
@export var flash_size := 0.42
@export var flash_life := 0.10
@export var spark_count := 14

var sword: Node3D
var player: AnimationPlayer
var _tip_local := Vector3.ZERO
var _base_local := Vector3.ZERO
var _last_tip := Vector3.INF
var _last_base := Vector3.INF
var _hit_done := false
var _last_anim := StringName()
const MAX_PER_KIND := 16
var _idle := {}
var _templates := {}
var _spark_curve := Curve.new()
var _effects: Array = []   # [node, age, life, kind]


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_spark_curve.add_point(Vector2(0, 1))
	_spark_curve.add_point(Vector2(1, 0))
	if sword == null:
		top_level = true
		global_transform = Transform3D.IDENTITY
		return
	var dummy := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = dummy_radius
	cap.height = dummy_height
	dummy.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.45, 0.35)
	dummy.material_override = mat
	dummy.position = dummy_position + Vector3.UP * dummy_height * 0.5
	add_child(dummy)
	var mi := sword as MeshInstance3D
	if mi != null and mi.mesh != null:
		var box := mi.mesh.get_aabb()
		var axis := 0
		for i in 3:
			if box.size[i] > box.size[axis]:
				axis = i
		_tip_local = box.get_center()
		_base_local = box.get_center()
		_tip_local[axis] = box.end[axis]
		_base_local[axis] = box.position[axis] + box.size[axis] * 0.2


func _process(delta: float) -> void:
	_tick_effects(delta)
	if sword == null or player == null:
		return
	if player.current_animation != _last_anim:
		_last_anim = player.current_animation
		_hit_done = false
		_last_tip = Vector3.INF
	var xf := sword.global_transform
	var tip := xf * _tip_local
	var base := xf * _base_local
	var last_tip := _last_tip
	var last_base := _last_base
	_last_tip = tip
	_last_base = base
	if _hit_done or last_tip == Vector3.INF or delta <= 0.0 or tip.distance_to(last_tip) < 3.0 * delta:
		return
	# Sample the blade between updates so a fast stroke can still catch the dummy.
	for step in range(1, 5):
		var weight := step * 0.25
		var blade_base := last_base.lerp(base, weight)
		var blade_tip := last_tip.lerp(tip, weight)
		var contact := _contact(blade_base, blade_tip)
		if contact == Vector3.INF:
			continue
		var fraction := clampf((contact - blade_base).dot(blade_tip - blade_base) /
			maxf(blade_base.distance_squared_to(blade_tip), 0.0001), 0.0, 1.0)
		var direction := (base - last_base).lerp(tip - last_tip, fraction).normalized()
		_hit_done = true
		spawn_hit(contact, direction)
		break


## Closest point of the blade to the dummy's axis, if the blade is inside the dummy there.
func _contact(base: Vector3, tip: Vector3) -> Vector3:
	var axis_a := dummy_position + Vector3.UP * dummy_radius
	var axis_b := dummy_position + Vector3.UP * (dummy_height - dummy_radius)
	var pts := Geometry3D.get_closest_points_between_segments(base, tip, axis_a, axis_b)
	var on_blade: Vector3 = pts[0]
	var on_axis: Vector3 = pts[1]
	if on_blade.distance_to(on_axis) > dummy_radius:
		return Vector3.INF
	var cam := get_viewport().get_camera_3d()
	var out := (cam.global_position - on_axis).normalized() if cam else Vector3.FORWARD
	out.y = 0.0
	return on_axis + out.normalized() * dummy_radius


func spawn_hit(at: Vector3, dir: Vector3) -> void:
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	var to_cam := (cam.global_position - at).normalized() if cam else Vector3.BACK
	# Band along the cut, laid flat towards the camera.
	var along := (dir - to_cam * dir.dot(to_cam)).normalized()
	if along.is_zero_approx():
		along = cam.global_basis.x if cam else Vector3.RIGHT
	_spawn_band(at, along, to_cam, &"rim", sword_color, 0.85)
	_spawn_band(at, along, to_cam, &"core", Color.WHITE, 1.0)
	_spawn_flash(at)
	_spawn_sparks(at, dir)
	_spawn_sparks(at, dir, true)


func _additive(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	m.no_depth_test = true
	return m


## One template per shape. Meshes, curves and textures stay shared. Only
## fading surfaces need their own colour so overlapping hits fade independently.
func _take(kind: StringName) -> Node3D:
	if not _templates.has(kind):
		_idle[kind] = []
		match kind:
			&"rim", &"core":
				_templates[kind] = _make_band(band_width * (2.2 if kind == &"rim" else 1.0))
			&"flash":
				_templates[kind] = _make_flash()
			_:
				_templates[kind] = _make_sparks(kind == &"drift")
		var template: Node3D = _templates[kind]
		template.visible = false
		add_child(template)
	var node: Node3D
	if not _idle[kind].is_empty():
		node = _idle[kind].pop_back()
	else:
		node = _templates[kind].duplicate(0)
		if node is MeshInstance3D:
			node.material_override = node.material_override.duplicate()
		add_child(node)
	node.visible = true
	return node


func _spawn_band(at: Vector3, along: Vector3, normal: Vector3, kind: StringName, col: Color, alpha: float) -> void:
	var q := _take(kind) as MeshInstance3D
	(q.material_override as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, alpha)
	q.global_transform = Transform3D(Basis(along, normal.cross(along).normalized(), normal), at)
	_effects.append([q, 0.0, band_life, kind])


func _make_band(width: float) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	mesh.surface_add_vertex(Vector3(-band_length * 0.32, 0.0, 0.0))
	mesh.surface_add_vertex(Vector3(0.0, width * 0.5, 0.0))
	mesh.surface_add_vertex(Vector3(0.0, -width * 0.5, 0.0))
	mesh.surface_add_vertex(Vector3(band_length * 0.68, 0.0, 0.0))
	mesh.surface_end()
	q.mesh = mesh
	q.material_override = _additive(Color.WHITE)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q


func _spawn_flash(at: Vector3) -> void:
	var q := _take(&"flash") as MeshInstance3D
	(q.material_override as StandardMaterial3D).albedo_color = Color.WHITE
	q.global_transform = Transform3D(Basis.IDENTITY, at)
	_effects.append([q, 0.0, flash_life, &"flash"])


func _make_flash() -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * flash_size
	q.mesh = mesh
	var m := _additive(Color.WHITE)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	m.albedo_texture = tex
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q


func _spawn_sparks(at: Vector3, dir: Vector3, lingering := false) -> void:
	var kind := &"drift" if lingering else &"sparks"
	var p := _take(kind) as CPUParticles3D
	p.direction = dir
	p.global_position = at
	p.restart()
	p.emitting = true
	_effects.append([p, 0.0, p.lifetime + 0.08, kind])


func _make_sparks(lingering: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(3, spark_count / 2) if lingering else spark_count
	p.lifetime = 0.64 if lingering else 0.26
	p.spread = 68.0 if lingering else 24.0
	p.initial_velocity_min = 0.7 if lingering else 3.4
	p.initial_velocity_max = 2.0 if lingering else 7.0
	p.gravity = Vector3(0, -1.6 if lingering else -5.0, 0)
	p.damping_min = 4.0
	p.damping_max = 6.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _spark_curve
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.022, 0.022) if lingering else Vector2(0.048, 0.016)
	var m := _additive(Color(0.62, 0.89, 1.0, 0.74) if lingering else Color.WHITE)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mesh.material = m
	p.mesh = mesh
	return p


func _tick_effects(delta: float) -> void:
	for i in range(_effects.size() - 1, -1, -1):
		var e: Array = _effects[i]
		e[1] += delta
		var k: float = clampf(float(e[1]) / float(e[2]), 0.0, 1.0)
		var node: Node3D = e[0]
		match e[3]:
			&"core", &"rim":
				# Opens fast along the cut, then thins and fades.
				var open := 1.0 - pow(1.0 - minf(k * 4.0, 1.0), 3.0)
				node.scale = Vector3(open, 1.0 - k * 0.6, 1.0)
				var m := (node as MeshInstance3D).material_override as StandardMaterial3D
				m.albedo_color.a = (1.0 - k) * (1.0 - k)
			&"flash":
				node.scale = Vector3.ONE * (0.6 + 0.8 * k) * (1.0 - k * 0.5)
				var fm := (node as MeshInstance3D).material_override as StandardMaterial3D
				fm.albedo_color.a = 1.0 - k
		if k >= 1.0:
			if _idle[e[3]].size() < MAX_PER_KIND:
				node.visible = false
				_idle[e[3]].append(node)
			else:
				node.queue_free()
			_effects.remove_at(i)
