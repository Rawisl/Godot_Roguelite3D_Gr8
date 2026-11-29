extends BaseButton

# Silhouette in the 600 x 338 reference frame of market_street.png.
const EDGE := [
	Vector2(46,123), Vector2(64,111), Vector2(70,93), Vector2(82,91),
	Vector2(275,92), Vector2(284,97), Vector2(286,105), Vector2(304,122),
	Vector2(301,137), Vector2(295,140), Vector2(306,298), Vector2(294,301),
	Vector2(47,301), Vector2(53,239), Vector2(58,140), Vector2(46,137)
]
@export_group("Colours")
## Dark outer focus outline.
@export var focus_outline := Color("#795018")
## Bright inner focus outline.
@export var focus_glow := Color("#ffda60")
@export_group("")

var keyboard_focus := false
var outline := PackedVector2Array()

func _ready() -> void:
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(_fit_outline)
	_fit_outline()

func _fit_outline() -> void:
	var source := Vector2(600,338)
	var scale_factor := maxf(size.x/source.x,size.y/source.y)
	var origin := (size-source*scale_factor)*0.5
	outline.clear()
	for point: Vector2 in EDGE:
		outline.append(origin+point*scale_factor)
	outline.append(outline[0])
	queue_redraw()

func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point,outline)

func _draw() -> void:
	if outline.size() > 1 and (is_hovered() or has_focus() and keyboard_focus):
		draw_polyline(outline, focus_outline, 7.0, true)
		draw_polyline(outline, focus_glow, 3.5, true)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		keyboard_focus = false
	elif event is InputEventKey or event is InputEventJoypadButton:
		keyboard_focus = true
	if has_focus():
		queue_redraw()
