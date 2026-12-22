class_name ShadowHand
extends Node3D
## A hand of shadow that shoots out of the ground and sinks again. One that caught the commander holds on for a
## moment: a very strong, very short slow, which ends with the hand however it goes.

const RISE_TIME := 0.12
const SINK_TIME := 0.3
const STAY_TIME := 0.45

var _age := 0.0
var _stay := STAY_TIME
## The status of whoever it holds, null for an empty hand.
var _held: StatusComponent
var _strength := 0.0


func _ready() -> void:
	_show()


## Holds the commander for so many game seconds.
func grip(status: StatusComponent, strength: float, seconds: float) -> void:
	if not status.apply(StatusComponent.SLOW, strength, seconds, seconds):
		return
	_held = status
	_strength = strength
	_stay = seconds


func _physics_process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _stay:
		_let_go()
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


func _show() -> void:
	var up := _age / RISE_TIME if _age < _stay else 1.0 - (_age - _stay) / SINK_TIME
	scale = Vector3(1.0, clampf(up, 0.02, 1.0), 1.0)
