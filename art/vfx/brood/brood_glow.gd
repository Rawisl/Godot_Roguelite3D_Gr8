class_name BroodGlow
extends MeshInstance3D
## Light in the air round what burns: a soft round of it that faces the camera. flash() swells and goes, hang() stays on a
## part until it is let go. While flashing is reduced a flash is dim. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/brood_queen_glow.tres")
const CALM := 0.35
const FADE_TIME := 0.25

## How bright a hanging one is.
var strength := 1.0

var _seconds := 0.3
var _age := 0.0
var _peak := 1.0
var _size := 1.0
var _stays := false
var _going := -1.0

static var _quad: QuadMesh


## metres across at its widest, gone in seconds.
static func flash(parent: Node, at: Vector3, metres: float, look: DemonFxLook, seconds: float = 0.3, peak: float = 1.0) -> void:
	CoopMode.echo(&"brood_glow", &"flash", [parent, at, metres, look, seconds, peak])
	var glow := AbyssPool.take(parent, BroodGlow) as BroodGlow
	glow._dress(look, metres)
	glow.global_position = at
	glow._stays = false
	glow._seconds = maxf(seconds, 0.05)
	glow._peak = peak * (CALM if GameState.get_setting(&"reduce_flash", false) == true else 1.0)
	glow._age = 0.0
	glow._show()


static func hang(part: Node3D, metres: float, look: DemonFxLook, power: float = 1.0) -> BroodGlow:
	var glow := BroodGlow.new()
	part.add_child(glow)
	glow._dress(look, metres)
	glow._stays = true
	glow.strength = power
	glow._show()
	return glow


func let_go() -> void:
	if _going < 0.0:
		_going = 0.0


func _dress(look: DemonFxLook, metres: float) -> void:
	name = "Glow"
	if _quad == null:
		_quad = QuadMesh.new()
	mesh = _quad
	_size = metres
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if material_override == null:
		material_override = LOOK
	if not is_in_group(HitReactionManager.NO_FLASH_GROUP):
		add_to_group(HitReactionManager.NO_FLASH_GROUP)
	extra_cull_margin = metres
	look.paint(self)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _going >= 0.0:
		_going += delta
		if _going >= FADE_TIME:
			queue_free()
			return
	if not _stays and _age >= _seconds:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var share := _age / _seconds
	var power := strength * (0.9 + 0.1 * sin(_age * 9.0) * sin(_age * 5.3)) * (1.0 - maxf(_going, 0.0) / FADE_TIME)
	var size := _size
	if not _stays:
		power = _peak * minf(share / 0.12, 1.0) * pow(1.0 - share, 1.6)
		size *= 0.7 + 0.45 * sqrt(share)
	scale = Vector3.ONE * maxf(size, 0.01)
	ShaderParams.set_param(self, &"power", power)
	ShaderParams.set_param(self, &"clock", _age)
