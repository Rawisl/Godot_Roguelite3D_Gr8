extends RefCounted
## The angle a break is filmed from, for a shot that offers several ("angles", each a set of the shot's
## own keys to put in place of its own): one at random among those that see the boss, and not the one
## the last break of that kind was filmed from. Used by boss_break_cutscene.gd.
##
## A lens sees the boss when no still body (a wall, a war machine) crosses its line to it, and no tall
## thing that has no body does: those are Node3Ds of the group VIEW_BLOCKERS with a "radius".

const VIEW_BLOCKERS := &"view_blocker"
## Thin things, which hide nothing but what a lens right beside them looks past.
const VIEW_CLUTTER := &"view_clutter"
## Metres a line to the boss keeps off a marked thing's side.
const CLEAR_OF := 0.6
## The lens never goes lower than this over the boss's feet, as the stage keeps it.
const LOWEST := 0.35

## The angle each kind of break was last filmed from, by style.
static var _last := {}


## shot with one of its angles laid over it.
static func pick(boss: Node3D, style: StringName, shot: Dictionary, base_yaw: float, fov: float) -> Dictionary:
	var angles: Array = shot.angles
	var best: Array[int] = []
	var least := 1000
	for i in angles.size():
		var lost := blocked(boss, shot.merged(angles[i], true), base_yaw, fov)
		if lost < least:
			least = lost
			best.clear()
		if lost == least:
			best.append(i)
	if best.size() > 1:
		best.erase(_last.get(style, -1))
	var chosen: int = best.pick_random()
	_last[style] = chosen
	return shot.merged(angles[chosen], true)


## How many of the shot's three moments (as it begins, as the armour goes, after) something stands in.
static func blocked(boss: Node3D, shot: Dictionary, base_yaw: float, fov: float) -> int:
	var size := boss.scale.y
	var focus := boss.global_position + Vector3.UP * float(shot.focus) * size
	var space := boss.get_world_3d().direct_space_state
	var lost := 0
	var turns: Array[float] = [float(shot.from), float(shot.to), float(shot.to) + float(shot.drift)]
	for i in 3:
		var yaw := base_yaw + deg_to_rad(turns[i])
		var pitch := deg_to_rad(float(shot.pitch[i]))
		var distance := float(shot.shown[i]) * size * 0.5 / tan(deg_to_rad(fov) * 0.5)
		var lens := focus + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
		lens.y = maxf(lens.y, boss.global_position.y + LOWEST)
		if _meets_a_body(space, focus, lens) or _passes_a_mark(boss.get_tree(), focus, lens):
			lost += 1
	return lost


## Whether nothing that stays put stands between the two points of world.
static func sees(world: Node3D, from: Vector3, to: Vector3) -> bool:
	return not _meets_a_body(world.get_world_3d().direct_space_state, from, to) \
			and not _passes_a_mark(world.get_tree(), from, to)


## Whether a marked thing stands within reach metres of a spot, its own radius aside.
static func crowded(tree: SceneTree, at: Vector3, reach: float) -> bool:
	for node in tree.get_nodes_in_group(VIEW_BLOCKERS) + tree.get_nodes_in_group(VIEW_CLUTTER):
		var mark := node as Node3D
		var off := Vector2(mark.global_position.x - at.x, mark.global_position.z - at.z)
		if off.length() < float(mark.get_meta(&"radius", 1.0)) + reach:
			return true
	return false


## Whether a still body crosses the line. Units do not count: the stage hides those in the way.
static func _meets_a_body(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	for attempt in 8:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return false
		if hit.collider is StaticBody3D:
			return true
		query.exclude = query.exclude + [hit.rid]
	return false


static func _passes_a_mark(tree: SceneTree, from: Vector3, to: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for node in tree.get_nodes_in_group(VIEW_BLOCKERS):
		var mark := node as Node3D
		var at := Vector2(mark.global_position.x, mark.global_position.z)
		var keep: float = float(mark.get_meta(&"radius", 1.0)) + CLEAR_OF
		# A thing the boss itself stands against is behind it from anywhere.
		if at.distance_to(a) > keep and Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < keep:
			return true
	return false
