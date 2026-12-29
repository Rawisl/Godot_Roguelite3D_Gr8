extends SceneTree
## Builds the set dressing of the first map's Hazard Trial, the ruin of a royal keep, as one mesh in
## contents/assets/environment/hazard_room/. Run from the project folder:
##   Godot --headless --path . --script res://levels/corridor/hazard_ruins_builder.gd
## Room space as in hazard_room_builder.gd: -Z is the far side, +X is right. Sizes in metres.
## On the floor lie the flagstones of an old court; off the island, on rocks of their own, stand the broken columns and
## the gate of the keep with what is left of their banners. Nothing stands tall on the near side, where it would be
## between the camera and the fight. HazardRoom paints the surfaces by their names.

const PATH := "res://contents/assets/environment/hazard_room/hazard_room_ruins.res"
## Surface name -> the material it is built with.
const MATERIALS: Dictionary[String, String] = {
	"stone": "res://art/materials/struct_stone.tres",
	"rock": "res://art/materials/env_rock.tres",
	"paving": "res://art/materials/hazard_pad.tres",
	"trim": "res://art/materials/hazard_glow.tres",
	"banner": "res://art/materials/hazard_banner.tres",
}
## Above the floor, below the telegraphs.
const PAVING_Y := 0.022
const COLUMN_SIDES := 8
## Columns off the island: degrees from -Z toward +X, metres from the middle, shaft height, a banner or none.
const COLUMNS: Array[Array] = [
	[-52.0, 23.0, 3.4, false], [52.0, 23.5, 2.6, false],
	[-101.0, 20.5, 4.2, true], [101.0, 20.0, 3.3, true],
	[-128.0, 20.0, 2.0, false], [126.0, 21.0, 2.5, false],
	[-156.0, 20.5, 0.8, false], [153.0, 20.0, 0.6, false],
]
const GATE_DIST := 23.5
const GATE_HALF_SPAN := 3.4
const GATE_HEIGHT := 5.2
## Top of the rocks the ruins stand on, a little under the floor of the island.
const ROCK_TOP := -0.7

var _rng := RandomNumberGenerator.new()
var _surfaces: Dictionary[String, SurfaceTool] = {}


func _init() -> void:
	_rng.seed = 20261228
	for surface_name in MATERIALS:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Flat faces, as the low-poly models around it have.
		st.set_smooth_group(-1)
		st.set_material(load(MATERIALS[surface_name]))
		_surfaces[surface_name] = st
	_pave()
	_crest()
	for column in COLUMNS:
		var at := _out(column[0], column[1])
		_islet(at, 1.7)
		_column(at, column[2])
		if column[3]:
			_banner(at, column[2])
	_gate()
	var mesh := ArrayMesh.new()
	for surface_name in _surfaces:
		_surfaces[surface_name].generate_normals()
		_surfaces[surface_name].commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, surface_name)
	var err := ResourceSaver.save(mesh, PATH)
	print("hazard_ruins: %s, %d surfaces, %d triangles" % [error_string(err), mesh.get_surface_count(), mesh.get_faces().size() / 3])
	quit(0 if err == OK else 1)


static func _out(degrees: float, distance: float) -> Vector3:
	var angle := deg_to_rad(degrees)
	return Vector3(sin(angle), 0.0, -cos(angle)) * distance


#region Floor
## Two broken rings of flagstones and the road from the middle to the boss's pad.
func _pave() -> void:
	_flag_ring(6.1, 7.4, 26, 0.12)
	_flag_ring(11.2, 12.3, 38, 0.4)
	for row in 7:
		for side: float in [-0.56, 0.56]:
			if _rng.randf() < 0.14:
				continue
			var z := -(2.35 + row * 1.32)
			_slab(PackedVector2Array([Vector2(side - 0.5, z), Vector2(side + 0.5, z),
					Vector2(side + 0.5, z - 1.18), Vector2(side - 0.5, z - 1.18)]))


func _flag_ring(inner: float, outer: float, count: int, missing: float) -> void:
	for i in count:
		if _rng.randf() < missing:
			continue
		var from := TAU * i / count + 0.012
		var to := TAU * (i + 1) / count - 0.012
		_slab(PackedVector2Array([
			Vector2(cos(from), sin(from)) * inner, Vector2(cos(to), sin(to)) * inner,
			Vector2(cos(to), sin(to)) * outer, Vector2(cos(from), sin(from)) * outer]))


## One flagstone, its corners a little worn.
func _slab(corners: PackedVector2Array) -> void:
	var points: Array[Vector3] = []
	for corner in corners:
		points.append(Vector3(corner.x + _rng.randf_range(-0.09, 0.09), PAVING_Y, corner.y + _rng.randf_range(-0.09, 0.09)))
	_quad("paving", points[0], points[1], points[2], points[3], Vector3.UP)


## The keep's star in the middle of the court, inside the ring the commander lands in.
func _crest() -> void:
	for point in 8:
		var angle := TAU * point / 8.0
		var reach := 1.25 if point % 2 == 0 else 0.7
		var tip := Vector3(sin(angle) * reach, PAVING_Y, -cos(angle) * reach)
		var left := Vector3(sin(angle - 0.39) * 0.32, PAVING_Y, -cos(angle - 0.39) * 0.32)
		var right := Vector3(sin(angle + 0.39) * 0.32, PAVING_Y, -cos(angle + 0.39) * 0.32)
		_tri("trim" if point % 2 == 0 else "paving", Vector3(0.0, PAVING_Y, 0.0), left, tip, Vector3.UP)
		_tri("trim" if point % 2 == 0 else "paving", Vector3(0.0, PAVING_Y, 0.0), tip, right, Vector3.UP)
#endregion


#region Ruins
## A floating rock with a flat top, tapering to a point.
func _islet(at: Vector3, radius: float) -> void:
	var top := PackedVector3Array()
	var waist := PackedVector3Array()
	var sides := 7
	var turn := _rng.randf_range(0.0, TAU)
	for i in sides:
		var angle := turn + TAU * i / sides
		var way := Vector3(cos(angle), 0.0, sin(angle))
		top.append(at + way * radius * _rng.randf_range(0.9, 1.2) + Vector3.UP * ROCK_TOP)
		waist.append(at + way * radius * _rng.randf_range(0.55, 0.85) + Vector3.UP * (ROCK_TOP - _rng.randf_range(1.0, 1.7)))
	var middle := at + Vector3.UP * ROCK_TOP
	var tip := at + Vector3(_rng.randf_range(-0.4, 0.4), ROCK_TOP - _rng.randf_range(3.2, 4.4), _rng.randf_range(-0.4, 0.4))
	for i in sides:
		var j := (i + 1) % sides
		var out := (top[i] + top[j]) * 0.5 - middle
		_tri("rock", middle, top[i], top[j], Vector3.UP)
		_quad("rock", top[i], top[j], waist[j], waist[i], out)
		_tri("rock", waist[i], waist[j], tip, out + Vector3.DOWN)


## Plinth, eight-sided shaft and either a capital or, on most, a broken top.
func _column(at: Vector3, height: float) -> void:
	var base := at + Vector3.UP * ROCK_TOP
	_box(base + Vector3.UP * 0.25, Vector3(1.6, 0.5, 1.6), _rng.randf_range(0.0, 1.5), "stone")
	var whole := height > 3.8
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for i in COLUMN_SIDES:
		var angle := TAU * i / COLUMN_SIDES
		var way := Vector3(cos(angle), 0.0, sin(angle))
		bottom.append(base + way * 0.55 + Vector3.UP * 0.5)
		var cut := height if whole else height * _rng.randf_range(0.72, 1.12)
		top.append(base + way * 0.48 + Vector3.UP * (0.5 + cut))
	var crown := base + Vector3.UP * (0.5 + height * (1.0 if whole else 0.85))
	for i in COLUMN_SIDES:
		var j := (i + 1) % COLUMN_SIDES
		var out := (bottom[i] + bottom[j]) * 0.5 - base
		_quad("stone", bottom[i], bottom[j], top[j], top[i], Vector3(out.x, 0.0, out.z))
		_tri("stone", crown, top[i], top[j], Vector3.UP)
	if whole:
		_box(base + Vector3.UP * (0.75 + height), Vector3(1.5, 0.5, 1.5), 0.0, "stone")
	# What broke off lies at its foot.
	for piece in 2:
		var spot := base + _out(_rng.randf_range(0.0, 360.0), _rng.randf_range(1.0, 1.35)) + Vector3.UP * 0.18
		_box(spot, Vector3(0.55, 0.36, 0.42) * _rng.randf_range(0.7, 1.2), _rng.randf_range(0.0, 3.0), "stone")


## A torn banner on the side of a column that faces the court.
func _banner(at: Vector3, height: float) -> void:
	var toward := -at.normalized()
	var side := toward.cross(Vector3.UP).normalized()
	_hang(at + toward * 0.62 + Vector3.UP * (ROCK_TOP + 0.3 + height), side, toward, 0.95, minf(2.4, height - 0.6))


## Rod, cloth with a swallow tail and a gold stripe, hung from top_middle and seen from both sides.
func _hang(top_middle: Vector3, side: Vector3, toward: Vector3, width: float, drop: float) -> void:
	var half := side * width * 0.5
	var turn := atan2(-side.z, side.x)
	_box(top_middle, Vector3(width + 0.3, 0.1, 0.1), turn, "trim")
	var a := top_middle - half
	var b := top_middle + half
	var c := b + Vector3.DOWN * drop
	var d := a + Vector3.DOWN * (drop * 0.86)
	var notch := top_middle + Vector3.DOWN * (drop * 0.7)
	for face: float in [1.0, -1.0]:
		var lift := toward * 0.012 * face
		_tri("banner", a + lift, b + lift, notch + lift, toward * face)
		_tri("banner", a + lift, notch + lift, d + lift, toward * face)
		_tri("banner", b + lift, c + lift, notch + lift, toward * face)
		var stripe := toward * 0.022 * face
		var high := Vector3.DOWN * (drop * 0.18)
		var low := Vector3.DOWN * (drop * 0.27)
		_quad("trim", a + high + stripe, b + high + stripe, b + low + stripe, a + low + stripe, toward * face)


## The keep's gate behind the boss's pad: two piers, half a lintel still across, the rest fallen.
func _gate() -> void:
	var middle := _out(0.0, GATE_DIST)
	_islet(middle + Vector3.RIGHT * -GATE_HALF_SPAN, 2.2)
	_islet(middle + Vector3.RIGHT * GATE_HALF_SPAN, 2.2)
	var foot := middle + Vector3.UP * ROCK_TOP
	for side: float in [-1.0, 1.0]:
		var pier := foot + Vector3.RIGHT * GATE_HALF_SPAN * side
		var tall := GATE_HEIGHT if side < 0.0 else GATE_HEIGHT - 1.1
		var courses := 5
		for course in courses:
			var step := tall / courses
			_box(pier + Vector3.UP * (step * (course + 0.5)),
					Vector3(_rng.randf_range(1.55, 1.75), step - 0.05, _rng.randf_range(1.25, 1.4)),
					_rng.randf_range(-0.04, 0.04), "stone")
		_hang(pier + Vector3(0.0, tall - 0.5, 0.75), Vector3.RIGHT, Vector3.BACK, 1.1, 2.8)
	# Over the higher pier the lintel still reaches toward the other.
	var over := foot + Vector3(-GATE_HALF_SPAN + 1.3, GATE_HEIGHT + 0.4, 0.0)
	_box(over, Vector3(4.4, 0.8, 1.5), 0.0, "stone")
	_box(over + Vector3(-0.6, 0.58, 0.0), Vector3(1.0, 0.36, 1.2), 0.0, "stone")
	_box(foot + Vector3(GATE_HALF_SPAN - 1.5, 0.35, 1.2), Vector3(2.0, 0.7, 1.1), 0.5, "stone")
#endregion


#region Triangles
## A box turned by yaw round its centre.
func _box(centre: Vector3, size: Vector3, yaw: float, surface_name: String) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var x := basis.x * size.x * 0.5
	var y := Vector3.UP * size.y * 0.5
	var z := basis.z * size.z * 0.5
	var faces: Array[Array] = [[x, y, z], [-x, y, z], [y, x, z], [-y, x, z], [z, x, y], [-z, x, y]]
	for face in faces:
		var out: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		_quad(surface_name, centre + out - u - v, centre + out + u - v, centre + out + u + v, centre + out - u + v, out)


## Adds a triangle facing out_dir (Godot draws clockwise triangles as front faces).
func _tri(surface_name: String, a: Vector3, b: Vector3, c: Vector3, out_dir: Vector3) -> void:
	if (b - a).cross(c - a).dot(out_dir) > 0.0:
		var t := b
		b = c
		c = t
	var st := _surfaces[surface_name]
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _quad(surface_name: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out_dir: Vector3) -> void:
	_tri(surface_name, a, b, c, out_dir)
	_tri(surface_name, a, c, d, out_dir)
#endregion
