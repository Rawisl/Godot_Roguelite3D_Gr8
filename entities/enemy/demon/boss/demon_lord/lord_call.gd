class_name LordCall
extends RefCounted
## The demons the Demon Lord calls to its side, on a clock of its own whatever else it does: portals open round it, and a
## while later one comes out of each. They count for the wave and pay nothing (DemonRules.raise_unit). While it lies as if
## dead, bursts out of its armour or is gone into the dark it calls nobody, and the clock stands. Portals that shut
## before anyone came out open anew with their whole warning.

const UNIT := "res://entities/enemy/demon/%s.tscn"
const PORTAL_SIZE := Vector2(2.2, 2.8)
const PORTAL_LIFT := 1.4

var lord: DemonLord
## Game seconds until the next of them come.
var left := INF
var _spots: Array[Vector3] = []
var _portals: Array[AbyssPortal] = []
var _called: Array[Enemy] = []


func _init(boss: DemonLord) -> void:
	lord = boss


## Those it called that still live.
func alive() -> int:
	_called = _called.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and not (unit as Enemy).is_dead)
	return _called.size()


func tick(delta: float) -> void:
	var numbers := lord.own()
	if left == INF:
		left = numbers.call_every
	if not _can_call():
		if not _spots.is_empty():
			left = numbers.call_warning
		_shut()
		return
	left -= delta
	if _spots.is_empty():
		if left > numbers.call_warning:
			return
		if alive() + numbers.call_count > numbers.call_most:
			# Enough of them are up: it asks again as soon as there is room.
			left = numbers.call_warning
			return
		_open()
	elif left <= 0.0:
		_send()
		left = numbers.call_every


func _can_call() -> bool:
	return not lord.is_dead and not lord.is_ally and not lord.spawn_grace and not lord.is_down() and not lord.is_rising() \
			and not lord.is_gone() and lord.current_phase != Enums.BossPhase.TRANSITION


func _open() -> void:
	var numbers := lord.own()
	var turn := randf() * TAU
	for i in numbers.call_count:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / numbers.call_count)
		var spot := lord.floor_spot(lord.feet() + way * numbers.call_reach)
		_spots.append(spot)
		_portals.append(AbyssPortal.tear(lord.get_parent(), spot + Vector3.UP * PORTAL_LIFT, atan2(way.x, way.z), PORTAL_SIZE,
				lord.look_of_fx(), numbers.call_warning * 0.6))
	EventBus.sfx_requested.emit(&"fire_burst", lord.global_position, -1)


## No two of a group are of one kind.
func _send() -> void:
	var kinds := lord.own().call_kinds.duplicate()
	kinds.shuffle()
	for i in _spots.size():
		var unit := lord.raise(load(UNIT % kinds[i % kinds.size()]) as PackedScene, _spots[i])
		if unit != null:
			_called.append(unit)
	for portal: Variant in _portals:
		if is_instance_valid(portal):
			(portal as AbyssPortal).pulse()
	_shut()


func _shut() -> void:
	for portal: Variant in _portals:
		if is_instance_valid(portal):
			(portal as AbyssPortal).shut()
	_portals.clear()
	_spots.clear()
