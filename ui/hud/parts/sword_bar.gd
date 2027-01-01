class_name SwordBar
extends Control
## The bar under the run clock of a sword that gathers something: a track that fills and a face in the medallion. RageBar and ThunderBar
## say what fills it.

## Share of the track that is lit right now.
var _lit := 0.0

@onready var _track: Control = $Track
@onready var _fill: TextureRect = %Fill
@onready var _orb: TextureRect = $Orb
@onready var _face: TextureRect = $Face


func _ready() -> void:
	visible = false


## The commander may have taken the sword up before the HUD was there to hear it: tell is what has them say it again.
func _ask_commander(tell: StringName) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander != null and commander.has_method(tell):
		commander.call(tell)


func _set_lit(share: float) -> void:
	_lit = share
	_fill.size.x = _track.size.x * share
	_orb.position.x = _track.position.x + _track.size.x * share - _orb.size.x * 0.5
	_orb.visible = share > 0.0
