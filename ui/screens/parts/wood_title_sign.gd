@tool
class_name WoodTitleSign
extends Label
## The name of a wood screen on its hanging sign. The letters are drawn twice: the stone text on top, and
## under it the same words with a dark outline, which the stone shader would paint over.

## Key of the title in strings.csv.
@export var title: StringName:
	set(value):
		title = value
		_show_title()
## Light face of the letters, and how deep the cracks cut them (0 leaves them whole).
@export var stone_light := Color(1.0, 0.86, 0.5):
	set(value):
		stone_light = value
		_show_stone()
@export_range(0.0, 1.0) var crack_cut := 0.6:
	set(value):
		crack_cut = value
		_show_stone()


func _ready() -> void:
	_show_title()
	_show_stone()


## The material is local to the scene, so each sign keeps its own letters.
func _show_stone() -> void:
	if not is_node_ready():
		return
	var stone := material as ShaderMaterial
	stone.set_shader_parameter(&"stone_light", stone_light)
	stone.set_shader_parameter(&"crack_cut", crack_cut)


func _show_title() -> void:
	if not is_node_ready():
		return
	text = title
	(%TitleOutline as Label).text = title
