class_name NecroWave
extends NecroSpell

## One shock wave of the last stand: a flat band on the ground that grows from the centre to
## max_radius at speed, with a crest of crystals riding it. Only the band hurts, and only once:
## on_sweep(from, to) is called each tick with the radius covered since the last one until it returns
## true (the boss deals the damage).

var max_radius: float = 15.0
var speed: float = 10.0
var width: float = 1.5
var radius: float = 0.0
## Called with (from, to) radii each tick; returns true once it hurt someone, then it stops.
var on_sweep: Callable

var _hit: bool = false
var _ring: MeshInstance3D
var _material: ShaderMaterial
var _crest: MultiMeshInstance3D
var _crest_material: ShaderMaterial


func setup(p_max_radius: float, p_speed: float, p_width: float, material: Material) -> void:
	CoopMode.repeat(self, &"setup", [p_max_radius, p_speed, p_width, material])
	max_radius = p_max_radius
	speed = p_speed
	width = p_width
	_material = material.duplicate() as ShaderMaterial if material is ShaderMaterial else null
	_ring = NecroFx.mesh_node(NecroFx.plane(_reach()), _material if _material != null else material)
	_ring.position.y = 0.08
	add_child(_ring)
	var crystals := MultiMesh.new()
	crystals.transform_format = MultiMesh.TRANSFORM_3D
	crystals.mesh = NecroFx.spike()
	crystals.instance_count = clampi(roundi(max_radius * 4.0), 24, 72)
	_crest = MultiMeshInstance3D.new()
	_crest.multimesh = crystals
	_crest_material = NecroFx.new_solid(&"crystal")
	_crest.material_override = _crest_material
	_crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crest)
	_shape()


func tick(delta: float) -> bool:
	var from := radius
	radius = minf(max_radius, radius + speed * delta)
	_shape()
	if not _hit and on_sweep.is_valid():
		_hit = bool(on_sweep.call(from, radius))
	return radius < max_radius


## True once it hurt someone.
func has_hit() -> bool:
	return _hit


## Half the side of the square the band is drawn on.
func _reach() -> float:
	return max_radius + width * 0.5


func _shape() -> void:
	var half := width * 0.5
	var fade := 1.0 - clampf((radius / maxf(0.01, max_radius) - 0.75) / 0.25, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter(&"band_outer", (radius + half) / _reach())
		_material.set_shader_parameter(&"band_inner", maxf(0.0, radius - half) / _reach())
		_material.set_shader_parameter(&"fade", fade)
	if _crest == null:
		return
	_crest_material.set_shader_parameter(&"fade", fade)
	var count := _crest.multimesh.instance_count
	# Never taller than the band is wide, and never past its outer edge.
	var tall := minf(width, 0.4 + radius * 0.25)
	for i in count:
		var angle := TAU * float(i) / float(count) + radius * 0.18
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var lean := Basis(out.cross(Vector3.DOWN).normalized(), 0.55)
		var size_now := tall * (1.0 if i % 2 == 0 else 0.6)
		_crest.multimesh.set_instance_transform(i, Transform3D(lean * Basis.from_scale(Vector3(size_now * 0.42, size_now, size_now * 0.42)),
				out * maxf(0.0, radius - size_now * 0.3)))
