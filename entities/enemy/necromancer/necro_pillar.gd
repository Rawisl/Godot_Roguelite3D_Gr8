class_name NecroPillar
extends NecroSpell

## A wide laser pillar that bursts up out of the ground: the cylinder grows from the ground to height
## over extend_time, on_land runs once as it reaches full height (with the centre and the radius),
## it stays lit for hold_time and then fades out over FADE_TIME. It hurts only that once. A white
## core stands inside it, rune circles climb it and crystals circle its foot.

const FADE_TIME := 0.45
const RINGS := 3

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
var _core: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _foot: MeshInstance3D
var _orbit: Node3D


func setup(p_height: float, p_radius: float, p_extend_time: float, p_hold_time: float, material: Material) -> void:
	CoopMode.repeat(self, &"setup", [p_height, p_radius, p_extend_time, p_hold_time, material])
	height = p_height
	radius = p_radius
	extend_time = p_extend_time
	hold_time = p_hold_time
	add_to_group(&"necro_hitzone")
	_material = material.duplicate() if material != null else null
	# See-through, so the commander stays visible inside a pillar this wide.
	if _material is ShaderMaterial:
		(_material as ShaderMaterial).set_shader_parameter(&"alpha_max", 0.42)
		(_material as ShaderMaterial).set_shader_parameter(&"tile_u", 24.0)
	_tube = NecroFx.mesh_node(NecroFx.tube(48), _material)
	add_child(_tube)
	_core = NecroFx.mesh_node(NecroFx.tube(16), NecroFx.energy({&"color_mid": NecroFx.CORE,
			&"color_edge": NecroFx.LIGHT, &"alpha_max": 0.8, &"tile_u": 10.0, &"scroll": 6.0}))
	add_child(_core)
	for i in RINGS:
		var ring := NecroFx.ground(NecroFx.BAND, radius, {&"band_inner": 0.9})
		add_child(ring)
		_rings.append(ring)
	_foot = NecroFx.ground(NecroFx.SIGIL, radius, {&"spin": 2.0})
	_foot.position.y = 0.1
	add_child(_foot)
	_orbit = Node3D.new()
	add_child(_orbit)
	for i in 10:
		var angle := TAU * float(i) / 10.0
		var shard := NecroFx.mesh_node(NecroFx.shard(), NecroFx.solid(&"crystal"))
		shard.position = Vector3(cos(angle), 0.0, sin(angle)) * radius * 0.94
		shard.scale = Vector3.ONE * radius * 0.13
		_orbit.add_child(shard)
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
	# The unit tube is 1 across, so its scale is the width.
	_tube.scale = Vector3(r * 2.0, length, r * 2.0)
	if _material is ShaderMaterial:
		(_material as ShaderMaterial).set_shader_parameter(&"fade", fade)
	_core.position = _tube.position
	_core.scale = Vector3(r * 0.45, length, r * 0.45)
	NecroFx.set_param(_core, &"fade", fade)
	for i in _rings.size():
		var climb := fposmod(_t * 0.9 + float(i) / RINGS, 1.0)
		_rings[i].position.y = climb * length + 0.1
		_rings[i].scale = Vector3(r / radius, 1.0, r / radius)
		NecroFx.set_param(_rings[i], &"fade", fade * (1.0 - climb))
	NecroFx.set_param(_foot, &"fade", fade * k)
	_orbit.rotation.y = _t * 2.4
	_orbit.position.y = 0.4 + 0.3 * sin(_t * 5.0)
	_orbit.scale = Vector3.ONE * maxf(0.01, fade * k)
