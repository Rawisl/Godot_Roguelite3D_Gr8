extends MultiMeshInstance3D
## An iron chain stretched between two points of the world, a grapnel or an anchor on its far end.

const SPACING := 0.34
const MOST := 64
## The grapnel: prongs, metres of shank and of the bend, and its tube's thickness.
const PRONGS := 3
const SHANK := 0.5
const BEND := 0.26
const THICK := 0.075
## The grapnel's size over its mesh, so it reads from the game's camera.
const HOOK_SCALE := 1.6
const ANCHOR_SCALE := 2.3
## Metres the hook, and the anchor, stand out past the chain's end.
const HOOK_LENGTH := (SHANK + BEND) * HOOK_SCALE
const ANCHOR_LENGTH := (SHANK + BEND) * ANCHOR_SCALE

## Off for a length of chain with nothing on its end, such as the one between two hands.
var with_hook := true
## Where it runs now, and the glow of the anchor on it: a co-op server tells it to the players (CoopServer).
var ends := PackedVector3Array()
var anchor_color := Color.TRANSPARENT

var _hook_scale := HOOK_SCALE

var _hook := MeshInstance3D.new()


func _init() -> void:
	top_level = true
	var link := TorusMesh.new()
	link.inner_radius = 0.11
	link.outer_radius = 0.2
	link.rings = 8
	link.ring_segments = 5
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.42, 0.42, 0.48)
	iron.metallic = 0.7
	iron.roughness = 0.45
	link.material = iron
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = link
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-60, -10, -40), Vector3(120, 20, 80))
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.78, 0.8, 0.86)
	steel.metallic = 0.85
	steel.roughness = 0.3
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	steel.emission_enabled = true
	steel.emission = Color(0.55, 0.75, 0.95)
	steel.emission_energy_multiplier = 0.6
	_hook.mesh = grapnel()
	_hook.material_override = steel
	_hook.top_level = true
	_hook.visible = false
	add_child(_hook)


## Hangs an anchor glowing in color on the end in place of the grapnel.
func wear_anchor(color: Color) -> void:
	anchor_color = color
	_hook.mesh = grapnel(2, true)
	_hook_scale = ANCHOR_SCALE
	var steel := (_hook.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	steel.albedo_color = Color(0.5, 0.48, 0.6)
	steel.emission = color
	steel.emission_energy_multiplier = 0.9
	_hook.material_override = steel


func span(from: Vector3, to: Vector3) -> void:
	ends = [from, to]
	global_transform = Transform3D.IDENTITY
	var way := to - from
	var length := way.length()
	if length < 0.05:
		multimesh.visible_instance_count = 0
		_hook.visible = false
		return
	var along := way / length
	var side := along.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
	var up := side.cross(along)
	var count := mini(int(length / SPACING) + 1, MOST)
	var step := length / count
	for i in count:
		# The torus lies flat about its own up: every other link stands on edge, long along the chain.
		var basis := Basis(side, up, along) if i % 2 == 0 else Basis(up, -side, along)
		multimesh.set_instance_transform(i, Transform3D(basis.scaled_local(Vector3(0.8, 1.0, 1.3)),
				from + along * step * (i + 0.5)))
	multimesh.visible_instance_count = count
	# The grapnel points on down the chain, its prongs curling back toward the thrower.
	_hook.visible = with_hook
	_hook.global_transform = Transform3D(Basis(side, up, along).scaled_local(Vector3.ONE * _hook_scale), to)


## Hides chain and hook together.
func hide_all() -> void:
	ends.clear()
	multimesh.visible_instance_count = 0
	_hook.visible = false


## The grapnel's mesh, about its eye at the origin, pointing down +Z: a shank and curved barbs that
## bend back toward -Z. Two barbs and a stock across the shank make an anchor.
static func grapnel(prongs := PRONGS, stock := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, [Vector3(0, 0, -0.08), Vector3(0, 0, SHANK)], THICK * 1.15, THICK)
	# A ring at the eye, where the last link holds on.
	var eye: Array[Vector3] = []
	for i in 13:
		var a := TAU * i / 12.0
		eye.append(Vector3(cos(a) * 0.12, sin(a) * 0.12, -0.1))
	_tube(st, eye, THICK * 0.6, THICK * 0.6)
	if stock:
		_tube(st, [Vector3(-0.26, 0, 0.06), Vector3(0.26, 0, 0.06)], THICK * 0.8, THICK * 0.8)
	for p in prongs:
		var turn := Basis(Vector3.BACK, TAU * p / prongs)
		var points: Array[Vector3] = []
		for i in 11:
			# Out from the shank's head, round 210 degrees, so the tip hangs back like a barb.
			var angle := deg_to_rad(210.0) * i / 10.0
			points.append(turn * Vector3(0.0, BEND - BEND * cos(angle), SHANK + BEND * sin(angle)))
		_tube(st, points, THICK, THICK * 0.25)
	st.generate_normals()
	return st.commit()


## A tube through points, its radius going from r0 to r1.
static func _tube(st: SurfaceTool, points: Array[Vector3], r0: float, r1: float) -> void:
	const SIDES := 6
	var rings: Array = []
	for i in points.size():
		var ahead := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		ahead = ahead.normalized()
		var normal := ahead.cross(Vector3.UP)
		if normal.length_squared() < 0.01:
			normal = ahead.cross(Vector3.RIGHT)
		normal = normal.normalized()
		var bi := ahead.cross(normal)
		var radius := lerpf(r0, r1, float(i) / maxf(1.0, points.size() - 1))
		var ring: Array[Vector3] = []
		for s in SIDES:
			var a := TAU * s / SIDES
			ring.append(points[i] + (normal * cos(a) + bi * sin(a)) * radius)
		rings.append(ring)
	for i in rings.size() - 1:
		for s in SIDES:
			var n := (s + 1) % SIDES
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][n]
			var c: Vector3 = rings[i + 1][s]
			var d: Vector3 = rings[i + 1][n]
			st.add_vertex(a)
			st.add_vertex(c)
			st.add_vertex(b)
			st.add_vertex(b)
			st.add_vertex(c)
			st.add_vertex(d)
