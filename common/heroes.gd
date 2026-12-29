class_name Heroes
extends RefCounted
## The commanders on the field: one in a normal run, one per player on a co-op server. A player's own
## machine always has just its own, so code that serves the player there (HUD, camera, sound, the
## run's gold and XP) may go on asking for the first node of the group.

const GROUP := &"commander"


static func all(tree: SceneTree) -> Array[Node]:
	return tree.get_nodes_in_group(GROUP)


## HP of a commander, for telling whether a blow drew blood. The stand-in of a player on a co-op server counts what has
## struck it since that player's last word.
static func hp_of(hero: Node) -> int:
	if hero == null:
		return 0
	if hero.has_method(&"hp_left"):
		return hero.call(&"hp_left")
	var health := hero.get(&"health") as HealthComponent
	return health.hp if health != null else 0


## HP of each of them now, for wounded_since().
static func hp_of_all(tree: SceneTree) -> Dictionary:
	var before := {}
	for hero in all(tree):
		before[hero] = hp_of(hero)
	return before


## Those who have lost HP since then.
static func wounded_since(before: Dictionary) -> Array[Node3D]:
	var wounded: Array[Node3D] = []
	for hero: Variant in before:
		if is_instance_valid(hero) and hp_of(hero) < before[hero]:
			wounded.append(hero)
	return wounded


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
