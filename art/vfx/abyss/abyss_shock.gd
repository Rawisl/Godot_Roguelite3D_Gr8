class_name AbyssShock
extends MeshInstance3D
## A low wave of force that runs out over the ground from a blow and thins as it goes. A ring in the round, not a decal.

const LOOK := preload("res://art/materials/abyss_shock.tres")

var _reach := 3.0
var _height := 0.6
var _seconds := 0.35
var _age := 0.0


static func roll(parent: Node, at: Vector3, reach: float, look: DemonFxLook, height: float = 0.6, seconds: float = 0.35) -> AbyssShock:
	var shock := AbyssPool.take(parent, AbyssShock) as AbyssShock
	shock.name = "Shock"
	shock.mesh = AbyssShapes.shock()
	shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shock.material_override == null:
		shock.material_override = LOOK
	shock.global_position = at
	shock._reach = reach
	shock._height = height
	shock._seconds = maxf(seconds, 0.05)
	shock._age = 0.0
	look.paint(shock)
	shock._show()
	return shock


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var share := _age / _seconds
	var out := lerpf(0.15, 1.0, 1.0 - (1.0 - share) * (1.0 - share)) * _reach
	scale = Vector3(out, _height * (1.0 - share * 0.6), out)
	ShaderParams.set_param(self, &"share", share)
