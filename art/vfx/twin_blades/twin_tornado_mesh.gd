class_name TwinTornadoMesh
extends RefCounted
## The shapes of a whirlwind of the twin blades: a wide mouth, a narrow waist and a foot that flares out a little,
## wound of broad ribbons, and the arcs of wind round it. Built once and shared by all of them. UV, UV2 and
## CUSTOM0 are told in the shaders that draw them (twin_tornado_funnel, twin_tornado_wind).

const HEIGHT := 2.7
const STEPS := 40
const ROWS := 4

## The ribbons: where the middle of each starts and ends (share of the height), where it starts (degrees round), turns
## it goes round, half its width in metres, how far it lies outside the body, and 1 for the one that is all light. They
## differ in everything, so no two bright places ever stand side by side.
const RIBBONS: Array = [
	[0.015, 0.075, 0.0, 1.25, 0.10, 0.10, 0.0],
	[0.05, 0.27, 140.0, 1.15, 0.18, 0.02, 0.0],
	[0.16, 0.58, 262.0, 1.45, 0.085, -0.05, 1.0],
	[0.31, 0.56, 35.0, 1.2, 0.25, 0.02, 0.0],
	[0.48, 0.76, 190.0, 1.2, 0.29, 0.03, 0.0],
	[0.67, 0.90, 318.0, 1.25, 0.27, 0.05, 0.0],
	[0.84, 0.985, 95.0, 1.35, 0.21, 0.08, 0.0],
]
## Pale arcs of wind: height in metres, metres from the middle, degrees round, half the width, and the kind.
const ARCS: Array = [
	[0.35, 1.35, 170.0, 0.05, 0.0],
	[0.95, 1.55, 130.0, 0.09, 0.0],
	[1.55, 1.9, 150.0, 0.12, 0.0],
	[2.2, 2.05, 115.0, 0.08, 0.0],
	[0.10, 1.75, 250.0, 0.14, 1.0],
	[0.42, 1.25, 190.0, 0.08, 1.0],
	[0.85, 0.85, 210.0, 0.09, 1.0],
	[1.35, 1.05, 170.0, 0.10, 1.0],
	[1.85, 1.35, 200.0, 0.11, 1.0],
	[2.35, 1.6, 150.0, 0.09, 1.0],
]

static var _funnel: ArrayMesh
static var _wind: ArrayMesh
static var _ground: ArrayMesh
static var _glow: ArrayMesh


static func funnel() -> ArrayMesh:
	if _funnel == null:
		var tool_ := _begin()
		for i in RIBBONS.size():
			_ribbon(tool_, RIBBONS[i], fmod(0.17 + i * 0.618, 1.0))
		_funnel = tool_.commit()
	return _funnel


static func wind() -> ArrayMesh:
	if _wind == null:
		var tool_ := _begin()
		for i in ARCS.size():
			_arc(tool_, ARCS[i], fmod(0.31 + i * 0.618, 1.0))
		_wind = tool_.commit()
	return _wind


## A flat piece on the ground with UV in metres from its middle.
static func ground() -> ArrayMesh:
	if _ground == null:
		var half := 2.6
		var rows := MeshRows.new()
		rows.quad([Vector3(-half, 0.05, -half), Vector3(half, 0.05, -half), Vector3(-half, 0.05, half), Vector3(half, 0.05, half)],
				[Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)], Vector2.ZERO)
		_ground = rows.done()
	return _ground


## An upright piece with UV in metres from its foot; its shader turns it to the camera.
static func glow() -> ArrayMesh:
	if _glow == null:
		var half := 3.4
		var tall := 5.2
		var rows := MeshRows.new()
		rows.quad([Vector3(-half, -0.3, 0.0), Vector3(half, -0.3, 0.0), Vector3(-half, tall, 0.0), Vector3(half, tall, 0.0)],
				[Vector2(-half, -0.3), Vector2(half, -0.3), Vector2(-half, tall), Vector2(half, tall)], Vector2.ZERO)
		_glow = rows.done()
	return _glow


## Metres from the middle to the body at a share of the height.
static func radius_at(share: float) -> float:
	return 0.34 + 0.30 * (1.0 - smoothstep(0.0, 0.26, share)) + 0.80 * pow(smoothstep(0.26, 1.02, share), 1.2)


static func _begin() -> SurfaceTool:
	var tool_ := SurfaceTool.new()
	tool_.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool_.set_custom_format(0, SurfaceTool.CUSTOM_RG_FLOAT)
	return tool_


static func _ribbon(tool_: SurfaceTool, one: Array, own: float) -> void:
	var turns: float = one[3]
	var half: float = one[4]
	var long := TAU * turns * radius_at((float(one[0]) + float(one[1])) * 0.5)
	var place := func(u: float, v: float) -> Vector3:
		var angle := deg_to_rad(one[2]) - u * turns * TAU
		# Tilted, so it lies aslant round the body, and drawn to a point at both ends.
		var middle := lerpf(one[0], one[1], u) * HEIGHT + sin(angle + own * TAU) * half * 0.35
		var wide := half * pow(sin(PI * clampf(u, 0.0, 1.0)), 0.55)
		var y := maxf(middle + (v * 2.0 - 1.0) * wide, 0.02)
		# Its lower edge stands off the body, like a shingle.
		var out := radius_at(y / HEIGHT) + float(one[5]) + (1.0 - v) * half * 0.45
		return Vector3(cos(angle) * out, y, -sin(angle) * out)
	_band(tool_, place, own, float(one[6]), Color(long, half * 2.0, 0.0))


static func _arc(tool_: SurfaceTool, one: Array, own: float) -> void:
	var place := func(u: float, v: float) -> Vector3:
		var angle := own * TAU * 3.0 + deg_to_rad(one[2]) * u
		var side := (v * 2.0 - 1.0) * float(one[3])
		var out := float(one[1]) * lerpf(0.88, 1.06, u) + side * 0.5
		return Vector3(cos(angle) * out, float(one[0]) + side + sin(angle) * 0.07, -sin(angle) * out)
	_band(tool_, place, own, float(one[4]), Color(1.0, 1.0, 0.0))


static func _band(tool_: SurfaceTool, place: Callable, own: float, kind: float, numbers: Color) -> void:
	for i in STEPS:
		for k in ROWS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var u := float(i + corner.x) / STEPS
				var v := float(k + corner.y) / ROWS
				tool_.set_uv(Vector2(u, v))
				tool_.set_uv2(Vector2(own, kind))
				tool_.set_custom(0, numbers)
				tool_.add_vertex(place.call(u, v))
