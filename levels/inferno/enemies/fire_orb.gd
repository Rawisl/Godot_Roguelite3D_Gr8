extends Node3D
## A ball of fire crossing to a target in an arc; says when it gets there.

signal arrived

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")

var from := Vector3.ZERO
var target: Node3D
var seconds := 0.6
var arc := 2.0
var color := Color(1.0, 0.42, 0.08)
var size := 0.55

var _time := 0.0
var _ball: Node3D
var _to := Vector3.ZERO


func _ready() -> void:
	_ball = Fx.orb(self, from, size, color)
	_to = from


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_time += delta
	if is_instance_valid(target):
		_to = target.global_position + Vector3.UP * 1.1
	var u := minf(_time / seconds, 1.0)
	_ball.global_position = from.lerp(_to, u) + Vector3.UP * arc * 4.0 * u * (1.0 - u)
	if u >= 1.0:
		Fx.flash(get_parent(), _to, color, size * 3.0)
		if is_instance_valid(target) and target.get(&"is_dead") != true:
			arrived.emit()
		queue_free()
