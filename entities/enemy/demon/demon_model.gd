class_name DemonModel
extends Node3D
## Moves a demon made of loose parts, with no clips of its own: a bob and swinging limbs while it walks, a raised arm
## that comes down with the blow, arms up while it channels, leaning back and then forward for the blow of its kind.
## Reads the unit it hangs under and changes nothing on it.
## Looks for children named Body, Head, ArmL, ArmR, LegL and LegR (each optional; the limbs may sit under Body), each
## with its origin at its joint.

@export var stride: float = 2.4
@export var bob: float = 0.07
@export var sway_deg: float = 5.0
@export var arm_swing_deg: float = 28.0
@export var arm_raise_deg: float = 140.0
## 0 for a demon that floats: its legs hang.
@export var leg_swing_deg: float = 26.0
## How far the body leans back over the wind-up of its special blow; it comes forward as far as the blow lands.
@export var blow_lean_deg: float = 16.0
## Metres the whole model floats, and how much that drifts up and down.
@export var hover: float = 0.0
@export var hover_drift: float = 0.0

var _unit: DemonEnemy
var _body: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _rest: Dictionary[Node3D, Transform3D] = {}
var _phase := 0.0
var _clock := 0.0
## 0 arms down to 1 fully raised.
var _raise := 0.0
## -1 leaning right back to 1 thrown forward.
var _lean := 0.0
var _was_blowing := false


func _ready() -> void:
	_unit = _find_unit()
	_body = find_child("Body") as Node3D
	_head = find_child("Head") as Node3D
	_arms = _find_limbs(["ArmL", "ArmR"])
	_legs = _find_limbs(["LegL", "LegR"])
	for part: Node3D in [_body, _head] + _arms + _legs:
		if part != null:
			_rest[part] = part.transform
	_clock = randf() * TAU


func _find_limbs(names: Array[String]) -> Array[Node3D]:
	var limbs: Array[Node3D] = []
	for limb_name in names:
		var limb := find_child(limb_name) as Node3D
		if limb != null:
			limbs.append(limb)
	return limbs


func _find_unit() -> DemonEnemy:
	var node := get_parent()
	while node != null and not node is DemonEnemy:
		node = node.get_parent()
	return node as DemonEnemy


func _process(delta: float) -> void:
	if _body == null or (_unit != null and (_unit.is_dead or _unit.in_dark or _unit.frozen_timer > 0.0)):
		return
	_clock += delta
	var speed := Vector2(_unit.velocity.x, _unit.velocity.z).length() if _unit != null else 0.0
	_phase += speed * stride * delta
	var walk := clampf(speed / 2.0, 0.0, 1.0)
	_raise = move_toward(_raise, _wanted_raise(), delta * 7.0)
	_update_lean(delta)
	var rest := _rest[_body]
	var float_height := hover + sin(_clock * 2.0) * hover_drift
	_body.position = rest.origin + Vector3.UP * (absf(cos(_phase)) * bob * walk + float_height)
	_body.rotation.z = deg_to_rad(sway_deg) * sin(_phase) * walk
	_body.rotation.x = rest.basis.get_euler().x + deg_to_rad(blow_lean_deg) * _lean
	for i in _arms.size():
		var side := 1.0 if i == 0 else -1.0
		var swing := deg_to_rad(arm_swing_deg) * sin(_phase) * walk * side
		_arms[i].transform = _rest[_arms[i]]
		_arms[i].rotate_x(swing - deg_to_rad(arm_raise_deg) * _raise)
	for i in _legs.size():
		# Each leg goes against the arm of its side.
		var step := deg_to_rad(leg_swing_deg) * sin(_phase) * walk * (-1.0 if i == 0 else 1.0)
		_legs[i].transform = _rest[_legs[i]]
		_legs[i].position.y += float_height
		_legs[i].rotate_x(step)
	if _head != null:
		_head.rotation.y = _rest[_head].basis.get_euler().y + sin(_clock * 1.3) * 0.12


func _update_lean(delta: float) -> void:
	if _unit == null:
		return
	var blowing := _unit.is_blowing()
	if blowing:
		_lean = -_unit.blow_share()
	elif _was_blowing:
		_lean = 1.0
	else:
		_lean = move_toward(_lean, 0.0, delta * 3.0)
	_was_blowing = blowing


func _wanted_raise() -> float:
	if _unit == null:
		return 0.0
	if _unit.is_blowing():
		return _unit.blow_share()
	if _unit.is_casting():
		return 0.9 + sin(_clock * 18.0) * 0.06
	if _unit.current_state != Enums.EnemyState.ATTACK or _unit.is_attacking_active:
		return 0.0
	return clampf(_unit.attack_windup_timer / maxf(_unit._get_attack_windup(), 0.05), 0.0, 1.0)
