extends RefCounted
## What sets the cave's bosses apart as their blows land: Tinh Thach's crystals grow and burst, Khien Mo's
## blows throw up slabs of tomb stone in a wave of gold, Cai Nguc's drive hot iron stakes out of the floor in
## a rain of sparks and links. Looks only: where a blow lands and what it does is the bosses' own.
##
## Each call adds its nodes under holder (world positions) and they free themselves, as those of cave_fx.gd do.
## However many pieces a thing has, it is one MultiMesh, so it is drawn in one call. What is drawn here has to
## be in fx/cave_boss_fx.tscn too, for the shader warm-up.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const Pieces := preload("res://levels/cave/enemies/break_pieces.gd")
const Rubble := preload("res://levels/cave/enemies/ice_rubble.gd")
const GROWTH := preload("res://levels/cave/enemies/fx/growth.gdshader")

const CYAN := Color("5fe6ff")
const GOLD := Color("ffc850")
const DUST := Color("b9a98c")
const EMBER := Color("ff7420")
const SMOKE := Color("8a5a40")

## Seconds a piece takes to shoot up, and to go.
const RISE := 0.14
const SINK := 0.3

static var _meshes: Dictionary = {}
static var _body: ShaderMaterial
static var _lights: Dictionary = {}


# --- Tinh Thach ---

## Crystals bloom out of the floor, the tallest in the middle, and burst into glints.
static func crystal_blow(holder: Node, at: Vector3, radius: float) -> void:
	CoopMode.echo(&"cave_boss_fx", &"crystal_blow", [holder, at, radius])
	Fx.flash(holder, at + Vector3.UP * 0.8, CYAN, radius * 1.7, 0.28)
	Fx.cracks(holder, at, radius, 2.0)
	Fx.ring(holder, at, radius * 1.2, CYAN, 0.45)
	bloom(holder, at, radius * 0.3, 5, radius * 0.72, 0.0)
	bloom(holder, at, radius * 0.8, 11, radius * 0.46, 0.07)
	glints(holder, at + Vector3.UP * 0.4, 18, radius * 1.1, 0.0)


## A ring of crystals leaning outward, a small one at the foot of each, that burst after hold seconds.
static func bloom(holder: Node, at: Vector3, radius: float, count: int, tall: float, delay: float, hold := 0.5) -> void:
	CoopMode.echo(&"cave_boss_fx", &"bloom", [holder, at, radius, count, tall, delay, hold])
	var spots: Array = []
	var start := randf() * TAU
	for i in count:
		var turn := start + TAU * i / count + randf_range(-0.18, 0.18)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		_crystal_spot(spots, out * radius * randf_range(0.85, 1.12), out, tall * randf_range(0.7, 1.15), delay + randf() * 0.05)
	_grow(holder, at, crystal_mesh(), spots, hold)
	glints(holder, at + Vector3.UP * tall * 0.4, count * 2, radius + 1.2, delay + RISE + hold)


## Crystals that run round with a sweep, from its right to its left, sweep degrees wide about yaw.
static func crystal_sweep(holder: Node, at: Vector3, yaw: float, reach: float, sweep: float) -> void:
	CoopMode.echo(&"cave_boss_fx", &"crystal_sweep", [holder, at, yaw, reach, sweep])
	var spots: Array = []
	var count := maxi(6, roundi(sweep / 13.0))
	for i in count:
		var share := float(i) / (count - 1)
		var turn := yaw + deg_to_rad(lerpf(-sweep, sweep, share) * 0.46)
		var out := Vector3(sin(turn), 0.0, cos(turn))
		# Blown over the way the arm goes.
		var along := out.cross(Vector3.DOWN)
		for row in 2:
			_crystal_spot(spots, out * reach * (0.6 + 0.3 * row) * randf_range(0.95, 1.05), (out + along * 1.4).normalized(),
					(0.75 + 0.45 * row) * randf_range(0.8, 1.2), 0.13 * share)
	_grow(holder, at, crystal_mesh(), spots, 0.32)
	Fx.arc(holder, at + Vector3.UP * 1.0, yaw, reach, CYAN, sweep)
	var middle := at + Vector3(sin(yaw), 0.0, cos(yaw)) * reach * 0.65
	glints(holder, middle + Vector3.UP * 0.7, 20, reach * 0.6, 0.06)


static func _crystal_spot(spots: Array, place: Vector3, lean_to: Vector3, tall: float, delay: float) -> void:
	var lean := Basis(lean_to.cross(Vector3.DOWN).normalized(), randf_range(0.2, 0.5)) * Basis(Vector3.UP, randf() * TAU)
	spots.append([place, lean, Vector3(tall * 0.42, tall, tall * 0.42), delay])
	var small := tall * 0.5
	var aside := place + lean_to.rotated(Vector3.UP, randf_range(0.8, 2.2) * (1.0 if randf() < 0.5 else -1.0)) * tall * 0.3
	spots.append([aside, Basis(lean_to.cross(Vector3.DOWN).normalized(), 0.75) * Basis(Vector3.UP, randf() * TAU),
			Vector3(small * 0.45, small, small * 0.45), delay + 0.04])


## Slivers of light thrown up that hang and turn as they go out.
static func glints(holder: Node, at: Vector3, count: int, spread: float, delay: float, color := CYAN) -> void:
	CoopMode.echo(&"cave_boss_fx", &"glints", [holder, at, count, spread, delay, color])
	throw(holder, at, glint_mesh(), light(color), count, {"spread": spread, "rise": 1.5, "size": Vector3(0.13, 0.3, 0.13),
			"seconds": 0.75, "delay": delay, "spin": 7.0, "drop": 0.3})


# --- Khien Mo ---

## Slabs of tomb stone heaved up round at in a wave of gold.
static func tomb_blow(holder: Node, at: Vector3, radius: float) -> void:
	CoopMode.echo(&"cave_boss_fx", &"tomb_blow", [holder, at, radius])
	Fx.flash(holder, at + Vector3.UP * 0.6, GOLD, radius * 1.5, 0.25)
	Fx.cracks(holder, at, radius, 2.0, Color("fff1c4"), Color("ff9d1e"))
	Fx.ring(holder, at, radius * 1.15, GOLD, 0.42, 0.22)
	Fx.ring(holder, at, radius * 0.85, GOLD, 0.7, 0.16)
	slabs(holder, at, radius * 0.82, maxi(8, roundi(radius * 2.6)), 1.85, 0.03)
	stones(holder, at + Vector3.UP * 0.3, 12, radius * 1.1, 0.26)
	Fx.cloud(holder, at + Vector3.UP * 0.3, radius * 0.65, 16, 1.2, DUST)


## Slabs standing up on a ring, faces outward, tipped back by the blow in the middle.
static func slabs(holder: Node, at: Vector3, radius: float, count: int, tall: float, delay: float) -> void:
	CoopMode.echo(&"cave_boss_fx", &"slabs", [holder, at, radius, count, tall, delay])
	var spots: Array = []
	var start := randf() * TAU
	for i in count:
		var turn := start + TAU * i / count + randf_range(-0.08, 0.08)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var high := tall * randf_range(0.75, 1.15)
		var facing := Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.BACK, randf_range(-0.16, 0.16))
		spots.append([out * radius, Basis(out.cross(Vector3.DOWN).normalized(), randf_range(0.25, 0.5)) * facing,
				Vector3(high * 0.8, high, high * 0.8), delay + randf() * 0.05])
	_grow(holder, at, slab_mesh(), spots, 0.5)


static func stones(holder: Node, at: Vector3, count: int, spread: float, size: float, push := Vector3.ZERO) -> void:
	CoopMode.echo(&"cave_boss_fx", &"stones", [holder, at, count, spread, size, push])
	throw(holder, at, Rubble.boulder(), Rubble.stone(), count, {"spread": spread, "rise": 1.5, "size": Vector3.ONE * size,
			"seconds": 0.8, "spin": 9.0, "push": push})


## What a charge wears while it runs, for the boss to carry and drop with end_run: a bow wave of gold before its
## shields and dust behind. It faces +Z, as the boss does.
static func run(boss: Node3D, size: float) -> Node3D:
	CoopMode.echo(&"cave_boss_fx", &"run", [boss, size])
	var root := Node3D.new()
	boss.add_child(root)
	for row in 2:
		var bow := MeshInstance3D.new()
		bow.mesh = _made(&"bow", func() -> Mesh: return Fx.curtain(PI * 0.5 - 1.05, PI * 0.5 + 1.05))
		bow.material_override = light(Color(GOLD, 1.0 - 0.4 * row))
		bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bow.scale = Vector3(1.9 + 0.45 * row, 2.3 - 0.9 * row, 1.7 + 0.5 * row) * size
		bow.position = Vector3(0.0, 0.05, 0.35 * size)
		root.add_child(bow)
	var dust := Fx._particles(30, 0.6, 1.3 * size, DUST)
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.8 * size
	dust.direction = Vector3.UP
	dust.spread = 50.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 2.0
	dust.position = Vector3(0.0, 0.3, -0.5 * size)
	root.add_child(dust)
	dust.emitting = true
	CoopMode.track(root)
	return root


## Lets the dust of a run settle where it is and takes the rest away.
static func end_run(trail: Node3D) -> void:
	if not is_instance_valid(trail) or trail.is_queued_for_deletion():
		return
	CoopMode.echo(&"cave_boss_fx", &"end_run", [trail])
	var boss := trail.get_parent()
	if boss != null and boss.is_inside_tree() and boss.get_parent() != null:
		for dust: CPUParticles3D in trail.find_children("*", "CPUParticles3D", false, false):
			dust.emitting = false
			dust.reparent(boss.get_parent())
			Fx._free_after(dust, dust.lifetime + 0.1)
	trail.queue_free()


# --- Cai Nguc ---

## Hot stakes driven up through the floor, sparks, and links torn off the chain.
static func iron_blow(holder: Node, at: Vector3, radius: float) -> void:
	CoopMode.echo(&"cave_boss_fx", &"iron_blow", [holder, at, radius])
	Fx.flash(holder, at + Vector3.UP * 0.5, EMBER, radius * 1.4, 0.24)
	Fx.cracks(holder, at, radius, 2.2, Color("ffe2b0"), Color("ff4a08"))
	Fx.ring(holder, at, radius * 1.15, EMBER, 0.45, 0.28)
	stakes(holder, at, radius * 0.82, maxi(10, roundi(radius * 3.0)), 2.0, 0.03)
	if radius > 5.0:
		stakes(holder, at, radius * 0.42, 9, 1.5, 0.0)
	sparks(holder, at + Vector3.UP * 0.3, 30, radius * 1.2)
	throw(holder, at + Vector3.UP * 0.3, Pieces._chain(), Pieces._iron(EMBER), 7, {"spread": radius * 0.95, "rise": 2.0,
			"size": Vector3.ONE * 0.8, "seconds": 0.85, "spin": 8.0})
	Fx.cloud(holder, at + Vector3.UP * 0.2, radius * 0.55, 12, 1.1, SMOKE)


static func stakes(holder: Node, at: Vector3, radius: float, count: int, tall: float, delay: float) -> void:
	CoopMode.echo(&"cave_boss_fx", &"stakes", [holder, at, radius, count, tall, delay])
	var spots: Array = []
	var start := randf() * TAU
	for i in count:
		var turn := start + TAU * i / count + randf_range(-0.12, 0.12)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var high := tall * randf_range(0.7, 1.2)
		spots.append([out * radius * randf_range(0.92, 1.08), Basis(out.cross(Vector3.DOWN).normalized(), randf_range(0.2, 0.55))
				* Basis(Vector3.UP, randf() * TAU), Vector3(high * 0.36, high, high * 0.36), delay + randf() * 0.05])
	_grow(holder, at, stake_mesh(), spots, 0.5)


## Streaks that fly out from at and burn away.
static func sparks(holder: Node, at: Vector3, count: int, spread: float, push := Vector3.ZERO, color := EMBER) -> void:
	CoopMode.echo(&"cave_boss_fx", &"sparks", [holder, at, count, spread, push, color])
	throw(holder, at, glint_mesh(), light(color), count, {"spread": spread, "rise": 1.1, "size": Vector3(0.1, 0.8, 0.1),
			"seconds": 0.5, "along": true, "push": push})


# --- what they are made of ---

## Pieces that shoot up out of the floor where they stand, stay for hold seconds and go back down.
## spots: [place, how it leans, its size, seconds before it comes].
static func _grow(holder: Node, at: Vector3, mesh: Mesh, spots: Array, hold: float) -> void:
	var seconds := 0.0
	var reach := 1.0
	for spot: Array in spots:
		seconds = maxf(seconds, float(spot[3]) + RISE + hold + SINK)
		reach = maxf(reach, (spot[0] as Vector3).length() + (spot[2] as Vector3).y)
	_swarm(holder, at, mesh, body(), spots.size(), reach, seconds, func(i: int, t: float) -> Transform3D:
		var spot: Array = spots[i]
		var u := (t - float(spot[3])) / RISE
		if u <= 0.0:
			return _nothing(spot[0])
		# Past its height and back, as a thing thrown up is.
		var up := 1.0 if u >= 1.0 else 1.0 + 2.7 * pow(u - 1.0, 3.0) + 1.7 * pow(u - 1.0, 2.0)
		var left := 1.0 - smoothstep(0.0, SINK, t - float(spot[3]) - RISE - hold)
		var size: Vector3 = spot[2]
		return Transform3D((spot[1] as Basis) * Basis.from_scale(Vector3(size.x * left, maxf(size.y * up * left, 0.001), size.z * left)
				.max(Vector3.ONE * 0.001)), spot[0]))


## count pieces thrown up and out from at. how: spread and rise in metres, size, seconds, and if wanted delay, spin
## (radians a second), along (each points the way it flies), push (metres they all drift) and drop (how much of the
## fall back to the floor there is, 1 for all of it).
static func throw(holder: Node, at: Vector3, mesh: Mesh, material: Material, count: int, how: Dictionary) -> void:
	var delay: float = how.get("delay", 0.0)
	var seconds: float = how.seconds
	var push: Vector3 = how.get("push", Vector3.ZERO)
	var along: bool = how.get("along", false)
	var spin: float = how.get("spin", 0.0)
	var fall: float = (Fx.holder_floor(holder) + 0.1 - at.y) * float(how.get("drop", 1.0))
	var ends: Array[Vector3] = []
	var rises := PackedFloat32Array()
	var sizes: Array[Vector3] = []
	var axes: Array[Vector3] = []
	for i in count:
		ends.append(Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf()) / count) * float(how.spread) * randf_range(0.35, 1.0) + push)
		rises.append(float(how.rise) * randf_range(0.4, 1.2))
		sizes.append((how.size as Vector3) * randf_range(0.6, 1.3))
		axes.append(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.4).normalized())
	_swarm(holder, at, mesh, material, count, float(how.spread) + push.length() + 2.0, delay + seconds, func(i: int, t: float) -> Transform3D:
		var u := (t - delay) / seconds
		if u <= 0.0 or u >= 1.0:
			return _nothing(Vector3.ZERO)
		var place := ends[i] * u + Vector3.UP * (fall * u * u + rises[i] * 4.0 * u * (1.0 - u))
		var size := sizes[i] * (1.0 - smoothstep(0.65, 1.0, u))
		var turn := Basis()
		if along:
			var way := ends[i] + Vector3.UP * (2.0 * fall * u + rises[i] * 4.0 * (1.0 - 2.0 * u))
			turn = Basis(Quaternion(Vector3.UP, way.normalized())) if way.length_squared() > 0.001 else turn
		else:
			turn = Basis(axes[i], spin * (t - delay) + i)
		return Transform3D(turn * Basis.from_scale(size.max(Vector3.ONE * 0.001)), place))


static func _nothing(at: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at)


## count copies of mesh, each where place(index, seconds in) says, drawn in one call.
static func _swarm(holder: Node, at: Vector3, mesh: Mesh, material: Material, count: int, reach: float, seconds: float,
		place: Callable) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-reach, -2.0, -reach), Vector3(reach * 2.0, reach + 5.0, reach * 2.0))
	holder.add_child(node)
	node.global_position = at
	var pose := func(t: float) -> void:
		for i in count:
			many.set_instance_transform(i, place.call(i, t))
	pose.call(0.0)
	var tween := node.create_tween()
	tween.tween_method(pose, 0.0, seconds, seconds)
	tween.tween_callback(node.queue_free)


## Everything solid here: the colour is in the corners, and their alpha is how much of it glows.
static func body() -> ShaderMaterial:
	if _body == null:
		_body = ShaderMaterial.new()
		_body.shader = GROWTH
		_body.set_shader_parameter(&"glow", 1.5)
	return _body


static func light(color: Color) -> StandardMaterial3D:
	if not _lights.has(color):
		_lights[color] = Fx.glow_material(color)
	return _lights[color]


static func _made(name: StringName, make: Callable) -> Mesh:
	if not _meshes.has(name):
		_meshes[name] = make.call()
	return _meshes[name]


## A cut gem one metre tall on the origin: deep blue at the root, alight at the tip.
static func crystal_mesh() -> Mesh:
	return _made(&"crystal", func() -> Mesh:
		return _turned([[0.0, 0.3], [0.38, 0.5], [0.74, 0.34], [1.0, 0.0]],
				[Color(0.07, 0.2, 0.5, 0.15), Color(0.12, 0.45, 0.85, 0.35), Color(0.35, 0.85, 1.0, 0.8), Color(0.88, 1.0, 1.0, 1.0)], 6))


## A crooked iron stake one metre tall, its end still glowing from the forge.
static func stake_mesh() -> Mesh:
	return _made(&"stake", func() -> Mesh:
		return _turned([[0.0, 0.5], [0.12, 0.56], [0.62, 0.2], [1.0, 0.0]],
				[Color(0.3, 0.27, 0.29, 0.0), Color(0.42, 0.38, 0.4, 0.0), Color(0.62, 0.34, 0.22, 0.15), Color(1.0, 0.5, 0.14, 1.0)], 4))


static func glint_mesh() -> Mesh:
	return _made(&"glint", func() -> Mesh:
		return _turned([[-0.5, 0.0], [0.1, 0.5], [0.5, 0.0]], [Color(1, 1, 1, 0.2), Color.WHITE, Color(1, 1, 1, 0.6)], 4))


## Flat faces round the Y axis. profile: [height, radius] from the foot up, each with a colour.
static func _turned(profile: Array, colors: Array, sides: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in profile.size() - 1:
		for i in sides:
			var corners: Array[Vector3] = []
			for step: Array in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i + 1]]:
				var a := TAU * float(step[1]) / sides
				corners.append(Vector3(cos(a) * profile[step[0]][1], profile[step[0]][0], sin(a) * profile[step[0]][1]))
			_face(tool, corners, [colors[r], colors[r + 1], colors[r + 1], colors[r]], Vector3(cos(TAU * (i + 0.5) / sides), 0.0, sin(TAU * (i + 0.5) / sides)))
	return tool.commit()


## A slab one metre tall, cut like the shields it carries: stone faces and an edge of gold.
static func slab_mesh() -> Mesh:
	return _made(&"slab", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var outline := [Vector2(-0.36, -0.1), Vector2(-0.46, 0.6), Vector2(-0.27, 0.9), Vector2(0.0, 1.0), Vector2(0.27, 0.9),
				Vector2(0.46, 0.6), Vector2(0.36, -0.1)]
		var low := Color(0.36, 0.47, 0.48, 0.0)
		var high := Color(0.72, 0.84, 0.78, 0.05)
		var gold := Color(0.95, 0.76, 0.36, 0.4)
		for side: float in [1.0, -1.0]:
			var middle := Vector3(0.0, 0.5, side * 0.19)
			for i in outline.size():
				var a: Vector2 = outline[i]
				var b: Vector2 = outline[(i + 1) % outline.size()]
				_face(tool, [middle, Vector3(a.x, a.y, side * 0.12), Vector3(b.x, b.y, side * 0.12)] as Array[Vector3],
						[low.lerp(high, 0.6), low.lerp(high, a.y), low.lerp(high, b.y)], Vector3(0.0, 0.0, side))
		for i in outline.size() - 1:
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[i + 1]
			_face(tool, [Vector3(a.x, a.y, 0.12), Vector3(a.x, a.y, -0.12), Vector3(b.x, b.y, -0.12), Vector3(b.x, b.y, 0.12)] as Array[Vector3],
					[gold, gold, gold, gold], Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5 - 0.4, 0.0))
		return tool.commit())


## One flat face of three or four corners, turned to look along out.
static func _face(tool: SurfaceTool, corners: Array[Vector3], colors: Array, out: Vector3) -> void:
	for t in corners.size() - 2:
		var three := [0, t + 1, t + 2]
		var normal := (corners[three[2]] - corners[0]).cross(corners[three[1]] - corners[0])
		if normal.length_squared() < 1e-10:
			continue
		if normal.dot(out) < 0.0:
			normal = -normal
			three = [0, t + 2, t + 1]
		for k: int in three:
			tool.set_normal(normal.normalized())
			tool.set_color(colors[k])
			tool.add_vertex(corners[k])
