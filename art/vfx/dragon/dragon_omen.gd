class_name DragonOmen
extends MeshInstance3D
## The red sign under something that is on its way down: marks that turn round a rim, faster the nearer it is, and with
## cracks for the dragon itself. A telegraph: it is never left out. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_omen.tres")
const LIFT := 0.09
## Rounds a second the marks turn at first and at the end.
const PACE := Vector2(0.12, 1.4)

var _seconds := 1.0
var _age := 0.0
var _turned := 0.0


static func warn(parent: Node, at: Vector3, radius: float, seconds: float, cracks: bool = false) -> DragonOmen:
	CoopMode.echo(&"dragon_omen", &"warn", [parent, at, radius, seconds, cracks])
	var omen := DragonOmen.new()
	omen.name = "Omen"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	omen.mesh = plane
	omen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	omen.material_override = LOOK
	omen._seconds = maxf(seconds, 0.05)
	omen.add_to_group(DarkVeil.SHOWN_GROUP)
	parent.add_child(omen)
	omen.global_position = at + Vector3.UP * LIFT
	ShaderParams.set_param(omen, &"radius", radius)
	ShaderParams.set_param(omen, &"cracks", 1.0 if cracks else 0.0)
	omen._show()
	CoopMode.track(omen)
	return omen


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _age >= _seconds:
		queue_free()
		return
	var share := _age / _seconds
	_turned += lerpf(PACE.x, PACE.y, share * share) * delta
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"share", _age / _seconds)
	ShaderParams.set_param(self, &"turned", _turned)
