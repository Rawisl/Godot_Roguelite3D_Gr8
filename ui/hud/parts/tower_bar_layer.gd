class_name TowerBarLayer
extends UnitBars
## A green HP bar over every standing tower, gone once the tower falls.

## Metres above the foot of the tower where the bar floats.
@export var head_height := 3.2


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	begin()
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower == null or camera == null or tower.health.hp <= 0 or not tower.is_visible_in_tree():
			continue
		var head := tower.global_position + Vector3.UP * head_height
		if not camera.is_position_behind(head):
			add(camera.unproject_position(head), float(tower.health.hp) / maxf(tower.health.max_hp, 1.0))
	finish()
