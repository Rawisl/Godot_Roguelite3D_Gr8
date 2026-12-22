class_name TowerBarLayer
extends Control
## A green HP bar over every standing tower, gone once the tower falls. Built in code; the size and
## colours are exports.

@export var bar_size := Vector2(64, 8)
## Metres above the foot of the tower where the bar floats.
@export var head_height := 3.2
@export var fill_color := Color(0.298, 0.733, 0.251, 1.0)
@export var back_color := Color(0.1647, 0.1843, 0.2275, 1.0)

var _bars: Dictionary = {}  # Tower -> ProgressBar
var _fill := StyleBoxFlat.new()
var _back := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill.bg_color = fill_color
	_fill.set_corner_radius_all(4)
	_back.bg_color = back_color
	_back.set_corner_radius_all(4)


func _process(_delta: float) -> void:
	for tower: Variant in _bars.keys():
		if not is_instance_valid(tower):
			(_bars[tower] as ProgressBar).queue_free()
			_bars.erase(tower)
	var camera := get_viewport().get_camera_3d()
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower != null:
			_place(tower, camera)


func _place(tower: Tower, camera: Camera3D) -> void:
	var bar: ProgressBar = _bars.get(tower)
	if bar == null:
		bar = _make_bar()
		_bars[tower] = bar
	var head := tower.global_position + Vector3.UP * head_height
	bar.visible = tower.health.hp > 0 and tower.is_visible_in_tree() \
			and camera != null and not camera.is_position_behind(head)
	if not bar.visible:
		return
	bar.max_value = tower.health.max_hp
	bar.value = tower.health.hp
	bar.position = camera.unproject_position(head) - bar_size * 0.5


func _make_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override(&"fill", _fill)
	bar.add_theme_stylebox_override(&"background", _back)
	add_child(bar)
	bar.size = bar_size
	return bar
