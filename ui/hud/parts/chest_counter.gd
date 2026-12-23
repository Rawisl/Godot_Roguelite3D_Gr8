class_name ChestCounter
extends PanelContainer
## The chests of the run, over the health bar, clear of the repair button: a small chest icon and a number. Picking one up makes the
## whole counter swell once and settle back. Built in code; the colours are exports.

## Seconds of the swell and how big it gets, in real time so the game speed does not change it.
@export var pop_time := 0.28
@export var pop_scale := 1.35
@export var icon_size := 42.0
@export var wood_color := Color(0.42, 0.26, 0.12, 1.0)
@export var lid_color := Color(0.52, 0.34, 0.17, 1.0)
@export var trim_color := Color(0.9098, 0.7607, 0.3529, 1.0)

var _value := Label.new()
var _icon := _ChestIcon.new()
var _tween: Tween


## The small chest drawn in the counter.
class _ChestIcon extends Control:
	var wood := Color.WHITE
	var lid := Color.WHITE
	var trim := Color.WHITE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(w * 0.1, h * 0.45, w * 0.8, h * 0.4), wood)
		draw_rect(Rect2(w * 0.08, h * 0.2, w * 0.84, h * 0.28), lid)
		draw_rect(Rect2(w * 0.08, h * 0.42, w * 0.84, h * 0.08), trim)
		draw_rect(Rect2(w * 0.43, h * 0.38, w * 0.14, h * 0.2), trim)
		draw_rect(Rect2(w * 0.1, h * 0.45, w * 0.8, h * 0.4), trim, false, 2.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = tr(&"hud.chests.tip")
	var empty := StyleBoxEmpty.new()
	add_theme_stylebox_override(&"panel", empty)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 4)
	add_child(row)
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.wood = wood_color
	_icon.lid = lid_color
	_icon.trim = trim_color
	row.add_child(_icon)
	_value.theme_type_variation = &"HudLabel"
	_value.custom_minimum_size = Vector2(26, 0)
	_value.add_theme_constant_override(&"outline_size", 4)
	_value.add_theme_font_size_override(&"font_size", 28)
	_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_value)
	EventBus.chest_collected.connect(_on_chest_collected)
	EventBus.run_started.connect(_on_run_started)
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	set_total(run_state.get_chest_total() if run_state != null else 0)


## The number shown.
func get_total() -> int:
	return int(_value.text) if _value.text.is_valid_int() else 0


func set_total(total: int) -> void:
	_value.text = str(total)


## The swell: grows to pop_scale and back once.
func pop() -> void:
	pivot_offset = size * 0.5
	if _tween != null:
		_tween.kill()
	scale = Vector2.ONE
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_property(self, ^"scale", Vector2.ONE * pop_scale, pop_time * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", Vector2.ONE, pop_time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _on_chest_collected(_chest_id: StringName, run_total: int) -> void:
	set_total(run_total)
	pop()


func _on_run_started() -> void:
	set_total(0)
