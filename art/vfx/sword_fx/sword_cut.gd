class_name SwordCut
extends SwordFxPart
## One cut of an element's sword: a band laid down where the blade really goes. The way of the blade in
## each clip is recorded (combo7_paths.tres, 120 places a second); as the clip plays, each place it passes is
## put into the world with the commander where they stand at that moment, so the band is right at the blade
## at any attack speed and frame rate, and follows the step they take while they swing.
## The owner calls begin(), advance() while the blade cuts and end() when the cut is over or broken off; the
## band then goes out on its own. What it looks like is up to its material.

## Places a second in the recorded way.
const SAMPLE_RATE := 120.0
## Columns the band lays between two of them, on a curve through both: a fast turn stays round.
const COLUMNS_BETWEEN := 3
const COLUMN_RATE := SAMPLE_RATE * COLUMNS_BETWEEN
## Rows of the band across the blade, as parts of the way from the guard to the edge; past 1 is what
## the edge throws out.
const ROWS: Array[float] = [0.0, 0.4, 0.75, 1.0, 1.26]

## Where the band starts and where its bright edge lies, in metres along the blade from the hand. The edge
## lies past the steel, on the reach of the hit.
@export var guard_at := 0.5
@export var edge_at := 1.9
## Seconds a point of the band shows once the blade passed it, and the seconds the end takes to close to a
## point after the cut.
@export var life := 0.42
@export var close_time := 0.09
## Turns of the side by side sheets of a cut round the way it goes, in degrees. More than one for the last
## blow, whose cut stands straight up: from above one sheet would be a line. Not a PackedFloat32Array: the
## export drops the values a scene gives one.
@export var sheets: Array[float] = [0.0]
## A look of its own for this cut, in place of the scene's.
@export var band_material: ShaderMaterial
## Metres the commander may move between two frames of a cut; more is a jump, which ends it.
@export var longest_step := 1.5

## Metres from where the model stands down to the ground, for a cut that goes round a point in the air.
var floor_below := 0.0

var _path: Dictionary = {}
var _cutting := false
var _done := 0
var _last_time := 0.0
var _last_clock := 0.0
var _last_fox := Transform3D.IDENTITY
## Per column put down so far: the guard end, the way along the blade (one metre), the way across the cut, when.
var _hands := PackedVector3Array()
var _ways := PackedVector3Array()
var _sides := PackedVector3Array()
var _born := PackedFloat32Array()
var _ended_at := 0.0
var _mesh := ArrayMesh.new()
var _look: ShaderMaterial

@onready var _band := $Band as MeshInstance3D


func _ready() -> void:
	super()
	top_level = true
	global_transform = Transform3D.IDENTITY
	_band.mesh = _mesh
	if band_material != null:
		_band.material_override = band_material
	_look = _band.material_override as ShaderMaterial
	ShaderParams.set_param(_band, &"band_width", edge_at - guard_at)
	hide()


## The material the scene was made with, before this cut wrote its own values to a copy.
func look() -> ShaderMaterial:
	return _look


func is_free() -> bool:
	return not visible


func is_cutting() -> bool:
	return _cutting


## Starts a cut along path (one clip of combo7_paths.tres); fox is where the model stands.
func begin(path: Dictionary, fox: Transform3D, show_time := -1.0) -> void:
	_path = path
	_cutting = true
	_done = 0
	_last_time = float(path.t0)
	_last_clock = clock
	_last_fox = fox
	_hands.clear()
	_ways.clear()
	_sides.clear()
	_born.clear()
	_mesh.clear_surfaces()
	ShaderParams.set_param(_band, &"cut_length", _edge_length(path))
	ShaderParams.set_param(_band, &"seed", randf())
	ShaderParams.set_param(_band, &"floor_y", fox.origin.y - floor_below)
	ShaderParams.set_param(_band, &"life", show_time if show_time > 0.0 else life)
	ShaderParams.set_param(_band, &"closed", 0.0)
	ShaderParams.set_param(_band, &"tint", Color(1, 1, 1, 0))
	show()


## Metres the bright edge travels in the whole cut.
func _edge_length(path: Dictionary) -> float:
	var tips: PackedVector3Array = path.tip
	var hands: PackedVector3Array = path.base
	var length := 0.0
	var last := Vector3.INF
	for i in tips.size():
		var edge := hands[i] + (tips[i] - hands[i]).normalized() * edge_at
		if last != Vector3.INF:
			length += last.distance_to(edge)
		last = edge
	return length


## The clip has come to clip_time with the model at fox: puts down every column the blade passed since.
func advance(clip_time: float, fox: Transform3D) -> void:
	if not _cutting:
		return
	if fox.origin.distance_to(_last_fox.origin) > longest_step:
		end()
		return
	var from := float(_path.t0)
	var upto := minf(clip_time, float(_path.t1))
	var count := ((_path.tip as PackedVector3Array).size() - 1) * COLUMNS_BETWEEN + 1
	while _done < count and from + _done / COLUMN_RATE <= upto:
		_put_down(from + _done / COLUMN_RATE, clip_time, fox)
		_done += 1
	_build(upto, clip_time, fox)
	_last_time = clip_time
	_last_clock = clock
	_last_fox = fox
	if clip_time >= float(_path.t1):
		end()


func end() -> void:
	if not _cutting:
		return
	_cutting = false
	_ended_at = clock
	if _hands.size() < 2:
		hide()


## Colours this cut for a passive card.
func tint(color: Color) -> void:
	ShaderParams.set_param(_band, &"tint", Color(color, 0.7))


func _process(delta: float) -> void:
	super(delta)
	if not visible or _cutting:
		return
	ShaderParams.set_param(_band, &"closed", clampf((clock - _ended_at) / maxf(close_time, 0.001), 0.0, 1.0))
	if clock - _ended_at > float(ShaderParams.get_param(_band, &"life")):
		hide()


## The blade at clip second at, with the model and the clock as they were on the way from the last call.
func _place(at: float, clip_time: float, fox: Transform3D) -> Array:
	var share := clampf(inverse_lerp(_last_time, clip_time, at), 0.0, 1.0) if clip_time > _last_time else 1.0
	var stood := _last_fox.interpolate_with(fox, share)
	var tips: PackedVector3Array = _path.tip
	var hands: PackedVector3Array = _path.base
	var where := clampf((at - float(_path.t0)) * SAMPLE_RATE, 0.0, tips.size() - 1.0)
	var i := mini(int(where), tips.size() - 2)
	var hand := _on_curve(hands, i, where - i)
	var tip := _on_curve(tips, i, where - i)
	var way := (tip - hand).normalized()
	var side := (tips[i + 1] - tips[i]).cross(way).normalized()
	return [stood * hand, stood.basis * way, stood.basis * side, lerpf(_last_clock, clock, share)]


## Where the point so many metres from the hand along the blade is at a clip second of path, as seen from the model.
static func edge_of(path: Dictionary, at: float, along: float) -> Vector3:
	var tips: PackedVector3Array = path.tip
	var hands: PackedVector3Array = path.base
	var where := clampf((at - float(path.t0)) * SAMPLE_RATE, 0.0, tips.size() - 1.0)
	var i := mini(int(where), tips.size() - 2)
	var hand := _on_curve(hands, i, where - i)
	return hand + (_on_curve(tips, i, where - i) - hand).normalized() * along


## The point share of the way from point i to the next one, on a smooth curve through them all.
static func _on_curve(points: PackedVector3Array, i: int, share: float) -> Vector3:
	var before := points[maxi(i - 1, 0)]
	var after := points[mini(i + 2, points.size() - 1)]
	return points[i].cubic_interpolate(points[i + 1], before, after, share)


func _put_down(at: float, clip_time: float, fox: Transform3D) -> void:
	var place := _place(at, clip_time, fox)
	_hands.append(place[0])
	_ways.append(place[1])
	_sides.append(place[2])
	_born.append(place[3])


func _build(upto: float, clip_time: float, fox: Transform3D) -> void:
	if _hands.is_empty():
		return
	# A last column right at the blade, between two recorded places.
	var hands := _hands.duplicate()
	var ways := _ways.duplicate()
	var sides := _sides.duplicate()
	var born := _born.duplicate()
	var now := _place(upto, clip_time, fox)
	hands.append(now[0])
	ways.append(now[1])
	sides.append(now[2])
	born.append(now[3])
	var whole := maxf(float(_path.t1) - float(_path.t0), 0.001)
	var columns := hands.size()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	var cut_end := clampf((upto - float(_path.t0)) / whole, 0.0, 1.0)
	for sheet in sheets.size():
		var turn := deg_to_rad(sheets[sheet])
		var first := verts.size()
		for c in columns:
			var way := ways[c] * cos(turn) + sides[c] * sin(turn)
			var u := (c / COLUMN_RATE) / whole if c < columns - 1 else cut_end
			for row in ROWS:
				verts.append(hands[c] + way * lerpf(guard_at, edge_at, row))
				uvs.append(Vector2(u, row))
				uv2s.append(Vector2(born[c], sheet * 0.31))
		for c in columns - 1:
			for r in ROWS.size() - 1:
				var a := first + c * ROWS.size() + r
				var b := a + ROWS.size()
				indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ShaderParams.set_param(_band, &"cut_end", cut_end)


## The bright edge of the band at its newest column. For tests.
func edge_now() -> Vector3:
	var place := _place(minf(_last_time, float(_path.t1)), _last_time, _last_fox)
	return place[0] + place[1] * edge_at
