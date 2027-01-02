class_name DragonHaze
extends MeshInstance3D
## The air bent for a moment: a ring of it running out from a roar or a bite, or heat before an open mouth. It redraws the
## picture behind it, so it is left out at the lowest particle limit and there is never more than a few. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_haze.tres")
## Below this particle limit there is none.
const LEAST_LIMIT := 1000

var _seconds := 0.4
var _age := 0.0


static func ring(parent: Node, at: Vector3, width: float, seconds: float = 0.4, bend: float = 0.02) -> void:
	CoopMode.echo(&"dragon_haze", &"ring", [parent, at, width, seconds, bend])
	_make(parent, at, width, seconds, bend, 0.0)


static func heat(part: Node3D, width: float, seconds: float, bend: float = 0.012) -> void:
	CoopMode.echo(&"dragon_haze", &"heat", [part, width, seconds, bend])
	_make(part, part.global_position, width, seconds, bend, 1.0)


static func _make(parent: Node, at: Vector3, width: float, seconds: float, bend: float, hot: float) -> void:
	if ParticleBudget.limit < LEAST_LIMIT:
		return
	var haze := DragonHaze.new()
	haze.name = "Haze"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	haze.mesh = quad
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.material_override = LOOK
	haze.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	haze._seconds = maxf(seconds, 0.05)
	parent.add_child(haze)
	haze.global_position = at
	ShaderParams.set_param(haze, &"bend", bend)
	ShaderParams.set_param(haze, &"heat", hot)
	haze._show()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"share", _age / _seconds)
	ShaderParams.set_param(self, &"clock", _age)
