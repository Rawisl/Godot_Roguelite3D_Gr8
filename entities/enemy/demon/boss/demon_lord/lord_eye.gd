class_name LordEye
extends Node3D
## The abyss eye before the Demon Lord's breast: space tears open, a huge eye comes into the tear and its lids part over
## the wind-up while the picture darkens round it. It must be looked away from by the time it is open: whoever met its
## look sees the world drawn into it; with nobody caught it shuts and breaks.

const SHUT_SECONDS := 0.35
const WARP_SECONDS := 0.55
const LordSeal := preload("res://entities/enemy/demon/boss/demon_lord/lord_seal.gd")
const ParryRipple := preload("res://entities/enemy/demon/boss/abyss_duelist/parry_ripple.gd")
const WARP := preload("res://art/materials/demon_lord_warp.tres")
## Tilt of each ring of signs against the eye, in degrees, and its width against the widest.
const RINGS: Array[Vector3] = [Vector3(0, 0, 1.0), Vector3(62, 18, 0.95), Vector3(-58, -30, 0.88)]
## Share of the wind-up the tear is open by, before the lids part.
const TORN_BY := 0.35

## The dark laid over the picture, under the HUD; its alpha is the darkest it gets.
@export var dark_color: Color = Color(0.03, 0.0, 0.06, 0.62)
## Height of the eye over the ground.
@export var height: float = 4.6
## Metres it hangs before the lord, and is drawn toward whoever looks on so that no wing or horn covers it.
@export var ahead: float = 1.8
@export var toward_camera: float = 3.0
## Metres across the rings that turn round it, and their colours.
@export var rings_width: float = 7.4
@export var fx_look: DemonFxLook = preload("res://art/vfx/demon/looks/lord.tres")
@export var ring_look: DemonFxLook = preload("res://art/vfx/demon/looks/lord_magic.tres")
## Metres up and across: a tear lying on its side.
@export var tear_size: Vector2 = Vector2(4.4, 6.0)
@export var ball_size: float = 1.55

var _seconds := 0.0
var _age := 0.0
var _shutting := -1.0
var _rings: Array[LordSeal] = []
var _tear: AbyssPortal
var _warp: ColorRect
var _warp_left := 0.0

@onready var _ball := $Ball as Node3D
@onready var _dark := %Screen as ColorRect


func open(seconds: float) -> void:
	_seconds = maxf(seconds, 0.05)
	for ring in RINGS:
		var seal := LordSeal.new()
		add_child(seal)
		seal.position.y = height
		seal.open(ring_look, rings_width * ring.z, _seconds + 1.0)
		_rings.append(seal)
	_tear = AbyssPortal.tear(self, global_position + Vector3.UP * height, 0.0, tear_size, ring_look, _seconds * TORN_BY)
	AbyssSparks.gather(get_parent(), global_position + Vector3.UP * height, 3.4, _seconds * 0.7, 26, ring_look)
	_show(0.0)


## caught tells whether it met a look.
func shut(caught: bool = false) -> void:
	_shutting = WARP_SECONDS if caught else SHUT_SECONDS
	for seal in _rings:
		if is_instance_valid(seal):
			seal.close()
	var middle := global_position + Vector3.UP * height
	var ring := ParryRipple.new()
	get_parent().add_child(ring)
	ring.play(middle, fx_look, rings_width * (1.6 if caught else 0.8))
	if caught:
		AbyssFlash.light(get_parent(), middle, fx_look, 16.0, 7.0, 0.5)
		_bend_picture()
		return
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, middle, Vector3.UP, 26, ring_look, 8.0, 85.0, 1.2)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, middle, Vector3.UP, 8, ring_look, 2.0, 80.0, 1.0)


## The picture is drawn in round the eye for a moment. Left out while flashing is reduced.
func _bend_picture() -> void:
	if GameState.get_setting(&"reduce_flash", false) == true:
		return
	_warp = ColorRect.new()
	_warp.name = "Warp"
	_warp.material = WARP.duplicate()
	_warp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.get_parent().add_child(_warp)
	_warp_left = WARP_SECONDS


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _shutting >= 0.0:
		_shutting -= delta
		_warp_left -= delta
		# Caught, it clenches at once and holds.
		_show(maxf(_shutting, 0.0) / SHUT_SECONDS if _warp == null else 0.18 * maxf(_warp_left, 0.0) / WARP_SECONDS)
		if _shutting <= 0.0:
			queue_free()
		return
	_show(clampf(_age / _seconds, 0.0, 1.0))


func _show(share: float) -> void:
	# Its lids stay together until the tear is open, and it looks round before it looks.
	var lids := smoothstep(TORN_BY, 0.92, share) if _shutting < 0.0 else share
	_ball.visible = lids > 0.0
	_ball.scale = Vector3(1.0, maxf(lids, 0.06), 1.0) * lerpf(0.8, 1.15, share) * ball_size
	_dark.color = Color(dark_color, dark_color.a * share)
	(_dark.material as ShaderMaterial).set_shader_parameter(&"share", share)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var middle := global_position + Vector3.UP * height + camera.global_basis.z * toward_camera
	_ball.global_position = middle
	for ring in _rings:
		if is_instance_valid(ring):
			ring.global_position = middle - camera.global_basis.z * 0.3
	var yaw := atan2(camera.global_basis.z.x, camera.global_basis.z.z)
	_ball.global_rotation.y = yaw + sin(_age * 3.4) * 0.5 * (1.0 - smoothstep(0.7, 0.95, share))
	if is_instance_valid(_tear):
		_tear.global_position = middle - camera.global_basis.z * 0.6
		_tear.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5)
		_tear.scale = Vector3(1.0 if _shutting < 0.0 else maxf(share, 0.05), 1.0, 1.0)
	for i in _rings.size():
		if is_instance_valid(_rings[i]):
			_rings[i].global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5 + deg_to_rad(RINGS[i].x + sin(_age * 0.9 + i) * 8.0)) \
					* Basis(Vector3.BACK, deg_to_rad(RINGS[i].y))
	if _warp != null:
		var glass := _warp.material as ShaderMaterial
		glass.set_shader_parameter(&"power", maxf(_warp_left, 0.0) / WARP_SECONDS)
		glass.set_shader_parameter(&"middle", camera.unproject_position(_ball.global_position) / get_viewport().get_visible_rect().size)
