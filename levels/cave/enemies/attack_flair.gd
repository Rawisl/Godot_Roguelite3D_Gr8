extends Node
## Weight for a cave unit's basic attack, read off Enemy's own wind-up so it lands with the damage:
## the body rears back, drives into the blow, and an arc, a pair of fangs or a splash is drawn as it
## lands. It also blends the clips, and stands the unit at ease between swings in place of freezing
## on the swing's last frame.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const BLEND := 0.16
const IDLE := &"general/Idle_A"

## arc, bite, splat or none.
@export var style: StringName = &"arc"
@export var color := Color(0.9, 0.97, 1.0)
@export var reach := 1.9
@export var height := 1.0
@export var sweep := 150.0
@export var tilt := 0.35
## How far the body rears and lunges; 0 keeps it still.
@export var weight := 1.0

var _struck := false
var _blended := false
var _tween: Tween

@onready var _unit := get_parent() as Enemy


func _physics_process(delta: float) -> void:
	if not _blended and _unit.anim_player != null:
		_unit.anim_player.playback_default_blend_time = BLEND
		_blended = true
	var model := _unit.get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	# A skill poses the body itself.
	var skill: Variant = _unit.get(&"skill")
	if skill != null and skill != &"":
		_struck = false
		return
	var swinging := not _unit.is_dead and _unit.current_state == Enums.EnemyState.ATTACK
	if swinging and _unit.is_attacking_active:
		if not _struck:
			_struck = true
			_strike(model)
		elif _unit.anim_player != null and not _unit.anim_player.is_playing():
			_unit.play_anim(IDLE)
		return
	_struck = false
	if swinging and _unit.attack_windup_timer > 0.0:
		var done := smoothstep(0.0, 1.0, _unit.attack_windup_timer / maxf(_unit._get_attack_windup(), 0.05))
		model.rotation.x = -0.22 * weight * done
		model.position.z = -0.22 * weight * done
	elif _tween == null or not _tween.is_running():
		var back := minf(delta * 12.0, 1.0)
		model.rotation.x = lerpf(model.rotation.x, 0.0, back)
		model.position.z = lerpf(model.position.z, 0.0, back)


func _strike(model: Node3D) -> void:
	if weight > 0.0:
		_tween = model.create_tween()
		_tween.tween_property(model, "rotation:x", 0.3 * weight, 0.07)
		_tween.parallel().tween_property(model, "position:z", 0.45 * weight, 0.07)
		_tween.tween_interval(0.08)
		_tween.tween_property(model, "rotation:x", 0.0, 0.25).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_property(model, "position:z", 0.0, 0.25)
	var holder := _unit.get_parent()
	var yaw := _unit.rotation.y
	var front := Vector3(sin(yaw), 0.0, cos(yaw))
	var at := _unit.global_position + Vector3.UP * height
	match style:
		&"arc":
			Fx.arc(holder, at + front * 0.2, yaw, reach, color, sweep, tilt)
		&"bite":
			Fx.bite(holder, at + front * reach * 0.6, yaw, reach * 0.55, color)
		&"splat":
			var floor_at := _unit.global_position + front * reach * 0.6
			Fx.ring(holder, floor_at, reach * 0.8, color, 0.3, 0.45)
			Fx.cloud(holder, floor_at + Vector3.UP * 0.2, reach * 0.5, 8, reach * 0.35, color)
