@tool
class_name BossWheelRays
extends Control
## Light behind the card the boss wheel gave: rays out of the middle and a soft round glow, in one colour,
## fading to nothing at the edge of the control. The wheel turns the control slowly.

@export var colour := Color("ffd23f"):
	set(value):
		colour = value
		queue_redraw()
@export var rays := 14
## How bright the middle of a ray and of the glow is.
@export_range(0.0, 1.0) var ray_strength := 0.55
@export_range(0.0, 1.0) var glow_strength := 0.6
## Radius of the glow as a share of that of the rays.
@export_range(0.0, 1.0) var glow_reach := 0.62

const GLOW_SIDES := 40


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5


func _draw() -> void:
	var middle := size * 0.5
	var reach := minf(size.x, size.y) * 0.5
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var clear := Color(colour, 0.0)
	for i in rays:
		var at := TAU * i / rays
		# Every second ray is shorter.
		var far := reach * (1.0 if i % 2 == 0 else 0.78)
		points.append_array([middle, middle + Vector2.from_angle(at - PI / rays * 0.5) * far,
				middle + Vector2.from_angle(at + PI / rays * 0.5) * far])
		colors.append_array([Color(colour, ray_strength), clear, clear])
	for i in GLOW_SIDES:
		points.append_array([middle, middle + Vector2.from_angle(TAU * i / GLOW_SIDES) * reach * glow_reach,
				middle + Vector2.from_angle(TAU * (i + 1) / GLOW_SIDES) * reach * glow_reach])
		colors.append_array([Color(colour, glow_strength), clear, clear])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array(), points, colors)
