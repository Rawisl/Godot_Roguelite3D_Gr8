extends RefCounted
## The shapes of the regular enemies' blows, built from code in a few large facets: slash arcs,
## thrusts, long cuts, hit stars, the wind of a charge, low dust and the shadow a dash leaves behind. Each call
## adds its own nodes under holder (world positions) and they free themselves. Colours are in the
## materials given to it, art/materials/enemy_*.tres.

const SPARK := preload("res://art/materials/enemy_spark.tres")
const SCAR := preload("res://art/materials/enemy_scar.tres")

## Dust and other extras alive at once; past it new ones are left out, never a main shape.
const MAX_EXTRAS := 24
const EXTRA_GROUP := &"enemy_move_extra"
const MeshMerger := preload("res://entities/enemy/skinned_mesh_merger.gd")
const ARC_STEPS := 18

static var _arcs: Dictionary = {}
static var _strip: ArrayMesh
static var _spear: ArrayMesh
static var _star: ArrayMesh
static var _shell: ArrayMesh
static var _ring: ArrayMesh
static var _slab: ArrayMesh
static var _puff: SphereMesh


## A blade's path: a ridged crescent sweeping arc_deg wide in front of yaw, its outer edge exactly at
## reach. It goes the way the melee clips swing: from the unit's left, raised by tilt_deg, down to its
## right. thickness is the share of the reach it covers, tail how much of the arc shows at once.
static func slash(holder: Node, at: Vector3, yaw: float, reach: float, arc_deg: float, material: Material,
		elite := false, thickness := 0.4, seconds := 0.1, tail := 1.1, tilt_deg := 8.0) -> MeshInstance3D:
	CoopMode.echo(&"enemy_move_fx", &"slash", [holder, at, yaw, reach, arc_deg, material, elite, thickness, seconds, tail, tilt_deg])
	var node := _mesh(holder, _arc_mesh(arc_deg, thickness), material)
	node.global_position = at
	node.rotation = Vector3(0.0, yaw, deg_to_rad(tilt_deg))
	node.scale = Vector3(reach, minf(reach, 1.6), reach)
	_run(node, seconds, tail, 0.16, elite)
	return node


## A spearhead shooting length metres along way.
static func thrust(holder: Node, at: Vector3, way: Vector3, length: float, width: float, material: Material,
		elite := false, seconds := 0.07) -> void:
	CoopMode.echo(&"enemy_move_fx", &"thrust", [holder, at, way, length, width, material, elite, seconds])
	var node := _mesh(holder, _spear_mesh(), material)
	node.global_position = at
	node.rotation.y = atan2(way.x, way.z)
	node.scale = Vector3(width, width * 0.6, length)
	_run(node, seconds, 1.2, 0.16, elite)


## A burst running over the floor from at out to exactly radius metres, then falling apart: the size of
## what it hit, whatever else shows the blow.
static func ring(holder: Node, at: Vector3, radius: float, material: Material, seconds := 0.12, elite := false) -> void:
	CoopMode.echo(&"enemy_move_fx", &"ring", [holder, at, radius, material, seconds, elite])
	var node := _mesh(holder, _ring_mesh(), material)
	node.global_position = Vector3(at.x, at.y + 0.08, at.z)
	node.rotation.y = randf() * TAU
	node.scale = Vector3(radius * 0.25, minf(radius, 2.5), radius * 0.25)
	ShaderParams.set_param(node, &"tail", 1000.0)
	ShaderParams.set_param(node, &"elite", 1.0 if elite else 0.0)
	ShaderParams.set_param(node, &"seed", float(node.get_instance_id() % 97))
	var set_breakup := func(value: float) -> void: ShaderParams.set_param(node, &"breakup", value)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3(radius, minf(radius, 2.5), radius), seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(set_breakup, 0.0, 1.0, 0.22)
	tween.parallel().tween_property(node, "scale:y", 0.2, 0.22)
	tween.tween_callback(node.queue_free)


## Slabs of rock heaved out of the floor one after the other from from along way, length by width
## metres; they stand a moment and sink back.
static func slabs(holder: Node, from: Vector3, way: Vector3, length: float, width: float, material: Material) -> void:
	CoopMode.echo(&"enemy_move_fx", &"slabs", [holder, from, way, length, width, material])
	var rows := maxi(2, roundi(length / 0.9))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _slab_mesh()
	multi.instance_count = rows * 2
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The slabs move inside it: a box that holds them all, so it is never culled too soon.
	node.custom_aabb = AABB(Vector3(-width, -2.0, -1.0), Vector3(width * 2.0, 5.0, length + 2.0))
	holder.add_child(node)
	node.global_position = from
	node.rotation.y = atan2(way.x, way.z)
	var rests: Array[Transform3D] = []
	for i in rows * 2:
		var side := -1.0 if i % 2 == 0 else 1.0
		var size := Vector3(width * randf_range(0.46, 0.54), randf_range(0.75, 1.25), length / rows * 1.15)
		# Each leans away from the middle and towards where the shock runs.
		var lean := Basis.from_euler(Vector3(randf_range(0.35, 0.6), randf_range(-0.25, 0.25), -side * randf_range(0.15, 0.4)))
		rests.append(Transform3D(lean * Basis.from_scale(size),
				Vector3(side * width * 0.25, 0.0, length * (floorf(i * 0.5) + 0.5) / rows)))
	const RUN := 0.2
	const RISE := 0.08
	const STAND := 0.3
	const SINK := 0.4
	var place := func(time: float) -> void:
		for i in rests.size():
			var since := time - RUN * rests[i].origin.z / length
			var up := clampf(since / RISE, 0.0, 1.0) - clampf((since - RISE - STAND) / SINK, 0.0, 1.0)
			multi.set_instance_transform(i, rests[i].translated(Vector3.DOWN * 1.4 * (1.0 - up)))
	place.call(0.0)
	var total := RUN + RISE + STAND + SINK
	var tween := node.create_tween()
	tween.tween_method(place, 0.0, total, total)
	tween.tween_callback(node.queue_free)


## A straight cut from from to to, drawn in seconds and then held for hold before it breaks up from its
## start. gap above 0 makes it a row of dashes.
static func cut(holder: Node, from: Vector3, to: Vector3, width: float, material: Material, seconds := 0.1,
		hold := 0.12, elite := false, gap := 0.0) -> void:
	CoopMode.echo(&"enemy_move_fx", &"cut", [holder, from, to, width, material, seconds, hold, elite, gap])
	var way := to - from
	if way.length_squared() < 0.0001:
		return
	var node := _mesh(holder, _strip_mesh(), material)
	node.global_position = from
	node.rotation.y = atan2(way.x, way.z)
	node.scale = Vector3(width, width * 0.35, way.length())
	if gap > 0.0:
		ShaderParams.set_param(node, &"gap", gap)
		ShaderParams.set_param(node, &"facets", maxf(2.0, way.length()))
	_run(node, seconds, 1.3, 0.2, elite, hold)


## A dark mark on the floor: no edge and no glow, so it never reads as ground that still hurts.
static func scar(holder: Node, from: Vector3, to: Vector3, width: float, hold := 0.6, gap := 0.0, seconds := 0.08) -> void:
	CoopMode.echo(&"enemy_move_fx", &"scar", [holder, from, to, width, hold, gap, seconds])
	cut(holder, Vector3(from.x, from.y + 0.04, from.z), Vector3(to.x, from.y + 0.04, to.z), width, SCAR, seconds, hold,
			false, gap)


## A four-pointed star facing the camera where a blow lands, after delay seconds.
static func star(holder: Node, at: Vector3, size: float, material: Material = SPARK, turn := 0.0, delay := 0.0) -> void:
	CoopMode.echo(&"enemy_move_fx", &"star", [holder, at, size, material, turn, delay])
	var node := _mesh(holder, _star_mesh(), material)
	node.global_position = at
	var camera := node.get_viewport().get_camera_3d()
	if camera != null:
		node.global_basis = camera.global_basis.rotated(camera.global_basis.z.normalized(), turn)
	node.scale = Vector3.ONE * 0.01
	var tween := node.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(node, "scale", Vector3.ONE * size, 0.05).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "scale", Vector3(0.05, size * 1.1, 0.05), 0.1).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)


## Light running along a weapon from the hilt to the tip, arriving there after seconds. It is a child
## of the weapon; the caller frees it when the wind-up is cut short.
static func glint(weapon: MeshInstance3D, size: float, seconds: float, material: Material = SPARK) -> Node3D:
	var mesh := MeshMerger.mesh_of(weapon) if weapon != null else null
	if mesh == null:
		return null
	var box := mesh.get_aabb()
	var axis := box.get_longest_axis()
	var centre := box.get_center()
	var one := centre - axis * box.get_longest_axis_size() * 0.5
	var other := centre + axis * box.get_longest_axis_size() * 0.5
	var hilt := one if one.length() < other.length() else other
	var node := _mesh(weapon, _star_mesh(), material)
	node.scale = Vector3.ONE * size * 0.4
	node.position = hilt
	var tween := node.create_tween()
	tween.set_parallel()
	tween.tween_property(node, "position", one + other - hilt, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(node, "scale", Vector3.ONE * size, seconds)
	tween.chain().tween_callback(node.queue_free)
	return node


## A burst of low, solid dust from at, thrown along way.
static func dust(holder: Node, at: Vector3, way: Vector3, amount: int, size: float, speed: float, material: Material) -> void:
	CoopMode.echo(&"enemy_move_fx", &"dust", [holder, at, way, amount, size, speed, material])
	if _too_many(holder):
		return
	var puffs := _puffs(amount, size, material)
	puffs.one_shot = true
	puffs.explosiveness = 0.9
	puffs.direction = (way.normalized() + Vector3.UP * 0.35) if way.length_squared() > 0.001 else Vector3.UP
	puffs.spread = 35.0
	puffs.initial_velocity_min = speed * 0.6
	puffs.initial_velocity_max = speed
	holder.add_child(puffs)
	puffs.global_position = at
	puffs.emitting = true
	_free_after(puffs, puffs.lifetime + 0.1)


## Dust streaming off a moving unit from offset (in the unit's own space) until stop_stream.
static func stream(unit: Node3D, offset: Vector3, way: Vector3, size: float, material: Material) -> CPUParticles3D:
	if _too_many(unit):
		return null
	var puffs := _puffs(14, size, material)
	puffs.direction = way
	puffs.spread = 25.0
	puffs.initial_velocity_min = 1.0
	puffs.initial_velocity_max = 2.2
	unit.add_child(puffs)
	puffs.position = offset
	puffs.emitting = true
	return puffs


static func stop_stream(puffs: CPUParticles3D) -> void:
	if not is_instance_valid(puffs) or not puffs.emitting:
		return
	puffs.emitting = false
	if puffs.is_inside_tree():
		_free_after(puffs, puffs.lifetime)


## Smoke drawn together round at from radius away, for seconds.
static func gather(holder: Node, at: Vector3, radius: float, seconds: float, material: Material) -> void:
	CoopMode.echo(&"enemy_move_fx", &"gather", [holder, at, radius, seconds, material])
	if _too_many(holder):
		return
	var puffs := _puffs(9, 0.3, material)
	puffs.lifetime = maxf(seconds, 0.1)
	puffs.one_shot = true
	puffs.explosiveness = 0.6
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	puffs.emission_ring_axis = Vector3.UP
	puffs.emission_ring_radius = radius
	puffs.emission_ring_inner_radius = radius * 0.8
	puffs.emission_ring_height = 0.1
	puffs.gravity = Vector3.ZERO
	puffs.damping_min = 0.0
	puffs.damping_max = 0.0
	puffs.radial_accel_min = -2.0 * radius / (puffs.lifetime * puffs.lifetime)
	puffs.radial_accel_max = puffs.radial_accel_min
	holder.add_child(puffs)
	puffs.global_position = at
	puffs.emitting = true
	_free_after(puffs, puffs.lifetime + 0.1)


## The air a charge cuts through: a bow shell in front of offset and wind trailing length metres behind,
## width metres across. Move it on with blow, and let it go with release_wind.
static func wind(unit: Node3D, offset: Vector3, width: float, length: float, material: Material, elite := false) -> MeshInstance3D:
	var node := _mesh(unit, _shell_mesh(), material)
	node.position = offset
	node.scale = Vector3(width * 0.5, width * 0.5, length)
	ShaderParams.set_param(node, &"elite", 1.0 if elite else 0.0)
	return node


## The wind slides back as its rider covers metres.
static func blow(node: MeshInstance3D, metres: float) -> void:
	if is_instance_valid(node):
		ShaderParams.set_param(node, &"travel", metres)


## Lets the wind run on past its rider and die down.
static func release_wind(node: MeshInstance3D, holder: Node) -> void:
	if not is_instance_valid(node):
		return
	if not node.is_inside_tree() or holder == null or not holder.is_inside_tree():
		node.queue_free()
		return
	node.reparent(holder)
	var ahead := node.global_position + node.global_basis.z.normalized() * 1.5
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "global_position", ahead, 0.25).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(value: float) -> void: ShaderParams.set_param(node, &"fade", value), 1.0, 0.0, 0.25)
	tween.chain().tween_callback(node.queue_free)


## The shadow of unit's model as it stands now: one solid mass that comes apart in seconds.
static func shade(unit: Node3D, model: Node3D, material: Material, seconds := 0.3) -> void:
	# There is nothing to see, and no skin to read back, without a renderer.
	if model == null or DisplayServer.get_name() == "headless":
		return
	var root := Node3D.new()
	unit.get_parent().add_child(root)
	var copies: Array[MeshInstance3D] = []
	for found in model.find_children("*", "MeshInstance3D", true, false):
		var source := found as MeshInstance3D
		if not source.is_visible_in_tree() or source.mesh == null:
			continue
		var skinned := source.skin != null and source.get_node_or_null(source.skeleton) is Skeleton3D
		var copy := _mesh(root, source.bake_mesh_from_current_skeleton_pose() if skinned else source.mesh, material)
		copy.global_transform = source.global_transform
		copies.append(copy)
	var tween := root.create_tween()
	tween.tween_method(func(value: float) -> void:
		for copy in copies:
			ShaderParams.set_param(copy, &"dissolve", value), 0.15, 1.0, seconds)
	tween.tween_callback(root.queue_free)


## The mesh of the weapon in the right hand of model.
static func weapon_of(model: Node) -> MeshInstance3D:
	var hand := model.find_child("RightHandSlot", true, false) if model != null else null
	if hand == null:
		return null
	for found in hand.find_children("*", "MeshInstance3D", true, false):
		if (found as MeshInstance3D).is_visible_in_tree():
			return found as MeshInstance3D
	return null


## Out in seconds, held, then gone tail first while its facets fall out.
static func _run(node: MeshInstance3D, seconds: float, tail: float, fade: float, elite: bool, hold := 0.0) -> void:
	ShaderParams.set_param(node, &"tail", tail)
	ShaderParams.set_param(node, &"elite", 1.0 if elite else 0.0)
	ShaderParams.set_param(node, &"seed", float(node.get_instance_id() % 97))
	ShaderParams.set_param(node, &"head", 0.0)
	var set_head := func(value: float) -> void: ShaderParams.set_param(node, &"head", value)
	var set_breakup := func(value: float) -> void: ShaderParams.set_param(node, &"breakup", value)
	var tween := node.create_tween()
	tween.tween_method(set_head, 0.0, 1.0, maxf(seconds, 0.01)).set_ease(Tween.EASE_OUT)
	if hold > 0.0:
		tween.tween_interval(hold)
	tween.tween_method(set_head, 1.0, 1.0 + tail, fade)
	tween.parallel().tween_method(set_breakup, 0.0, 0.8, fade)
	tween.tween_callback(node.queue_free)


static func _too_many(node: Node) -> bool:
	return not node.is_inside_tree() or node.get_tree().get_node_count_in_group(EXTRA_GROUP) >= MAX_EXTRAS


static func _mesh(parent: Node, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	parent.add_child(node)
	return node


static func _free_after(node: Node, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(node.queue_free)


## Solid lumps that swell and shrink away, so dust costs no see-through layers.
static func _puffs(amount: int, size: float, material: Material) -> CPUParticles3D:
	if _puff == null:
		_puff = SphereMesh.new()
		_puff.radius = 0.5
		_puff.height = 0.8
		_puff.radial_segments = 6
		_puff.rings = 2
	var puffs := CPUParticles3D.new()
	puffs.emitting = false
	puffs.amount = amount
	puffs.lifetime = 0.45
	puffs.mesh = _puff
	puffs.material_override = material
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.gravity = Vector3(0.0, -1.0, 0.0)
	puffs.damping_min = 3.0
	puffs.damping_max = 5.0
	puffs.angle_min = -180.0
	puffs.angle_max = 180.0
	puffs.scale_amount_min = size * 0.6
	puffs.scale_amount_max = size * 1.3
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.4))
	swell.add_point(Vector2(0.3, 1.0))
	swell.add_point(Vector2(1.0, 0.0))
	puffs.scale_amount_curve = swell
	puffs.add_to_group(EXTRA_GROUP)
	return puffs


## A crescent of unit reach facing +Z, low on both rims and raised between them.
static func _arc_mesh(arc_deg: float, thickness: float) -> ArrayMesh:
	var key := Vector2(arc_deg, thickness)
	if _arcs.has(key):
		return _arcs[key]
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var half := deg_to_rad(arc_deg) * 0.5
	for i in ARC_STEPS + 1:
		var u := float(i) / ARC_STEPS
		var angle := lerpf(half, -half, u)
		var out := Vector3(sin(angle), 0.0, cos(angle))
		# Pointed at the start, broad for the rest of the way.
		var body := thickness * smoothstep(0.0, 0.45, u) * (1.0 - 0.75 * smoothstep(0.85, 1.0, u))
		rows[0].append(out * (1.0 - body))
		rows[1].append(out * (1.0 - body * 0.35) + Vector3.UP * body * 0.22)
		rows[2].append(out)
	_arcs[key] = _loft(rows, PackedFloat32Array([0.0, 0.62, 1.0]))
	return _arcs[key]


## A strip one metre long and wide from the origin to +Z, pointed at both ends.
static func _strip_mesh() -> ArrayMesh:
	if _strip == null:
		_strip = _blade(func(u: float) -> float: return sin(PI * clampf(u, 0.02, 0.98)))
	return _strip


## A spearhead one metre long and wide: narrow at the hand, broadest near the point.
static func _spear_mesh() -> ArrayMesh:
	if _spear == null:
		_spear = _blade(func(u: float) -> float: return u / 0.72 * 0.9 + 0.1 if u < 0.72 else (1.0 - u) / 0.28)
	return _spear


## A long ridged blade whose half width along its length is what width answers.
static func _blade(width: Callable) -> ArrayMesh:
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var steps := 12
	for i in steps + 1:
		var u := float(i) / steps
		var side: float = width.call(u) * 0.5
		rows[0].append(Vector3(-side, 0.0, u))
		rows[1].append(Vector3(0.0, side, u))
		rows[2].append(Vector3(side, 0.0, u))
	return _loft(rows, PackedFloat32Array([1.0, 0.0, 1.0]))


## Joins the rows of points into one surface; across gives UV.y of each row.
static func _loft(rows: Array[PackedVector3Array], across: PackedFloat32Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := rows[0].size() - 1
	for r in rows.size() - 1:
		for i in last:
			for corner: Vector2i in [Vector2i(r, i), Vector2i(r + 1, i), Vector2i(r + 1, i + 1),
					Vector2i(r, i), Vector2i(r + 1, i + 1), Vector2i(r, i + 1)]:
				tool.set_uv(Vector2(float(corner.y) / last, across[corner.x]))
				tool.add_vertex(rows[corner.x][corner.y])
	return tool.commit()


static func _star_mesh() -> ArrayMesh:
	if _star != null:
		return _star
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		for j: int in [i, i + 1]:
			var angle := TAU * j / 8.0
			tool.set_uv(Vector2(0.5, 1.0))
			tool.add_vertex(Vector3(sin(angle), cos(angle), 0.0) * (0.5 if j % 2 == 0 else 0.09))
		tool.set_uv(Vector2(0.5, 1.0))
		tool.add_vertex(Vector3.ZERO)
	_star = tool.commit()
	return _star


## An open shell of unit radius and length round -Z: a point in front that swells fast and then runs
## straight back. The part under the floor is left out.
static func _shell_mesh() -> ArrayMesh:
	if _shell != null:
		return _shell
	var stations: Array[float] = [0.0, 0.03, 0.08, 0.15, 0.25, 0.45, 0.7, 1.0]
	var rows: Array[PackedVector3Array] = []
	var along := PackedFloat32Array()
	for t in stations:
		var ring := PackedVector3Array()
		var radius := minf(1.0, sqrt(t / 0.25)) + 0.12 * t
		for i in 25:
			var angle := lerpf(-PI * 0.7, PI * 0.7, i / 24.0)
			ring.append(Vector3(sin(angle) * radius, cos(angle) * radius, -t))
		rows.append(ring)
		along.append(t)
	_shell = _loft(rows, along)
	return _shell


## A flat ring of unit radius with a ridge near its rim, open in the middle.
static func _ring_mesh() -> ArrayMesh:
	if _ring != null:
		return _ring
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in 27:
		var angle := TAU * i / 26.0
		var out := Vector3(sin(angle), 0.0, cos(angle))
		rows[0].append(out * 0.3)
		rows[1].append(out * 0.84 + Vector3.UP * (0.3 if i % 2 == 0 else 0.16))
		rows[2].append(out)
	_ring = _loft(rows, PackedFloat32Array([0.0, 0.7, 1.0]))
	return _ring


## A rough slab of unit size, its top broken off at a slant.
static func _slab_mesh() -> ArrayMesh:
	if _slab != null:
		return _slab
	var low: Array[Vector3] = [Vector3(-0.5, -0.6, -0.5), Vector3(0.5, -0.6, -0.5), Vector3(0.5, -0.6, 0.5), Vector3(-0.5, -0.6, 0.5)]
	var high: Array[Vector3] = [Vector3(-0.38, 0.45, -0.3), Vector3(0.3, 0.7, -0.36), Vector3(0.42, 0.35, 0.3), Vector3(-0.32, 0.2, 0.38)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in 4:
		var j := (i + 1) % 4
		for point: Vector3 in [low[i], high[j], high[i], low[i], low[j], high[j]]:
			tool.add_vertex(point)
	for point: Vector3 in [high[0], high[1], high[2], high[0], high[2], high[3]]:
		tool.add_vertex(point)
	tool.generate_normals()
	_slab = tool.commit()
	return _slab
