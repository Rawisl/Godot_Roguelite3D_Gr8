class_name NecroColumn
extends NecroSpell

## One laser column of the stage change: a beam drops from the sky over fall_time, then splashes on
## the ground in a ring that spreads to splash_radius. on_land runs at the touch with the centre and
## the radius.

const SKY_HEIGHT := 16.0
const BEAM_WIDTH := 0.6
const SPLASH_TIME := 0.35

var fall_time: float = 0.7
var splash_radius: float = 2.0
var on_land: Callable

var _t: float = 0.0
var _landed: bool = false
var _beam: MeshInstance3D
var _splash: MeshInstance3D


func setup(p_fall_time: float, p_splash_radius: float, beam_material: Material, splash_material: Material) -> void:
	fall_time = p_fall_time
	splash_radius = p_splash_radius
	add_to_group(&"necro_hitzone")
	var box := BoxMesh.new()
	box.size = Vector3(BEAM_WIDTH * size, 1.0, BEAM_WIDTH * size)
	_beam = MeshInstance3D.new()
	_beam.mesh = box
	_beam.material_override = beam_material
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_splash = make_disc(splash_radius, splash_material)
	_splash.scale = Vector3.ONE * 0.01
	add_child(_splash)
	_draw_beam(SKY_HEIGHT)


func is_landed() -> bool:
	return _landed


func tick(delta: float) -> bool:
	_t += delta
	if not _landed:
		var tip := lerpf(SKY_HEIGHT, 0.0, clampf(_t / maxf(0.01, fall_time), 0.0, 1.0))
		_draw_beam(tip)
		if _t >= fall_time:
			_landed = true
			on_land.call(global_position, splash_radius)
		return true
	var k := clampf((_t - fall_time) / SPLASH_TIME, 0.0, 1.0)
	_splash.scale = Vector3(k, 1.0, k).max(Vector3.ONE * 0.01)
	_beam.scale.x = maxf(0.01, 1.0 - k)
	_beam.scale.z = maxf(0.01, 1.0 - k)
	return k < 1.0


## The beam spans from the sky down to the tip height.
func _draw_beam(tip: float) -> void:
	var length := SKY_HEIGHT - tip
	_beam.position = Vector3(0.0, tip + length * 0.5, 0.0)
	_beam.scale.y = maxf(0.01, length)
