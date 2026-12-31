class_name DragonPortal
extends MeshInstance3D
## A gate in the air that the Black Dragon's fire comes out of. It opens, hangs where it is put, flares up as something
## comes through and shuts again.

const LOOK := preload("res://art/materials/dragon_portal.tres")
const OPEN_TIME := 0.28
const SHUT_TIME := 0.25

var _seconds := 2.0
var _age := 0.0
var _heat := 0.0
var _look: DemonFxLook


## It faces toward a point, for so many seconds. width is in metres.
static func open(parent: Node, at: Vector3, toward: Vector3, width: float, look: DemonFxLook, seconds: float) -> DragonPortal:
	CoopMode.echo(&"dragon_portal", &"open", [parent, at, toward, width, look, seconds])
	var portal := DragonPortal.new()
	portal.name = "Portal"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	portal.mesh = quad
	portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	portal.material_override = LOOK
	portal._seconds = maxf(seconds, OPEN_TIME + SHUT_TIME)
	portal._look = look
	parent.add_child(portal)
	portal.hang(at, toward)
	look.paint(portal)
	portal._show()
	CoopMode.track(portal)
	return portal


func hang(at: Vector3, toward: Vector3) -> void:
	CoopMode.refine(self, &"hang", [at, toward])
	global_position = at
	if at.distance_squared_to(toward) > 0.01:
		look_at(toward, Vector3.UP if absf((toward - at).normalized().y) < 0.98 else Vector3.RIGHT)


## Something comes out of it.
func flare() -> void:
	CoopMode.refine(self, &"flare", [])
	_heat = 1.0
	var out := -global_basis.z
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, global_position, out, 6, _look, 11.0, 34.0, 0.4)
	DragonSmoke.puff(get_parent(), global_position, out, 2, _look, 3.0, 0.4, 0.8)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_heat = move_toward(_heat, 0.0, delta * 2.6)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _show() -> void:
	var share := smoothstep(0.0, OPEN_TIME, _age) * (1.0 - smoothstep(_seconds - SHUT_TIME, _seconds, _age))
	ShaderParams.set_param(self, &"open", maxf(share * (1.0 + 0.1 * _heat), 0.01))
	ShaderParams.set_param(self, &"heat", _heat)
	ShaderParams.set_param(self, &"clock", _age)
