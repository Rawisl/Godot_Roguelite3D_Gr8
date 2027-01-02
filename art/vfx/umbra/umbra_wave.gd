class_name UmbraWave
extends MeshInstance3D
## A wave of shadow that runs out over the ground from a blow, torn into threads, with smoke rolling along behind it. Only a
## picture. Runs on arena time.

const LOOK := preload("res://art/materials/umbra_wave.tres")
## Higher than this it takes smoke along.
const SMOKY := 0.34

var _reach := 3.0
var _height := 0.6
var _seconds := 0.35
var _age := 0.0


static func roll(parent: Node, at: Vector3, reach: float, look: DemonFxLook, height: float = 0.6, seconds: float = 0.35) -> UmbraWave:
	CoopMode.echo(&"umbra_wave", &"roll", [parent, at, reach, look, height, seconds])
	var wave := UmbraWave.new()
	wave.name = "Wave"
	wave.mesh = AbyssShapes.shock()
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.material_override = LOOK
	wave._reach = reach
	wave._height = height
	wave._seconds = maxf(seconds, 0.05)
	parent.add_child(wave)
	wave.global_position = at * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.03
	wave.rotation.y = randf() * TAU
	look.paint(wave)
	ShaderParams.set_param(wave, &"seed", randf() * 9.0)
	ShaderParams.set_param(wave, &"turns", float(maxi(2, roundi(reach * 1.1))))
	wave._show()
	if height > SMOKY:
		UmbraSmoke.roll(parent, at, reach * 0.92, look, seconds, 0.8 + height * 1.1)
	return wave


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _show() -> void:
	var share := _age / _seconds
	var out := lerpf(0.15, 1.0, 1.0 - (1.0 - share) * (1.0 - share)) * _reach
	scale = Vector3(out, _height * 1.5, out)
	ShaderParams.set_param(self, &"share", share)
