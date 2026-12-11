class_name NecroPillar
extends NecroSpell

## A wide laser pillar that bursts up out of the ground: the cylinder grows from the ground to height
## over extend_time, on_land runs once as it reaches full height (with the centre and the radius),
## it stays lit for hold_time and then fades out over FADE_TIME. It hurts only that once. Drawn with
## the Hazard pillars' laser shader.

const FADE_TIME := 0.45

var height: float = 8.0
var radius: float = 10.0
var extend_time: float = 0.25
var hold_time: float = 1.5
## Called once when the pillar has reached its full height.
var on_land: Callable

var _t: float = 0.0
var _landed: bool = false
var _tube: MeshInstance3D
var _material: Material


func setup(p_height: float, p_radius: float, p_extend_time: float, p_hold_time: float, material: Material) -> void:
	height = p_height
	radius = p_radius
	extend_time = p_extend_time
	hold_time = p_hold_time
	add_to_group(&"necro_hitzone")
	_material = material.duplicate() if material != null else null
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 48
	tube.rings = 1
	_tube = MeshInstance3D.new()
	_tube.mesh = tube
	_tube.material_override = _material
	_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tube)
	_draw(0.0, 1.0)


func is_landed() -> bool:
	return _landed


func tick(delta: float) -> bool:
	_t += delta
	var k := clampf(_t / maxf(0.01, extend_time), 0.0, 1.0)
	if k >= 1.0 and not _landed:
		_landed = true
		if on_land.is_valid():
			on_land.call(global_position, radius)
	var fade := clampf(1.0 - (_t - extend_time - hold_time) / FADE_TIME, 0.0, 1.0)
	_draw(k, fade)
	return _t < extend_time + hold_time + FADE_TIME


## The tube stands on the ground and rises k of the way to height, thinning as it fades.
func _draw(k: float, fade: float) -> void:
	var length := maxf(0.01, height * k)
	var r := radius * lerpf(0.7, 1.0, fade)
	_tube.position = Vector3(0.0, length * 0.5, 0.0)
	_tube.scale = Vector3(r, length, r)
	if _material is ShaderMaterial:
		(_material as ShaderMaterial).set_shader_parameter(&"fade", fade)
