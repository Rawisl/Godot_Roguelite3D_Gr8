extends "res://levels/cave/enemies/break_fx.gd"
## Tinh Thạch: crystals sprout from the floor in a star, one by one, and each feeds a beam into a
## gem growing at the boss's heart; the burst shatters them all and throws rays of light every way.

const CLUSTERS := 8
const CHIPS := 6
const RAYS := 16

var _clusters: Array[Dictionary] = []
var _beams: Array[MeshInstance3D] = []
var _gem: MeshInstance3D
var _gem_material: StandardMaterial3D
var _rays: Array[Dictionary] = []
var _ground: ShaderMaterial


func _build() -> void:
	var kit := Pieces.kit(&"crystal", _boss, _color)
	var beam := _beam_mesh()
	for i in CLUSTERS:
		var cluster := _piece(kit[i % mini(kit.size(), 5)], 1.0, Vector3.ONE * (2.4 if i % 2 == 0 else 1.6))
		var turn := TAU * i / CLUSTERS
		cluster.at = Vector3(cos(turn), 0.0, sin(turn)) * (3.6 if i % 2 == 0 else 2.8) * _size
		cluster.late = 0.04 + 0.6 * i / CLUSTERS
		var node := cluster.node as Node3D
		node.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
		node.scale = Vector3.ZERO
		_clusters.append(cluster)
		_beams.append(_add(beam, _glow(_color)))
		_beams[i].visible = false
	var gem := SphereMesh.new()
	gem.radius = 0.5
	gem.height = 1.5
	gem.radial_segments = 6
	gem.rings = 1
	_gem_material = _glow(_color, false)
	_gem = _add(gem, _gem_material)
	_gem.scale = Vector3.ZERO
	_ground = _floor(16.0)
	_ground.set_shader_parameter(&"reach", 0.0)
	_ground.set_shader_parameter(&"strength", 0.0)


func _tick_charge(_delta: float) -> void:
	var heart := _chest()
	for i in _clusters.size():
		var cluster := _clusters[i]
		var node := cluster.node as Node3D
		var grown: float = _pop((_charge - cluster.late) / 0.14)
		node.scale = (cluster.shape as Vector3) * _size * maxf(grown, 0.0)
		node.position = (cluster.at as Vector3) + Vector3.UP * 0.5 * _size * grown
		var fed: float = smoothstep(cluster.late + 0.1, cluster.late + 0.22, _charge)
		var from := node.position + Vector3.UP * 0.5 * _size
		var pulse := 0.8 + 0.35 * sin(_time * 22.0 - i * 1.7)
		_lay(_beams[i], from, from.lerp(heart, fed), (0.06 + 0.22 * _charge) * pulse * _size if fed > 0.0 else 0.0)
	_gem.position = heart + Vector3(0.0, 0.0, 0.0)
	_gem.rotation.y = _time * (2.0 + 9.0 * _charge)
	_gem.scale = Vector3.ONE * smoothstep(0.15, 1.0, _charge) * 1.5 * _size
	_gem_material.albedo_color = Color(_color, 0.25 + 0.3 * _charge)


func _burst() -> void:
	var chip := {"mesh": Fx.spike_mesh(), "basis": Basis(), "material": _glow(Color(_color, 0.9), false),
			"longest": 0.6}
	for cluster in _clusters:
		var node := cluster.node as Node3D
		node.visible = false
		var outward := (cluster.at as Vector3).normalized()
		for i in CHIPS:
			var shard := _piece(chip, randf_range(0.5, 1.3), Vector3(0.55, 1.0, 0.55))
			(shard.node as Node3D).position = node.position + Vector3.UP * randf_range(0.0, 0.8) * _size
			_throw(shard, outward.rotated(Vector3.UP, randf_range(-0.8, 0.8)) * randf_range(3.0, 9.0)
					+ Vector3.UP * randf_range(2.0, 9.0))
	var beam := _beam_mesh()
	for i in RAYS:
		var turn := TAU * i / RAYS + randf_range(-0.12, 0.12)
		var rise := randf_range(-0.05, 0.9) if i % 2 == 0 else randf_range(0.02, 0.25)
		var way := Vector3(cos(turn), rise, sin(turn)).normalized()
		_rays.append({"node": _add(beam, _glow(_color.lerp(Color.WHITE, 0.35))), "way": way,
				"length": randf_range(6.0, 11.0), "width": randf_range(0.25, 0.6)})
	for beam_node in _beams:
		beam_node.visible = false
	_sparks(_chest(), 90, 0.8, 3.0, 9.0, 180.0, -2.0)


func _tick_burst(_delta: float) -> void:
	var shot := _out(0.16)
	var thin := 1.0 - smoothstep(0.2, 0.85, _since)
	for ray in _rays:
		var from: Vector3 = _chest() + (ray.way as Vector3) * ray.length * _size * 0.5 * _out(0.9)
		_lay(ray.node, from, _chest() + (ray.way as Vector3) * ray.length * _size * shot, ray.width * thin * _size)
	_gem.scale = Vector3.ONE * (1.5 + 4.0 * _out(0.3)) * _size
	_gem_material.albedo_color = Color(_color, 0.6 * clampf(1.0 - _since / 0.3, 0.0, 1.0))
	_ground.set_shader_parameter(&"wave", _out(0.5) if _since < 0.5 else -1.0)
