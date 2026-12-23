class_name LordEye
extends Node3D
## The abyss eye over the Demon Lord: its lids part over the wind-up while the picture darkens round it. It must be
## looked away from by the time it is open.

const SHUT_SECONDS := 0.35
const LordSeal := preload("res://entities/enemy/demon/boss/demon_lord/lord_seal.gd")
const ParryRipple := preload("res://entities/enemy/demon/boss/abyss_duelist/parry_ripple.gd")

## The dark laid over the picture, under the HUD; its alpha is the darkest it gets.
@export var dark_color: Color = Color(0.03, 0.0, 0.06, 0.62)
## Height of the eye over the ground.
@export var height: float = 4.9
## Metres across the rings that turn round it, and their colours.
@export var rings_width: float = 5.4
@export var fx_look: DemonFxLook = preload("res://art/vfx/demon/looks/lord.tres")

var _seconds := 0.0
var _age := 0.0
var _shutting := -1.0
var _rings: LordSeal

@onready var _ball := $Ball as Node3D
@onready var _dark := %Screen as ColorRect


func open(seconds: float) -> void:
	_seconds = maxf(seconds, 0.05)
	_rings = LordSeal.new()
	add_child(_rings)
	_rings.position.y = height
	_rings.open(fx_look, rings_width, _seconds + 1.0)
	_show(0.0)


func shut() -> void:
	_shutting = SHUT_SECONDS
	if is_instance_valid(_rings):
		_rings.close()
	var ring := ParryRipple.new()
	get_parent().add_child(ring)
	ring.play(global_position + Vector3.UP * height, fx_look, rings_width)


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
	(_dark.material as ShaderMaterial).set_shader_parameter(&"share", share)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_ball.global_rotation.y = atan2(camera.global_basis.z.x, camera.global_basis.z.z)
		if is_instance_valid(_rings):
			_rings.stand(_ball.global_rotation.y)
