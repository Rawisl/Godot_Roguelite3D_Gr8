class_name NecroSpell
extends Node3D

## Base of the Necromancer's spell nodes (beams, meteors, stars, rings, phantoms). The boss ticks them
## itself on its own (arena) time, so they freeze with it and end with it: cancel_all_moves calls
## vanish on every node of its groups that it owns.

## The boss that cast it; cancel_all_moves only clears its own spells.
var owner_boss: Node = null
## Scale of that boss, for the parts whose size is not in its data. Set before setup().
var size: float = 1.0


## Advances the spell by delta game seconds. Returns false once it is over (the boss then drops it).
func tick(_delta: float) -> bool:
	return false


func vanish() -> void:
	queue_free()


## A flat disc on the ground (a warning ring), radius r, with the given material.
static func make_disc(r: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = 0.02
	mesh.radial_segments = 48
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.03
	return mi


## Flat distance from p to the segment a-b.
static func flat_segment_distance(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t := 0.0
	if ab.length_squared() > 0.0001:
		t = clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)
