class_name ShadowHand
extends Node3D
## A hand of shadow that shoots out of the ground, opens, and sinks again. One that caught the commander closes on it and
## holds on for a moment: a very strong, very short slow, which ends with the hand however it goes.

const RISE_TIME := 0.12
const SINK_TIME := 0.3
const STAY_TIME := 0.45
## Metres its foot is under the ground before it comes and after it went.
const UNDER := 2.5
## Degrees a finger and its end are bent: as a fist on its way up, spread, and round whoever is held.
const FIST := Vector2(62.0, 70.0)
const SPREAD := Vector2(-16.0, 14.0)
const GRIP := Vector2(66.0, 58.0)
const OPEN_TIME := 0.16
const CLENCH_TIME := 0.12

## Colours of what it goes in, null for nothing.
var look: DemonFxLook

var _age := 0.0
var _stay := STAY_TIME
## The status of whoever it holds, null for an empty hand.
var _held: StatusComponent
var _strength := 0.0
## Closed on a co-op player.
var _grips := false
## Finger or its end -> its place in the open hand.
var _fingers: Dictionary[Node3D, Transform3D] = {}
var _tips: Dictionary[Node3D, Transform3D] = {}
var _clench := 0.0
var _is_sinking := false
var _model: Node3D


func _ready() -> void:
	_model = get_child(0) as Node3D
	for finger: Node3D in find_children("Finger*", "Node3D", true, false) + find_children("Thumb", "Node3D", true, false):
		_fingers[finger] = finger.transform
	for tip: Node3D in find_children("Tip*", "Node3D", true, false):
		_tips[tip] = tip.transform
	_show()


## Holds the commander for so many game seconds.
func grip(who: Node3D, strength: float, seconds: float) -> void:
	var status := who.get(&"status") as StatusComponent
	if status == null:
		# The stand-in of a co-op player: that player's machine slows its own commander.
		who.call(&"weigh_down", strength, 0.0, seconds)
		_stay = seconds
		_grips = true
		return
	if not status.apply(StatusComponent.SLOW, strength, seconds, seconds):
		return
	_held = status
	_strength = strength
	_stay = seconds


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_clench = move_toward(_clench, 1.0 if _held != null or _grips else 0.0, delta / CLENCH_TIME)
	if _age >= _stay:
		_let_go()
		_come_apart()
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
func _come_apart() -> void:
	if _is_sinking:
		return
	_is_sinking = true
	if look == null:
		return
	var spots: Array[Vector3] = []
	for i in 7:
		spots.append(global_position + Vector3(randf_range(-0.3, 0.3), 0.4 + 0.28 * i, randf_range(-0.2, 0.2)))
	UmbraScraps.scatter(get_parent(), spots, 1.8, 0.3, 0.3, 0.45)
	DemonDust.puff_at(get_parent(), global_position + Vector3.UP * 0.6, look)


func _show() -> void:
	var up := minf(_age / RISE_TIME, 1.0)
	if _age < _stay:
		# A little too high at first, as a thing is that was flung up.
		up += 0.12 * sin(PI * clampf((_age - RISE_TIME * 0.6) / 0.16, 0.0, 1.0))
	else:
		up = 1.0 - (_age - _stay) / SINK_TIME
	_model.position.y = -UNDER * (1.0 - up)
	var bent := FIST.lerp(SPREAD, smoothstep(0.0, 1.0, (_age - RISE_TIME * 0.5) / OPEN_TIME)).lerp(GRIP, smoothstep(0.0, 1.0, _clench))
	for finger in _fingers:
		var bend := bent.x * (0.55 if finger.name == &"Thumb" else 1.0)
		finger.transform = _fingers[finger] * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(bend)), Vector3.ZERO)
	for tip in _tips:
		tip.transform = _tips[tip] * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(bent.y)), Vector3.ZERO)
