class_name ShadowHand
extends Node3D
## A hand of shadow that shoots out of the ground and sinks again. One that caught the commander holds on for a
## moment: a very strong, very short slow, which ends with the hand however it goes.

const RISE_TIME := 0.12
const SINK_TIME := 0.3
const STAY_TIME := 0.45
## Where the fingers bend, how far they close on whoever is held, and the game seconds that takes.
const KNUCKLE := Vector3(0.0, 1.22, 0.0)
const CLENCH_DEG := 75.0
const CLENCH_TIME := 0.14

## Colours of the smoke it goes in, null for none.
var look: DemonFxLook

var _age := 0.0
var _stay := STAY_TIME
## The status of whoever it holds, null for an empty hand.
var _held: StatusComponent
var _strength := 0.0
## Finger -> its place in the open hand.
var _fingers: Dictionary[Node3D, Transform3D] = {}
var _clench := 0.0
var _is_sinking := false


func _ready() -> void:
	for finger: Node3D in find_children("Finger*", "Node3D", true, false) + find_children("Nail*", "Node3D", true, false):
		_fingers[finger] = finger.transform
	_show()


## Holds the commander for so many game seconds.
func grip(status: StatusComponent, strength: float, seconds: float) -> void:
	if not status.apply(StatusComponent.SLOW, strength, seconds, seconds):
		return
	_held = status
	_strength = strength
	_stay = seconds


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_clench = move_toward(_clench, 1.0 if _held != null else 0.0, delta / CLENCH_TIME)
	if _age >= _stay:
		_let_go()
		_smoke()
	if _age >= _stay + SINK_TIME:
		queue_free()
		return
	_show()


func _exit_tree() -> void:
	_let_go()


## Another slow may have drawn the grip out meanwhile: it keeps the strongest strength.
func _let_go() -> void:
	if _held != null and _held.strength(StatusComponent.SLOW) >= _strength:
		_held.remove(StatusComponent.SLOW)
	_held = null


## Once, as it starts to sink.
func _smoke() -> void:
	if _is_sinking:
		return
	_is_sinking = true
	if look != null:
		DemonDust.puff_at(get_parent(), global_position + Vector3.UP * 0.6, look)


func _show() -> void:
	var up := _age / RISE_TIME if _age < _stay else 1.0 - (_age - _stay) / SINK_TIME
	scale = Vector3(1.0, clampf(up, 0.02, 1.0), 1.0)
	var bend := Basis(Vector3.RIGHT, deg_to_rad(CLENCH_DEG) * _clench)
	var curl := Transform3D(bend, KNUCKLE - bend * KNUCKLE)
	for finger in _fingers:
		finger.transform = curl * _fingers[finger]
