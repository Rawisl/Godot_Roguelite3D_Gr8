extends VBoxContainer
## The allies of the run, one portrait each, under the commander's avatar and outside its plate. Empty and out of sight
## in a run without allies.

const PORTRAIT := preload("res://ui/hud/parts/ally_portrait.tscn")


func _ready() -> void:
	hide()
	EventBus.ally_joined.connect(_on_joined)


func portrait(slot: int) -> AllyPortrait:
	return get_child(slot) as AllyPortrait if slot < get_child_count() else null


func _on_joined(slot: int, data: AllyData) -> void:
	if slot == 0:
		_clear()
	var face := PORTRAIT.instantiate() as AllyPortrait
	add_child(face)
	face.show_ally(slot, data)
	show()


func _clear() -> void:
	for face in get_children():
		remove_child(face)
		face.queue_free()
	hide()
