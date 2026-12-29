extends Node3D
## What every staged armour break shares: it follows the boss's break clip while the boss
## gathers itself, so it keeps step when that is slowed, lights it, throws what flies at the burst and
## frees itself. How it looks is each boss's own, in breaks/ (the campaign's in
## entities/enemy/cutscene/, the Inferno's in levels/inferno/bosses/breaks/). Add it under the boss's holder after setup.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const Pieces := preload("res://levels/cave/enemies/break_pieces.gd")
const GROUND := preload("res://levels/cave/enemies/fx/break_ground.gdshader")
const DOME := preload("res://levels/cave/enemies/fx/break_dome.gdshader")
const PILLAR := preload("res://levels/cave/enemies/fx/break_pillar.gdshader")

## The colour of each boss's break.
const STYLES := {
	&"golem": {"color": Color("4fe8d0")},
	&"crystal": {"color": Color("4fc4ff")},
	&"abyss": {"color": Color("9a4dff")},
	&"jailer": {"color": Color("ff9a2e")},
	&"shield": {"color": Color("ffd45e")},
	&"priest": {"color": Color("ff3f6e")},
	&"gatebreaker": {"color": Color("ff6a3d")},
	&"white_bone": {"color": Color("ff4a3a")},
	&"iron_wall": {"color": Color("9fc4ff")},
	&"stinger": {"color": Color("8fe05a")},
	&"butcher": {"color": Color("ffb03a")},
	&"night_blade": {"color": Color("c98bff")},
	&"vac_lua": {"color": Color("ff7a1e")},
	&"hoa_son": {"color": Color("ff5a14")},
	&"thiet_quyen": {"color": Color("ffb04a")},
	&"xich_kiem": {"color": Color("ff4a1e")},
	&"tan_ky": {"color": Color("ffc14d")},
	&"viem_long_rise": {"color": Color("ff7a1e")},
	&"viem_long_fall": {"color": Color("ff5a14")},
}
## Seconds the burst lasts before the node goes.
const AFTER := 2.6

## Shapes and the sparks' material are the same for every break, so they are made once.
static var _beam: ArrayMesh
static var _flame: ArrayMesh
static var _spark_glow: StandardMaterial3D

## Fewer sparks and no light of its own, for a phone. Set before it is added.
var lean := false
## How far the gathering has come, 0 to 1, when a stage of its own (a boss's entrance) says so; below
## zero it goes by the boss's break.
var progress := -1.0

var _boss: Node3D
## Its skeleton, looked up once: chains ask after its bones every frame.
var _skeleton: Skeleton3D
## The id its sounds are sent under, kept for when the boss is gone.
var _boss_id := 0
var _size := 1.0
var _color := Color.WHITE
## Seconds since it began, and since the burst; below zero, not yet.
var _time := 0.0
var _since := -1.0
## How far the gathering has come, 0 to 1.
var _charge := 0.0
var _light: OmniLight3D
## What is in the air: {node, velocity, spin, shape, size, wisp, gravity}.
var _flying: Array[Dictionary] = []


func setup(boss: Node3D, style: StringName) -> void:
	_boss = boss
	_boss_id = boss.get_instance_id()
	_size = boss.scale.y
	_color = STYLES.get(style, STYLES[&"golem"]).color
	var found := boss.find_children("*", "Skeleton3D", true, false)
	_skeleton = found[0] as Skeleton3D if not found.is_empty() else null


func _ready() -> void:
	global_position = _boss.global_position
	_light = OmniLight3D.new()
	_light.light_color = _color
	_light.omni_range = 9.0 * _size
	_light.light_energy = 0.0
	_light.position = Vector3(0.0, 2.2, 1.4) * _size
	# Hidden, not left out: every break moves its strength.
	_light.visible = not lean
	add_child(_light)
	_build()


func _process(delta: float) -> void:
	_time += delta
	if _since < 0.0:
		if not is_instance_valid(_boss) or not _boss.is_inside_tree() or _boss.get(&"is_dead"):
			# The gathering's sound ends with it.
			EventBus.bulwark_sfx.emit(_boss_id, &"cancel")
			queue_free()
			return
		global_position = _boss.global_position
		_charge = maxf(_charge, progress if progress >= 0.0 else float(_boss.call(&"break_progress")))
		_light.light_energy = 3.0 * _charge * _charge
		_tick_charge(delta)
	else:
		_since += delta
		_light.light_energy = 8.0 * clampf(1.0 - _since / 1.5, 0.0, 1.0)
		_fly(delta)
		_tick_burst(delta)
		if _since >= AFTER:
			queue_free()


## The armour goes.
func burst() -> void:
	if _since >= 0.0:
		return
	_since = 0.0
	_burst()


## Where a stage should look, since seconds after the burst (below zero before it): at, unless the
## effect has something of its own to show.
func look(at: Vector3, _since_burst: float) -> Vector3:
	return at


## For a boss that comes by a scene of its own (boss_entrance.gd): the stage is t seconds in. Such
## a scene also has place(t): where the model is then, from where the boss stands.
func run(_t: float) -> void:
	pass


## Each boss's own: what it sets up, shows while gathering, does at the burst and after it.
func _build() -> void:
	pass


func _tick_charge(_delta: float) -> void:
	pass


func _burst() -> void:
	pass


func _tick_burst(_delta: float) -> void:
	pass


## 0 to 1 over seconds from start after the burst, fast then settling.
func _out(seconds: float, start := 0.0) -> float:
	return 1.0 - pow(1.0 - clampf((_since - start) / seconds, 0.0, 1.0), 3.0)


## 0 to 1 with an overshoot, for something that pops into place.
func _pop(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	return 1.0 + 2.7 * pow(t - 1.0, 3.0) + 1.7 * pow(t - 1.0, 2.0)


func _chest() -> Vector3:
	return Vector3.UP * 2.2 * _size


## Where the boss's bone is, in the node's space; fallback without it.
func _bone(bone: String, fallback: Vector3) -> Vector3:
	if is_instance_valid(_skeleton) and _skeleton.is_inside_tree():
		var index := _skeleton.find_bone(bone)
		if index >= 0:
			return _skeleton.global_transform * _skeleton.get_bone_global_pose(index).origin - global_position
	return fallback * _size


func _add(mesh: Mesh, material: Material, parent: Node = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Light that adds to what is behind it; vertex colours shape it when shaped.
func _glow(color: Color, shaped := true) -> StandardMaterial3D:
	var material := Fx.glow_material(color)
	material.vertex_color_use_as_albedo = shaped
	return material


func _shader(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"tint", _color)
	return material


## The floor's light, width metres across: splits running out to "reach", a ring at "wave".
func _floor(width: float) -> ShaderMaterial:
	var material := _shader(GROUND)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * width * _size
	_add(plane, material).position.y = 0.06
	return material


## A thing of the kit under this node, ready to be placed or thrown.
func _piece(entry: Dictionary, size := 1.0, shape := Vector3.ONE) -> Dictionary:
	var node := Pieces.node(entry)
	add_child(node)
	return {"node": node, "velocity": Vector3.ZERO, "shape": shape, "size": size, "wisp": null, "gravity": 16.0,
			"spin": Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))}


func _throw(piece: Dictionary, velocity: Vector3) -> void:
	if progress >= 0.0:
		velocity = _past_lens(piece, velocity)
	piece.velocity = velocity * _size
	(piece.node as Node3D).visible = true
	_flying.append(piece)


## An entrance shows the boss's name with the lens close: nothing is thrown at it, and what would have
## been goes past, smaller.
func _past_lens(piece: Dictionary, velocity: Vector3) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if camera == null or flat.is_zero_approx():
		return velocity
	var lens := camera.global_position - global_position
	lens.y = 0.0
	lens = lens.normalized()
	var way := flat.normalized()
	var near := way.dot(lens)
	if near < -0.2:
		return velocity
	piece.size *= 0.6
	return (way - lens * (near + 0.4)).normalized() * flat.length() + Vector3.UP * velocity.y


func _fly(delta: float) -> void:
	var fading := clampf((AFTER - _since) / 0.8, 0.0, 1.0)
	for piece in _flying:
		var node := piece.node as Node3D
		var velocity: Vector3 = piece.velocity
		velocity.y -= piece.gravity * delta
		node.position += velocity * delta
		node.rotation += (piece.spin as Vector3) * delta * 7.0
		var floor_at: float = 0.18 * piece.size * _size
		if node.position.y < floor_at:
			node.position.y = floor_at
			velocity = Vector3(velocity.x * 0.35, -velocity.y * 0.25, velocity.z * 0.35)
			piece.spin = (piece.spin as Vector3) * 0.4
		piece.velocity = velocity
		node.scale = (piece.shape as Vector3) * piece.size * _size * fading
		if piece.wisp != null:
			_stream(piece, (-velocity + Vector3.UP * 2.0).normalized())


## Lays the flame of a skull along way.
func _stream(piece: Dictionary, way: Vector3) -> void:
	var wisp := piece.wisp as Node3D
	var node := piece.node as Node3D
	var flicker := 0.85 + 0.25 * sin(_time * 19.0 + float(node.get_index()) * 2.3)
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.FORWARD).normalized()
	wisp.global_basis = Basis(side, way, side.cross(way)).scaled(Vector3(node.scale.x, node.scale.x * flicker, node.scale.x))
	wisp.global_position = node.global_position


## A beam a metre long along +Z from the origin: two crossed bands, soft at both ends.
func _beam_mesh() -> ArrayMesh:
	if _beam != null:
		return _beam
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.0, 0.0], [0.15, 0.85], [0.75, 0.65], [1.0, 0.0]]
	for side: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		for i in rows.size() - 1:
			var near: Array = rows[i]
			var far: Array = rows[i + 1]
			for edge: float in [-0.5, 0.5]:
				for point: Array in [[Vector3(0, 0, near[0]), near[1]], [side * edge + Vector3(0, 0, near[0]), 0.0],
						[side * edge + Vector3(0, 0, far[0]), 0.0], [Vector3(0, 0, near[0]), near[1]],
						[side * edge + Vector3(0, 0, far[0]), 0.0], [Vector3(0, 0, far[0]), far[1]]]:
					tool.set_color(Color(1.0, 1.0, 1.0, point[1]))
					tool.add_vertex(point[0])
	_beam = tool.commit()
	return _beam


## Lays a beam from from to to, width metres across.
func _lay(beam: Node3D, from: Vector3, to: Vector3, width: float) -> void:
	var way := to - from
	var length := way.length()
	if length < 0.01 or width < 0.005:
		beam.visible = false
		return
	beam.visible = true
	var along := way / length
	var side := along.cross(Vector3.UP if absf(along.y) < 0.99 else Vector3.RIGHT).normalized()
	beam.transform = Transform3D(Basis(side * width, along.cross(side).normalized() * -width, along * length), from)


## A tongue of fire a metre tall standing on the origin: two crossed leaves.
func _flame_mesh() -> ArrayMesh:
	if _flame != null:
		return _flame
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Height, half width and strength up the leaf.
	var rows := [[-0.16, 0.0, 0.0], [0.0, 0.26, 0.9], [0.28, 0.2, 0.65], [0.6, 0.09, 0.3], [1.0, 0.0, 0.0]]
	for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		for i in rows.size() - 1:
			var low: Array = rows[i]
			var high: Array = rows[i + 1]
			for edge: float in [-1.0, 1.0]:
				for point: Array in [[Vector3(0.0, low[0], 0.0), low[2]], [side * edge * low[1] + Vector3.UP * low[0], 0.0],
						[side * edge * high[1] + Vector3.UP * high[0], 0.0], [Vector3(0.0, low[0], 0.0), low[2]],
						[side * edge * high[1] + Vector3.UP * high[0], 0.0], [Vector3(0.0, high[0], 0.0), high[2]]]:
					tool.set_color(Color(1.0, 1.0, 1.0, point[1]))
					tool.add_vertex(point[0])
	_flame = tool.commit()
	return _flame


## One puff of soft sparks, radius metres round at, going up and out.
func _sparks(at: Vector3, count: int, radius: float, slow: float, fast: float, spread := 25.0,
		gravity := 0.8) -> void:
	var sparks := Fx._particles(maxi(1, count / 2) if lean else count, 1.4, 0.16, _color)
	sparks.one_shot = true
	sparks.explosiveness = 0.7
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = radius * _size
	sparks.direction = Vector3.UP
	sparks.spread = spread
	sparks.gravity = Vector3(0.0, gravity, 0.0)
	sparks.initial_velocity_min = slow
	sparks.initial_velocity_max = fast
	if _spark_glow == null:
		_spark_glow = Fx._puff_material().duplicate() as StandardMaterial3D
		_spark_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	(sparks.mesh as QuadMesh).material = _spark_glow
	sparks.position = at
	add_child(sparks)
	_emit(sparks)


## Dust thrown out along the floor.
func _dust(count: int, speed: float) -> void:
	var tone := Color(0.46, 0.44, 0.47).lerp(_color, 0.2)
	var dust := Fx._particles(maxi(1, count / 2) if lean else count, 1.3, 1.5 * _size, tone)
	# Dust from the first, not the white heart a mist has.
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([Color(tone, 0.7), Color(tone, 0.45), Color(tone, 0.0)])
	dust.color_ramp = ramp
	dust.one_shot = true
	dust.explosiveness = 0.95
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.9 * _size
	dust.direction = Vector3(1.0, 0.0, 0.0)
	dust.spread = 180.0
	dust.flatness = 0.95
	dust.initial_velocity_min = speed * 0.5 * _size
	dust.initial_velocity_max = speed * _size
	dust.damping_min = 9.0
	dust.damping_max = 13.0
	dust.gravity = Vector3(0.0, 0.5, 0.0)
	dust.position.y = 0.4 * _size
	add_child(dust)
	_emit(dust)


## Starts a puff. The shader warm-up builds one of each outside the tree, only for its mesh and material.
func _emit(puff: CPUParticles3D) -> void:
	if puff.is_inside_tree():
		puff.emitting = true
