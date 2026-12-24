class_name AbyssPool
extends Node
## Spent effects of the abyss, kept to be shown again: a chain of cuts then builds no new meshes and copies no materials.
## One lives under each parent the effects are shown in and goes with it.

const NAME := "AbyssPool"
## Spent ones of one kind it keeps.
const MOST_IDLE := 24
const SOFT_META := &"soft"

## Kind -> spent ones. A soft one and a solid one of a kind are made of different things and are kept apart.
var _idle: Dictionary[String, Array] = {}


## An effect of that kind, in the tree and visible. It hands itself back with give_back().
static func take(parent: Node, kind: Script, soft: bool = false) -> Node3D:
	var pool := parent.get_node_or_null(NAME) as AbyssPool
	if pool == null or pool.is_queued_for_deletion():
		pool = AbyssPool.new()
		pool.name = NAME
		parent.add_child(pool)
	var spent: Array = pool._idle.get(_shelf(kind, soft), [])
	var effect: Node3D = spent.pop_back() if not spent.is_empty() else null
	if effect == null:
		effect = kind.new() as Node3D
		effect.set_meta(SOFT_META, soft)
		pool.add_child(effect)
	effect.show()
	effect.process_mode = Node.PROCESS_MODE_INHERIT
	return effect


static func _shelf(kind: Script, soft: bool) -> String:
	return kind.resource_path + ("~soft" if soft else "")


static func give_back(effect: Node3D) -> void:
	var pool := effect.get_parent() as AbyssPool
	if pool == null:
		effect.queue_free()
		return
	var spent: Array = pool._idle.get_or_add(_shelf(effect.get_script(), effect.get_meta(SOFT_META, false)), [])
	if spent.has(effect):
		return
	if spent.size() >= MOST_IDLE:
		effect.queue_free()
		return
	effect.hide()
	effect.process_mode = Node.PROCESS_MODE_DISABLED
	spent.append(effect)
