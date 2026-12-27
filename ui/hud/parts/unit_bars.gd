class_name UnitBars
extends Control
## HP bars over any number of units, all in one draw call. A ProgressBar of its own for each unit takes two, and a
## fight has dozens.
## Each frame: begin(), add() for every unit that shows one, then finish().

@export var bar_size := Vector2(64, 8)
@export var fill_color := Color(0.298, 0.733, 0.251, 1.0)
@export var back_color := Color(0.1647, 0.1843, 0.2275, 1.0)

## Where the bars stand (their middle) and how full each is, 0 to 1.
var _centers := PackedVector2Array()
var _shares := PackedFloat32Array()
var _drawn_centers := PackedVector2Array()
var _drawn_shares := PackedFloat32Array()
## Bars by half pixels of width, one set for each colour, ready to be laid down.
var _fills: Dictionary[int, WoodMesh] = {}
var _back: WoodMesh


func begin() -> void:
	_centers.clear()
	_shares.clear()


func add(center: Vector2, share: float) -> void:
	_centers.append(center)
	_shares.append(clampf(share, 0.0, 1.0))


func finish() -> void:
	if _centers == _drawn_centers and _shares == _drawn_shares:
		return
	_drawn_centers = _centers.duplicate()
	_drawn_shares = _shares.duplicate()
	queue_redraw()


## How many bars show.
func count() -> int:
	return _drawn_centers.size()


func _draw() -> void:
	if _back == null:
		_back = _pill(bar_size.x, back_color)
	var mesh := WoodMesh.new(get_canvas_item())
	for i in _drawn_centers.size():
		var at := Transform2D(0.0, _drawn_centers[i] - bar_size * 0.5)
		mesh.stamp(_back, at)
		var halves := roundi(bar_size.x * _drawn_shares[i] * 2.0)
		if halves <= 0:
			continue
		if not _fills.has(halves):
			_fills[halves] = _pill(halves * 0.5, fill_color)
		mesh.stamp(_fills[halves], at)
	mesh.flush()


## A bar with round ends and a soft edge, its top left corner at the origin.
func _pill(width: float, color: Color) -> WoodMesh:
	var soft := WoodMesh.FEATHER * 0.5
	var radius := minf(bar_size.y, width) * 0.5
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for corner in 4:
		var middle := Vector2(width - radius if corner in [0, 3] else radius, bar_size.y - radius if corner < 2 else radius)
		for step in 4:
			var way := Vector2.from_angle(PI * 0.5 * (corner + step / 3.0))
			inner.append(middle + way * maxf(radius - soft, 0.0))
			outer.append(middle + way * (radius + soft))
	var pill := WoodMesh.new()
	pill.fill(inner, color)
	pill.band(outer, inner, Color(color, 0.0), color)
	return pill
