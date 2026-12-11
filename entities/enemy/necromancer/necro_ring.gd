class_name NecroRing
extends NecroSpell

## Rings drawn on the ground for a while (the last-stand blast rings, the black hole, the vortex). No
## damage of its own: the boss deals it when the effect it shows goes off.

var lifetime: float = 1.0
var _t: float = 0.0


func setup(radii: PackedFloat32Array, p_lifetime: float, material: Material) -> void:
	lifetime = p_lifetime
	for r in radii:
		add_child(make_disc(r, material))


func tick(delta: float) -> bool:
	_t += delta
	return _t < lifetime
