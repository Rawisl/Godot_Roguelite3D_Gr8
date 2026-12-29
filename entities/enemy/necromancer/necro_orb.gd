class_name NecroOrb
extends NecroSpell

## A glowing sphere that follows a point for a while: the big orb over the boss during the star
## rain, the bubble shield. No damage of its own.

## &"core": the star rain's orb, a star turning inside it. &"shield": the faceted bubble with
## crystals circling it and a rune under the boss. Set before setup().
var style: StringName = &"core"
var follow_fn: Callable
var lifetime: float = 1.0
var _t: float = 0.0
var _flash: float = 0.0
var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _radius: float = 1.0
var _spin: Node3D
var _floor: MeshInstance3D


func setup(radius: float, p_lifetime: float, material: Material) -> void:
	CoopMode.repeat(self, &"setup", [radius, p_lifetime, material])
	lifetime = p_lifetime
	_radius = radius
	var shield := style == &"shield"
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	# Few facets on the bubble, so their edges read.
	sphere.radial_segments = 10 if shield else 16
	sphere.rings = 5 if shield else 8
	_material = material.duplicate() as ShaderMaterial if material is ShaderMaterial else null
	_mesh = NecroFx.mesh_node(sphere, _material if _material != null else material)
	add_child(_mesh)
	_spin = Node3D.new()
	add_child(_spin)
	for i in 5:
		var angle := TAU * float(i) / 5.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var shard := NecroFx.mesh_node(NecroFx.shard(), NecroFx.solid(&"crystal"))
		shard.position = out * radius * (1.12 if shield else 1.5) + Vector3.UP * sin(angle * 2.0) * radius * 0.25
		shard.scale = Vector3.ONE * radius * (0.3 if shield else 0.45)
		_spin.add_child(shard)
	if shield:
		_floor = NecroFx.ground(NecroFx.SIGIL, radius * 1.15, {&"spin": 0.7})
		add_child(_floor)
	else:
		var star := NecroFx.mesh_node(NecroFx.star(), NecroFx.solid(&"star"))
		star.scale = Vector3.ONE * radius * 2.6
		_spin.add_child(star)
		var motes := NecroFx.particles(NecroFx.chunk(), NecroFx.solid(&"flame"), 24, 0.6, radius * 0.3, true)
		NecroFx.from_ring(motes, radius * 2.4, radius * 9.0, 0.3)
		add_child(motes)


## The bubble flares where a hit is taken.
func flash() -> void:
	_flash = 0.2


func tick(delta: float) -> bool:
	_t += delta
	if follow_fn.is_valid():
		global_position = follow_fn.call()
	# Pops in a little past its size, then settles.
	var k := clampf(_t / 0.25, 0.0, 1.0)
	var pop := k + sin(k * PI) * 0.18
	_flash = maxf(0.0, _flash - delta)
	var bump := 1.0 + _flash * 0.3
	_mesh.scale = Vector3.ONE * maxf(0.05, pop * bump)
	_spin.scale = Vector3.ONE * maxf(0.05, pop)
	_spin.rotation.y = _t * (1.6 if style == &"shield" else 3.5)
	_mesh.rotation.y = -_t * 0.5
	if _material != null:
		_material.set_shader_parameter(&"fade", clampf((lifetime - _t) / 0.3, 0.0, 1.0))
		_material.set_shader_parameter(&"alpha_max", 1.0 if _flash > 0.0 and not NecroFx.reduce_flash() else 0.8)
	if _floor != null:
		if is_instance_valid(owner_boss):
			_floor.global_position = Vector3(global_position.x, (owner_boss as Node3D).global_position.y + 0.07, global_position.z)
		NecroFx.set_param(_floor, &"fade", clampf(minf(k, (lifetime - _t) / 0.3), 0.0, 1.0))
	return _t < lifetime
