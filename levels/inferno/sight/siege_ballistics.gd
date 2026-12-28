extends RefCounted
## The flight of a stone loosed by hand (siege_sight.gd): how hard a draw throws it, where it is at a
## time, and whether a step of its way meets a ball. No nodes: the sight's beads and the stone itself
## share it, so the stone goes where the beads showed.


## Metres a second a stone leaves with, by how far the winch was drawn, 0 to 1.
static func speed(draw: float, least: float, most: float) -> float:
	return lerpf(least, most, clampf(draw, 0.0, 1.0))


## Where a stone is t seconds after leaving from.
static func point(from: Vector3, velocity: Vector3, gravity: float, t: float) -> Vector3:
	return from + velocity * t + Vector3.DOWN * (0.5 * gravity * t * t)


## Whether the step from a to b comes within radius of centre.
static func meets(a: Vector3, b: Vector3, centre: Vector3, radius: float) -> bool:
	return Geometry3D.get_closest_point_to_segment(centre, a, b).distance_squared_to(centre) <= radius * radius
