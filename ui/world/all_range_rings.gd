class_name AllRangeRings
extends Node
## While the show_ranges action is held (Shift by default), every standing tower shows its range
## ring at once, with its dead zone when it has one; letting go hides them. One RangeRing per tower,
## kept in a pool and reused, so holding the key does not create nodes every frame. Destroyed towers
## (HP 0) show nothing. Runs while paused too, so the ranges can be checked on a paused battle.

const ACTION := &"show_ranges"

## Palette `all_range_ring`: lighter than the selected or hovered tower's ring, since many overlap.
@export var ring_color: Color = Color(1, 1, 1, 0.45)

var _rings: Array[RangeRing] = []
var _showing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if InputMap.has_action(ACTION) and Input.is_action_pressed(ACTION):
		show_all()
	elif _showing:
		hide_all()


## Rings currently on screen, for tests.
func shown_count() -> int:
	return _rings.filter(func(ring: RangeRing) -> bool: return ring.visible).size()


## Puts a ring on every standing tower and hides the rings left over.
func show_all() -> void:
	_showing = true
	var used := 0
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower == null or tower.is_queued_for_deletion() or tower.data == null or tower.health == null:
			continue
		if tower.health.hp <= 0:
			continue
		var attack_range := tower.data.levels[tower.level - 1].attack_range
		if attack_range <= 0.0:
			continue
		_ring(used).show_at(tower.global_position, attack_range, false, null, tower.data.min_range)
		used += 1
	for i in range(used, _rings.size()):
		_rings[i].hide_ring()


func hide_all() -> void:
	_showing = false
	for ring in _rings:
		ring.hide_ring()


## The pool's ring at index, made when the pool is not that big yet.
func _ring(index: int) -> RangeRing:
	while _rings.size() <= index:
		var ring := RangeRing.new()
		ring.color = ring_color
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_rings.append(ring)
	return _rings[index]
