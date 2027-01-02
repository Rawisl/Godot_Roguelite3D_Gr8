class_name UmbraThread
extends MeshInstance3D
## Torn threads of light between two places that are about to be one another's: they draw tight,
## then run together into their middle. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/umbra_thread.tres")

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _width := 0.5
var _hold := 0.3
var _shut := 0.12
var _age := 0.0


## Holds for hold seconds, then closes in shut.
static func tie(parent: Node, from: Vector3, to: Vector3, look: DemonFxLook, hold: float, shut: float = 0.12, width: float = 0.5) -> UmbraThread:
	CoopMode.echo(&"umbra_thread", &"tie", [parent, from, to, look, hold, shut, width])
	var thread := UmbraThread.new()
	thread.name = "Thread"
	var ribbon := QuadMesh.new()
	ribbon.size = Vector2.ONE
	ribbon.subdivide_width = 40
	thread.mesh = ribbon
	thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thread.material_override = LOOK
	thread.extra_cull_margin = 60.0
	thread._from = from
	thread._to = to
	thread._hold = hold
	thread._shut = maxf(shut, 0.02)
	thread._width = width
	parent.add_child(thread)
	look.paint(thread)
	thread._show()
	CoopMode.track(thread)
	return thread


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _hold + _shut:
		queue_free()
		return
	_show()


func _show() -> void:
	var middle := (_from + _to) * 0.5
	var shut := clampf((_age - _hold) / _shut, 0.0, 1.0)
	global_position = middle
	ShaderParams.set_param(self, &"start", _from.lerp(middle, shut * 0.96))
	ShaderParams.set_param(self, &"end", _to.lerp(middle, shut * 0.96))
	ShaderParams.set_param(self, &"width", _width * smoothstep(0.0, 0.1, _age) * lerpf(1.0, 1.7, shut))
	ShaderParams.set_param(self, &"sag", 0.5 * (1.0 - smoothstep(0.0, _hold, _age)))
	ShaderParams.set_param(self, &"flow", _age * 16.0)
