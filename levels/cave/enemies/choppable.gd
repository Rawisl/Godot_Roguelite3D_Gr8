extends Node3D
## Base of what an elite leaves on the field for the commander's sword to break: a rolling snowball, a frozen head,
## a pile of bones. Every swing towards it from close by is one cut, whether the blade meets anything else or not.

## Metres past its edge from which a swing still reaches it, and how far off the swing's way it may lie.
const SWING_REACH := 1.9
const SWING_HALF_ARC := PI * 0.4

var radius := 0.5
var cuts_left := 2
## Left by a unit that fights for the commander: the sword leaves it alone and it hurts the wild units.
var for_ally := false
## Whose sword cut it last.
var cut_by: Node3D
var _done := false


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	EventBus.commander_swing_struck.connect(_on_swing)


func _on_swing(_combo_step: int, direction: Vector3) -> void:
	# The copy on a player's machine is cut when the server says so.
	if not CoopMode.is_client():
		take_swing(get_tree().get_first_node_in_group(&"commander") as Node3D, direction)


## The sword of hero went that way. Returns whether it was a cut.
func take_swing(hero: Node3D, direction: Vector3) -> bool:
	if _done or for_ally or not _can_be_cut() or not _is_swung_at(hero, direction):
		return false
	cut(hero, direction)
	return true


func cut(hero: Node3D, _direction: Vector3) -> void:
	if _done:
		return
	cut_by = hero
	cuts_left -= 1
	if cuts_left <= 0:
		_done = true
		_on_broken()
	else:
		_on_cut()


func _is_swung_at(hero: Node3D, direction: Vector3) -> bool:
	if hero == null:
		return false
	var to := global_position - hero.global_position
	to.y = 0.0
	if to.length() <= radius + 0.3:
		return true
	return to.length() <= radius + SWING_REACH \
			and Vector3(direction.x, 0.0, direction.z).angle_to(to) <= SWING_HALF_ARC


## False while the sword does nothing to it. Override.
func _can_be_cut() -> bool:
	return true


## A cut that did not break it yet. Override.
func _on_cut() -> void:
	pass


## The last cut. Override; it is done by then.
func _on_broken() -> void:
	queue_free()
