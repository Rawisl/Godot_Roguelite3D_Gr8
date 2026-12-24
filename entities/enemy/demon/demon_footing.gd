extends RefCounted
## What a blow's picture stands on when it comes down on a pedestal: the top, and past its edge the open ground below.
## Preload it; a blow on plain ground does not need it.

## Lower than this the blow is on plain ground.
const RAISED := 0.3
## Metres over the blow a look down starts, and one step out from its middle.
const ABOVE := 0.5
const STEP := 0.25


static func is_raised(at: Vector3) -> bool:
	return at.y > RAISED


## Height of the surface under a point, looking down from just over top. NAN over rock: its shape for shots is not the
## shape that is seen.
static func height_at(world: World3D, point: Vector3, top: float) -> float:
	var from := Vector3(point.x, top + ABOVE, point.z)
	var ray := PhysicsRayQueryParameters3D.create(from, Vector3(point.x, -ABOVE, point.z), 1)
	var hit := world.direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return 0.0
	var body := hit.collider as CollisionObject3D
	if body != null and body.collision_layer & Tower.SHOT_BLOCKER_LAYER:
		return NAN
	return (hit.position as Vector3).y


## How far the surface at a point reaches out level on every side, at most reach.
static func room_on_top(world: World3D, at: Vector3, reach: float) -> float:
	var room := 0.0
	while room + STEP <= reach:
		for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			if not absf(height_at(world, at + way * (room + STEP), at.y) - at.y) < RAISED:
				return room
		room += STEP
	return reach
