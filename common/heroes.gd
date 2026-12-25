class_name Heroes
extends RefCounted
## The commanders on the field: one in a normal run, one per player on a co-op server. A player's own
## machine always has just its own, so code that serves the player there (HUD, camera, sound, the
## run's gold and XP) may go on asking for the first node of the group.

const GROUP := &"commander"


static func all(tree: SceneTree) -> Array[Node]:
	return tree.get_nodes_in_group(GROUP)


## True when one of them stands within radius of from, height aside.
static func any_within(tree: SceneTree, from: Vector3, radius: float) -> bool:
	for hero: Node3D in all(tree):
		var gap := hero.global_position - from
		gap.y = 0.0
		if gap.length() <= radius:
			return true
	return false


## The one of heroes to go for from there: the nearest. current, the one already gone for, counts as
## nearer than it is by GameConfig.hero_switch_gain, so a unit between two does not turn to and fro.
static func pick(heroes: Array, from: Vector3, current: Variant = null) -> Node3D:
	var best: Node3D = null
	var best_gap := INF
	for hero: Node3D in heroes:
		var gap := from.distance_to(hero.global_position)
		if is_same(hero, current):
			gap /= GameConfig.hero_switch_gain
		if gap < best_gap:
			best = hero
			best_gap = gap
	return best
