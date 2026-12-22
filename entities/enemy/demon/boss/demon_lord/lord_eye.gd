class_name LordEye
extends Node3D
## The abyss eye over the Demon Lord: its lids part over the wind-up while the picture darkens round it. It must be
## looked away from by the time it is open.

const SHUT_SECONDS := 0.35

## The dark laid over the picture, under the HUD; its alpha is the darkest it gets.
@export var dark_color: Color = Color(0.03, 0.0, 0.06, 0.62)
## Height of the eye over the ground.
@export var height: float = 4.9

var _seconds := 0.0
var _age := 0.0
var _shutting := -1.0

@onready var _ball := $Ball as Node3D
@onready var _dark := $Dark/Screen as ColorRect


func open(seconds: float) -> void:
	_seconds = maxf(seconds, 0.05)
	_show(0.0)


func shut() -> void:
	_shutting = SHUT_SECONDS


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	if _shutting >= 0.0:
		_shutting -= delta
		_show(maxf(_shutting, 0.0) / SHUT_SECONDS)
		if _shutting <= 0.0:
			queue_free()
		return
	_age += delta
	_show(clampf(_age / _seconds, 0.0, 1.0))


func _show(share: float) -> void:
	_ball.position.y = height
	_ball.scale = Vector3(1.0, maxf(share, 0.06), 1.0) * lerpf(0.7, 1.25, share)
	_dark.color = Color(dark_color, dark_color.a * share)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_ball.global_rotation.y = atan2(camera.global_basis.z.x, camera.global_basis.z.z)
