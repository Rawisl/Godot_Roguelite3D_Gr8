extends RefCounted
## The angles of a break that is filmed about the boss ("about_facing"): the boss keeps the way it was
## facing and the lens comes round to it. A shot offers several ("angles", each a set of the shot's own
## keys to put in place of its own): one is taken at random among those that see the boss, and not the one
## the last break of that kind was filmed from. Used by boss_break_cutscene.gd.
##
## A lens sees the boss when no still body (a wall, a war machine) crosses its lines to the boss's middle
## and to either side of it, and no tall thing that has no body does: those are Node3Ds of the group
## VIEW_BLOCKERS with a "radius".

const VIEW_BLOCKERS := &"view_blocker"
## Thin things, which hide nothing but what a lens right beside them looks past.
const VIEW_CLUTTER := &"view_clutter"
## Walls and towers that stand higher than their bodies, marked the same way. They hide a boss from the
## lens of its angles, not what is filmed wide and from high over them (sees).
const VIEW_WALLS := &"view_wall"
## Metres a line to the boss keeps off a marked thing's side.
const CLEAR_OF := 0.6
## The lens never goes lower than this over the boss's feet, as the stage keeps it.
const LOWEST := 0.35
## Metres to either side of the boss's middle that must be seen too: half a thing before it is a bad view.
const HALF_WIDE := 0.8
## A lens lower than this over the boss's feet keeps CROWDS metres off the things standing about.
const OVER_CLUTTER := 2.9
const CROWDS := 0.8

## The angle each kind of break was last filmed from, by style.
static var _last := {}


## The yaw a shot's angles are counted from, so that its lens keeps about a boss facing `facing` the
## place it would have had with the boss turned `face` (the shot's, else face_off) off the lens.
static func base_yaw(shot: Dictionary, facing: float, face_off: float) -> float:
	var face: float = deg_to_rad(shot.face) if shot.has("face") else face_off
	return facing + face - deg_to_rad(float(shot.to) + 6.0)


## A mark for the above on a thing built under parent, at a spot of parent's own.
static func mark(parent: Node3D, at: Vector3, radius: float, group := VIEW_BLOCKERS) -> void:
	var node := Node3D.new()
	node.position = at
	node.set_meta(&"radius", radius)
	node.add_to_group(group)
	parent.add_child(node)


## shot with one of its angles that see the boss laid over it; empty when something stands in all of them.
static func pick(boss: Node3D, style: StringName, shot: Dictionary, facing: float, face_off: float,
		fov: float) -> Dictionary:
	var angles: Array = shot.angles
	var clear: Array[int] = []
	for i in angles.size():
		var laid: Dictionary = shot.merged(angles[i], true)
		if blocked(boss, laid, base_yaw(laid, facing, face_off), fov) == 0:
			clear.append(i)
	if clear.is_empty():
		return {}
	if clear.size() > 1:
		clear.erase(_last.get(style, -1))
	var chosen: int = clear.pick_random()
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
		var beside := lens.y - boss.global_position.y < OVER_CLUTTER and crowded(boss.get_tree(), lens, CROWDS)
		var across := Vector3(cos(yaw), 0.0, -sin(yaw)) * HALF_WIDE * size
		if beside or _hidden(boss.get_tree(), space, lens, [focus, focus + across, focus - across]):
			lost += 1
	return lost


static func _hidden(tree: SceneTree, space: PhysicsDirectSpaceState3D, lens: Vector3, spots: Array) -> bool:
	for spot: Vector3 in spots:
		if _meets_a_body(space, spot, lens) or _passes_a_mark(tree, VIEW_BLOCKERS, spot, lens) \
				or _passes_a_mark(tree, VIEW_WALLS, spot, lens):
			return true
	return false


## Whether nothing that stays put stands between the two points of world.
static func sees(world: Node3D, from: Vector3, to: Vector3) -> bool:
	return not _meets_a_body(world.get_world_3d().direct_space_state, from, to) \
			and not _passes_a_mark(world.get_tree(), VIEW_BLOCKERS, from, to)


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


static func _passes_a_mark(tree: SceneTree, group: StringName, from: Vector3, to: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for node in tree.get_nodes_in_group(group):
		var mark := node as Node3D
		var at := Vector2(mark.global_position.x, mark.global_position.z)
		var keep: float = float(mark.get_meta(&"radius", 1.0)) + CLEAR_OF
		# A thing the boss itself stands against is behind it from anywhere.
		if at.distance_to(a) > keep and Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < keep:
			return true
	return false
