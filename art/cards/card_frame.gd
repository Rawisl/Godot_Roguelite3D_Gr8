class_name CardFrame
extends Control
# TODO(kimvux): when the wave card art is final, replace this flat frame of the dropped weapon card with
# art in the same style as the wave cards (FlipCard), used by weapon_swap_cell.tscn.
## The dropped weapon card, face and back, drawn in code from a 520 x 720 design scaled to the control: a
## two-tone gold rim, then on the front a one colour picture window, a name ribbon, a text panel and a
## diamond badge on the top edge; on the back a diamond on navy.

const DESIGN := Vector2(520, 720)

@export var gold := Color8(255, 181, 52)
@export var gold_dark := Color8(214, 126, 40)
@export var ink := Color8(21, 16, 44)
@export var navy := Color8(37, 30, 70)
@export var back_accent := Color8(244, 84, 30)
@export var back_accent_dark := Color8(196, 52, 28)
## Picture window, name ribbon and text panel.
@export var art := Color8(60, 34, 50)
@export var ribbon := Color8(244, 84, 30)
@export var paper := Color8(251, 220, 208)
@export var is_back := false

var _unit := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	_unit = size.x / DESIGN.x
	var stretch := size.y / (DESIGN.y * _unit)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_unit, _unit * stretch))
	_box(Rect2(Vector2.ZERO, DESIGN), ink, 34)
	_box(Rect2(8, 8, 504, 704), gold, 28)
	var low := _style(gold_dark, 28)
	low.corner_radius_top_left = 0
	low.corner_radius_top_right = 0
	draw_style_box(low, Rect2(8, 380, 504, 332))
	_box(Rect2(22, 22, 476, 676), ink, 18)
	_box(Rect2(28, 28, 464, 664), navy, 14)
	if is_back:
		_draw_back()
	else:
		_draw_front()

func _draw_back() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(28, 460), Vector2(492, 260), Vector2(492, 682),
		Vector2(482, 692), Vector2(38, 692), Vector2(28, 682)]), ink)
	var centre := Vector2(260, 360)
	for layer in [[108.0, ink], [98.0, gold], [70.0, ink], [60.0, back_accent]]:
		_diamond(centre, layer[0], layer[0] * 1.3, layer[1])
	_diamond(centre, 60.0, 78.0, back_accent_dark)

func _draw_front() -> void:
	_box(Rect2(42, 42, 436, 434), art, 12)
	_box(Rect2(42, 462, 436, 60), ink, 10)
	_box(Rect2(48, 468, 424, 48), ribbon, 7)
	_box(Rect2(42, 534, 436, 144), ink, 12)
	_box(Rect2(48, 540, 424, 132), paper, 9)
	for layer in [[40.0, ink], [31.0, gold], [19.0, ribbon]]:
		_diamond(Vector2(260, 48), layer[0], layer[0] * 1.2, layer[1])

func _diamond(at: Vector2, half_width: float, half_height: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -half_height), at + Vector2(half_width, 0),
		at + Vector2(0, half_height), at + Vector2(-half_width, 0)]), color)

func _box(rect: Rect2, color: Color, radius: int) -> void:
	draw_style_box(_style(color, radius), rect)

func _style(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
