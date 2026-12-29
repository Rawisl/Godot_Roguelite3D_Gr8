extends RefCounted
## What the stone throwers' shots look like: the stone and its trail of fire, the mark of where it will come
## down, and what the blow leaves on the ground. Meshes and materials are built once and shared by every
## thrower, so none of them is to be changed in place.

const Fx := preload("res://levels/inferno/siege_fx.gd")
const InfernoFx := preload("res://levels/inferno/enemies/inferno_fx.gd")

static var _stones: Dictionary[float, SphereMesh] = {}
static var _glow: StandardMaterial3D
static var _marks: Dictionary[float, ArrayMesh] = {}
static var _rings: Dictionary[float, TorusMesh] = {}
static var _discs: Dictionary[float, CylinderMesh] = {}


## A flat colour that takes no light and shows from both sides. A new one each call: the caller may change it.
static func paint(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = colour
	return material


## A glowing lump of rock, not yet in the tree.
static func stone(radius: float) -> MeshInstance3D:
	if not _stones.has(radius):
		var shape := SphereMesh.new()
		shape.radius = radius
		shape.height = radius * 1.8
		shape.radial_segments = 6
		shape.rings = 3
		_stones[radius] = shape
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.albedo_color = Color(0.3, 0.16, 0.12)
		_glow.emission_enabled = true
		_glow.emission = Color(1.0, 0.4, 0.06)
		_glow.emission_energy_multiplier = 0.9
	var rock := MeshInstance3D.new()
	rock.mesh = _stones[radius]
	rock.material_override = _glow
	return rock


## A stone with its trail of fire, not yet in the tree.
static func flying_stone() -> MeshInstance3D:
	var rock := stone(0.55)
	var trail := CPUParticles3D.new()
	trail.mesh = Fx.flake(Color(1.0, 0.5, 0.12), 0.4)
	trail.amount = 16
	trail.lifetime = 0.45
	trail.local_coords = false
	trail.gravity = Vector3.ZERO
	trail.scale_amount_curve = InfernoFx.shrink_curve()
	rock.add_child(trail)
	return rock


## The landing mark of a blow radius wide, flat on the ground: a broken rim, four arrowheads pointing in and a
## small cross at the middle. Nothing like the arcane circles of the skills and spawns.
static func mark(colour: StandardMaterial3D, radius: float) -> MeshInstance3D:
	if not _marks.has(radius):
		_marks[radius] = _mark_shape(radius)
	var made := MeshInstance3D.new()
	made.mesh = _marks[radius]
	made.material_override = colour
	return made


## A ring of dust running out to radius from at, and the burnt patch it leaves for a while. holder must be in
## the tree.
static func scorch(holder: Node, at: Vector3, radius: float) -> void:
	if not _rings.has(radius):
		var torus := TorusMesh.new()
		torus.inner_radius = radius - 0.3
		torus.outer_radius = radius
		torus.rings = 32
		torus.ring_segments = 3
		torus.material = paint(Color(1.0, 0.66, 0.25))
		_rings[radius] = torus
		var disc := CylinderMesh.new()
		disc.top_radius = radius * 0.55
		disc.bottom_radius = radius * 0.55
		disc.height = 0.02
		disc.radial_segments = 11
		disc.rings = 0
		_discs[radius] = disc
	var ring := MeshInstance3D.new()
	ring.mesh = _rings[radius]
	ring.scale = Vector3(0.25, 0.15, 0.25)
	holder.add_child(ring)
	ring.global_position = Vector3(at.x, 0.12, at.z)
	var out := ring.create_tween()
	out.tween_property(ring, "scale", Vector3(1.0, 0.05, 1.0), 0.28).set_ease(Tween.EASE_OUT)
	out.tween_callback(ring.queue_free)

	var burnt := paint(Color(0.06, 0.04, 0.035, 0.75))
	burnt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var patch := MeshInstance3D.new()
	patch.mesh = _discs[radius]
	patch.material_override = burnt
	holder.add_child(patch)
	patch.global_position = Vector3(at.x, 0.03, at.z)
	var fade := patch.create_tween()
	fade.tween_interval(2.5)
	fade.tween_property(burnt, "albedo_color:a", 0.0, 2.5)
	fade.tween_callback(patch.queue_free)


## The ring of dashes, arrow heads and cross that shows where a stone comes down.
static func _mark_shape(radius: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat := func(angle: float, out: float) -> Vector3:
		return Vector3(cos(angle) * out, 0.0, sin(angle) * out)
	var triangle := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		for point: Vector3 in [a, b, c]:
			tool.add_vertex(point)
	for i in 16:
		var from := TAU * i / 16.0
		var to := from + TAU / 16.0 * 0.55
		var a: Vector3 = flat.call(from, radius - 0.2)
		var b: Vector3 = flat.call(from, radius)
		var c: Vector3 = flat.call(to, radius)
		var d: Vector3 = flat.call(to, radius - 0.2)
		triangle.call(a, b, c)
		triangle.call(a, c, d)
	for i in 4:
		var angle := TAU * i / 4.0
		var along: Vector3 = flat.call(angle, 1.0)
		var across := Vector3(-along.z, 0.0, along.x)
		triangle.call(along * (radius - 1.2), along * (radius - 0.3) + across * 0.55,
				along * (radius - 0.3) - across * 0.55)
		# The cross.
		triangle.call(along * 0.6 + across * 0.08, along * 0.6 - across * 0.08, -across * 0.08)
		triangle.call(along * 0.6 + across * 0.08, -across * 0.08, across * 0.08)
	return tool.commit()
