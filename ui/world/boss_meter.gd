class_name BossMeter
extends CanvasLayer
## A short line of text over a bar, following something on screen: how close the commander is to
## breaking a boss's stance, or to tearing out of its grip. Its owner sets fill and closes it.

const BAR := Vector2(190.0, 15.0)
const TEXT_SIZE := 22
const BACK := Color(0.0, 0.0, 0.0, 0.85)

var _target: Node3D
var _height := 0.0
var _color := Color.WHITE
var _text: StringName
var _box := Control.new()
var _fill := ColorRect.new()
var _label := Label.new()


static func open(world: Node, target: Node3D, height: float, text: StringName, color: Color) -> BossMeter:
	var meter := BossMeter.new()
	meter._target = target
	meter._height = height
	meter._text = text
	meter._color = color
	world.add_child(meter)
	return meter


func _ready() -> void:
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	add_child(_box)
	var label := _label
	label.text = tr(_text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 6)
	label.position = Vector2(-BAR.x, -TEXT_SIZE - 14.0)
	label.size = Vector2(BAR.x * 3.0, TEXT_SIZE + 6.0)
	_box.add_child(label)
	var back := ColorRect.new()
	back.color = BACK
	back.position = Vector2(-2.0, -2.0)
	back.size = BAR + Vector2(4.0, 4.0)
	_box.add_child(back)
	_fill.color = _color
	_fill.size = Vector2(0.0, BAR.y)
	_box.add_child(_fill)


## Changes what it says and the colour of its bar.
func say(text: StringName, color: Color) -> void:
	_text = text
	_color = color
	_label.text = tr(text)
	_fill.color = color


## What it says, as a key.
func saying() -> StringName:
	return _text


## 0 empty, 1 full.
func set_fill(share: float) -> void:
	_fill.size.x = BAR.x * clampf(share, 0.0, 1.0)


func fill() -> float:
	return _fill.size.x / BAR.x


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(_target) or not _target.is_inside_tree():
		_box.visible = false
		return
	var at := _target.global_position + Vector3.UP * _height
	_box.visible = not camera.is_position_behind(at)
	if _box.visible:
		_box.position = camera.unproject_position(at) - Vector2(BAR.x * 0.5, BAR.y)
