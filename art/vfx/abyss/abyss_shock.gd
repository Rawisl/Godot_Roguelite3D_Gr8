class_name AbyssShock
extends MeshInstance3D
## A low wave of force that runs out over the ground from a blow and thins as it goes. A ring in the round, not a decal.

const LOOK := preload("res://art/materials/abyss_shock.tres")
const SOFT := preload("res://art/materials/abyss_soft_shock.tres")
## Metres between two puffs of the dust a soft one drives before it, and the most of them.
const DUST_GAP := 1.5
const MOST_DUST := 18

var _reach := 3.0
var _height := 0.6
var _seconds := 0.35
var _age := 0.0


static func roll(parent: Node, at: Vector3, reach: float, look: DemonFxLook, height: float = 0.6, seconds: float = 0.35) -> AbyssShock:
	CoopMode.echo(&"abyss_shock", &"roll", [parent, at, reach, look, height, seconds])
	var shock := AbyssPool.take(parent, AbyssShock, look.soft) as AbyssShock
	shock.name = "Shock"
	shock.mesh = AbyssShapes.shock()
	shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shock.material_override == null:
		shock.material_override = SOFT if look.soft else LOOK
	shock.global_position = at
	shock._reach = reach
	shock._height = height
	shock._seconds = maxf(seconds, 0.05)
	shock._age = 0.0
	look.paint(shock)
	shock._show()
	if look.soft:
		ShaderParams.set_param(shock, &"dust_color", look.ink.lerp(look.dust, 0.6))
		_drive_dust(parent, at, reach, look, shock._seconds)
	return shock


## Smoke that rolls out over the ground as fast as the wave does.
static func _drive_dust(parent: Node, at: Vector3, reach: float, look: DemonFxLook, seconds: float) -> void:
	var count := clampi(roundi(TAU * reach * 0.6 / DUST_GAP), 6, MOST_DUST)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in count:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + randf() * 0.6) / count)
		points.append(at + out * reach * 0.3 + Vector3.UP * 0.25)
		ways.append((out + Vector3.UP * 0.12).normalized())
	AbyssSparks.throw_from(parent, AbyssSparks.Kind.SMOKE, points, ways, count, look, reach * 1.1 / maxf(seconds, 0.2), 10.0)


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
