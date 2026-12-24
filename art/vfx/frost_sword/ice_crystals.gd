class_name IceCrystals
extends RefCounted
## Builds the crystals of the ice sword's effects into one mesh: the ones its last blow drives out of the ground
## (FrostBurst), those round the foot of a block of ice (IceBlock) and those that grow on the blade (FrostCrust).
## Every face has its own flat normal. UV: x across a face, y up the crystal; UV2: x what the caller gives, y a
## number of its own; CUSTOM0: its foot.

## Height share where a crystal starts to draw in to its point, and its width there.
const SHOULDER := 0.6
const SHOULDER_WIDTH := 0.8


static func begin() -> SurfaceTool:
	var tool_ := SurfaceTool.new()
	tool_.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool_.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	return tool_


## One crystal from foot along up (its length is the crystal's), width metres from its middle to an edge.
static func add(tool_: SurfaceTool, foot: Vector3, up: Vector3, width: float, share: float, rng: RandomNumberGenerator, sides := 5) -> void:
	var own := Vector2(share, rng.randf())
	var side := up.cross(Vector3.FORWARD if absf(up.normalized().z) < 0.9 else Vector3.RIGHT).normalized()
	var other := side.cross(up).normalized()
	var turn := rng.randf() * TAU
	var tip := foot + up + (side * rng.randf_range(-1.0, 1.0) + other * rng.randf_range(-1.0, 1.0)) * width * 0.5
	for i in sides:
		var a := turn + TAU * i / sides
		var b := turn + TAU * (i + 1) / sides
		var out_a := (side * cos(a) + other * sin(a)) * width
		var out_b := (side * cos(b) + other * sin(b)) * width
		var high_a := foot + up * SHOULDER + out_a * SHOULDER_WIDTH
		var high_b := foot + up * SHOULDER + out_b * SHOULDER_WIDTH
		quad(tool_, [foot + out_a, foot + out_b, high_a, high_b], [Vector2(0, 0), Vector2(1, 0), Vector2(0, SHOULDER), Vector2(1, SHOULDER)], foot, up, own)
		face(tool_, [high_a, high_b, tip], [Vector2(0, SHOULDER), Vector2(1, SHOULDER), Vector2(0.5, 1)], foot, up, own)


## Two triangles over four corners: 0 and 1 below, 2 and 3 above them.
static func quad(tool_: SurfaceTool, at: Array[Vector3], uv: Array[Vector2], foot: Vector3, axis: Vector3, own: Vector2) -> void:
	face(tool_, [at[0], at[1], at[2]], [uv[0], uv[1], uv[2]], foot, axis, own)
	face(tool_, [at[2], at[1], at[3]], [uv[2], uv[1], uv[3]], foot, axis, own)


## One triangle that looks away from the line through foot along axis.
static func face(tool_: SurfaceTool, at: Array[Vector3], uv: Array[Vector2], foot: Vector3, axis: Vector3, own: Vector2) -> void:
	var normal := (at[1] - at[0]).cross(at[2] - at[0]).normalized()
	var middle := (at[0] + at[1] + at[2]) / 3.0
	var on_axis := foot + axis * (middle - foot).dot(axis) / axis.length_squared()
	# Godot's front faces wind clockwise.
	var order: Array[int] = [0, 2, 1]
	if (middle - on_axis).dot(normal) < 0.0:
		normal = -normal
		order = [0, 1, 2]
	for corner in order:
		tool_.set_normal(normal)
		tool_.set_uv(uv[corner])
		tool_.set_uv2(own)
		tool_.set_custom(0, Color(foot.x, foot.y, foot.z))
		tool_.add_vertex(at[corner])
