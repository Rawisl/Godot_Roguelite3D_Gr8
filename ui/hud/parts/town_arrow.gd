class_name TownArrow
extends Control
## A guide arrow on a circle around the commander on screen, turned towards a spot in the world,
## with the walk left in metres under it. Its owner calls point_at() every frame the arrow should
## show; a frame without that call hides it.

## How quickly the arrow turns to a new heading (1/s).
const TURN := 9.0

## Distance from the commander's chest on screen, size, and colours.
@export var radius := 150.0
@export var size_px := 58.0
@export var fill := Color("#ffe7a8")
@export var outline := Color(0.05, 0.04, 0.03, 0.9)
## Height over the commander's feet that the circle is centred on.
@export var chest_height := 1.0

var _at := Vector2.ZERO
var _dir := Vector2.ZERO
var _metres := 0
var _on := false
var _aimed_frame := -10


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows the arrow this frame, pointing from the commander's feet towards the spot.
func point_at(feet: Vector3, spot: Vector3, camera: Camera3D, delta: float) -> void:
	var chest := feet + Vector3.UP * chest_height
	if camera.is_position_behind(chest):
		return
	var flat := spot - feet
	flat.y = 0.0
	var centre := camera.unproject_position(chest)
	var aim := (camera.unproject_position(chest + flat.normalized()) - centre).normalized()
	if aim == Vector2.ZERO:
		return
	# The arrow swings round to a new heading instead of jumping; it starts on target when it
	# first appears.
	var was_on := _aimed_frame >= Engine.get_process_frames() - 1 and _dir != Vector2.ZERO
	_dir = Vector2.RIGHT.rotated(lerp_angle(_dir.angle(), aim.angle(), 1.0 - exp(-delta * TURN))) if was_on else aim
	_at = centre + _dir * radius
	_metres = roundi(flat.length())
	_aimed_frame = Engine.get_process_frames()


## The box the arrow and its distance take on screen this frame, empty while it is hidden.
func shown_rect() -> Rect2:
	if _aimed_frame < Engine.get_process_frames() - 1:
		return Rect2()
	var middle := _at + _dir * size_px * 0.1 - _dir * 18.0
	var box := Vector2.ONE * (size_px + 70.0)
	return get_global_transform() * Rect2(middle - box * 0.5, box)


# The owner runs before its children, so by now this frame's point_at() call has come or not.
func _process(_delta: float) -> void:
	var on := _aimed_frame == Engine.get_process_frames()
	if on or _on:
		queue_redraw()
	_on = on


## The arrow's shape with its tip on a spot of canvas.
static func draw_head(canvas: CanvasItem, tip: Vector2, dir: Vector2, length: float, color: Color, edge: Color) -> void:
	var side := dir.orthogonal()
	var back := tip - dir * length
	var notch := tip - dir * length * 0.62
	var points := PackedVector2Array([tip, back + side * length * 0.62, notch, back - side * length * 0.62])
	canvas.draw_colored_polygon(points, color)
	points.append(tip)
	canvas.draw_polyline(points, edge, 4.0, true)


func _draw() -> void:
	if not _on:
		return
	# A small breathing push towards the spot.
	var push := sin(TimeManager.real_time * 4.0) * 6.0
	var tip := _at + _dir * (size_px * 0.6 + push)
	var back := tip - _dir * size_px
	draw_head(self, tip, _dir, size_px, fill, outline)
	# Distance under the arrow, so the player knows how far the walk is.
	var font := TownMarkers.TEXT_FONT
	var label := "%d m" % _metres
	var px := 28
	var at := back - _dir * 30.0 - Vector2(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, -px * 0.35)
	draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, outline)
	draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, fill)
