class_name LordSun
extends MeshInstance3D
## The black sun that stands over the Demon Lord for the whole of its rite. Its corona is red before the ground near the
## lord burns and violet before the ground far off does. Only a picture.

const LOOK := preload("res://art/materials/demon_lord_sun.tres")
const WIDTH := 7.0
const HEIGHT := 8.0
const RISE_TIME := 1.1
const COOL_TIME := 0.5

var _clock := 0.0
var _risen := 0.0
var _power := 0.0
var _burn_for := 0.0
var _burn_left := 0.0
var _sets := false


func _init() -> void:
	name = "Sun"
	var square := QuadMesh.new()
	square.size = Vector2.ONE * WIDTH
	mesh = square
	material_override = LOOK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# It turns to the lens in its shader.
	extra_cull_margin = WIDTH
	position.y = HEIGHT
	add_to_group(DarkVeil.SHOWN_GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)


## It gathers for so many seconds and flares at the end of them.
func burn(is_outer: bool, seconds: float) -> void:
	_burn_for = maxf(seconds, 0.05)
	_burn_left = _burn_for
	ShaderParams.set_param(self, &"kind", 1.0 if is_outer else 0.0)


func calm() -> void:
	_burn_left = 0.0


## Goes down and is gone.
func set_down() -> void:
	_sets = true


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	_risen = move_toward(_risen, 0.0 if _sets else 1.0, delta / RISE_TIME)
	if _sets and _risen <= 0.0:
		queue_free()
		return
	if _burn_left > 0.0:
		_burn_left -= delta
		_power = maxf(_power, 0.35 + 0.65 * (1.0 - maxf(_burn_left, 0.0) / _burn_for))
	else:
		_power = move_toward(_power, 0.0, delta / COOL_TIME)
	ShaderParams.set_param(self, &"clock", _clock)
	ShaderParams.set_param(self, &"power", _power)
	ShaderParams.set_param(self, &"risen", _risen)
