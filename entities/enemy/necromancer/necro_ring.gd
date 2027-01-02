class_name NecroRing
extends NecroSpell

## Holes drawn for a while (the black hole, the portals): a swirl that opens and closes, with chips
## pulled into it. No damage of its own: the boss deals it when the effect it shows goes off.

const OPEN_TIME := 0.25

var lifetime: float = 1.0
var _t: float = 0.0
var _discs: Array[MeshInstance3D] = []
var _motes: CPUParticles3D


func setup(radii: PackedFloat32Array, p_lifetime: float, material: Material) -> void:
	CoopMode.repeat(self, &"setup", [radii, p_lifetime, material])
	lifetime = p_lifetime
	for r in radii:
		var disc := NecroFx.mesh_node(NecroFx.plane(r), material.duplicate() if material != null else null)
		disc.position.y = 0.06
		disc.scale = Vector3(0.05, 1.0, 0.05)
		add_child(disc)
		_discs.append(disc)
		if _motes == null:
			_motes = NecroFx.particles(NecroFx.chunk(), NecroFx.solid(&"crystal"), 18, 0.6, r * 0.14, true)
			NecroFx.from_ring(_motes, r * 1.35, r * 6.0, r * 0.8)
			add_child(_motes)


func tick(delta: float) -> bool:
	_t += delta
	var k := clampf(minf(_t, lifetime - _t) / OPEN_TIME, 0.0, 1.0)
	for disc in _discs:
		disc.scale = Vector3(maxf(0.05, k), 1.0, maxf(0.05, k))
	if _motes != null:
		_motes.emitting = lifetime - _t > 0.4
	return _t < lifetime
