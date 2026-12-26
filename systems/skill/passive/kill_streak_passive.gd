class_name KillStreakPassive
extends PassiveEffect
## Spirit Fox, the answer to what stands out of the sword's reach: every `hunt_time` game seconds the ghost fox running
## beside the commander pounces on an enemy within `range`, bites for `bite_damage` percent of a sword hit and stuns it
## `stun` seconds. Units that shoot, hide or sit up high go first: it pulls a bat off its tower and a stalker off its
## pillar, and shows a hidden assassin. Each kill of the commander brings the next hunt `kill_cut` seconds closer.
## Looks: SpiritFox, which grows brighter as the hunt comes near.

## Metres a bat is dragged off its tower, and the seconds that takes.
const DRAG := 3.0
const DRAG_TIME := 0.35

var wait := 0.0
var _fox: SpiritFox
## Untyped: it may be freed while the fox is on its way.
var _prey = null
var _bite_in := -1.0


func on_level_changed() -> void:
	var who := caster()
	if _fox != null or who == null or who.get_parent() == null:
		return
	wait = value(&"hunt_time")
	_fox = SpiritFox.new()
	_fox.master = who
	add_child(_fox)


func on_enemy_killed(_world_pos: Vector3) -> void:
	wait = maxf(0.0, wait - value(&"kill_cut"))


func on_removed() -> void:
	if is_instance_valid(_fox):
		_fox.queue_free()
	_fox = null
	if fx() != null:
		fx().tell_steps(data.id, 0, 0, -1.0, fx().streak_color)


## The enemy to hunt now: the nearest of those a sword has trouble with, else the nearest one it does not reach, else the nearest.
func pick_prey() -> Enemy:
	var near := seen_foes(value(&"range"))
	for enemy in near:
		if is_hard_to_reach(enemy):
			return enemy
	return near[0] if not near.is_empty() else null


static func is_hard_to_reach(enemy: Enemy) -> bool:
	return enemy.is_hidden_from_towers() or (enemy.data != null and enemy.data.is_ranged)


func hunt(prey: Enemy) -> void:
	wait = value(&"hunt_time")
	_prey = prey
	_bite_in = _fox.pounce(prey) if is_instance_valid(_fox) else 0.0
	EventBus.sfx_requested.emit(&"assassin_dash", caster().global_position, -1)


func bite(prey: Enemy) -> void:
	var way := prey.global_position - caster().global_position
	way.y = 0.0
	way = way.normalized() if not way.is_zero_approx() else Vector3.FORWARD
	var countered := is_hard_to_reach(prey)
	prey.reveal()
	prey.take_damage(sword_hit_info(value(&"bite_damage"), way))
	if not prey.is_dead:
		# A bat on its tower takes no stun: it is dragged down first.
		if not prey.apply_stun(value(&"stun")) and prey.apply_skill_slide(-way * DRAG, DRAG_TIME, true):
			prey.apply_stun(value(&"stun"))
	var look := fx()
	if look != null:
		look.fox_bite(prey.global_position + Vector3.UP, way)
		if countered:
			look.counter(prey)
	EventBus.sfx_requested.emit(&"sword_hit_bone", prey.global_position, -1)


func _physics_process(delta: float) -> void:
	if caster() == null or data == null:
		return
	if _bite_in >= 0.0:
		_bite_in -= delta
		if _bite_in < 0.0 and is_instance_valid(_prey) and not _prey.is_dead:
			bite(_prey)
		return
	wait = maxf(0.0, wait - delta)
	var share := 1.0 - wait / maxf(value(&"hunt_time"), 0.001)
	if is_instance_valid(_fox):
		_fox.charge = share
	if fx() != null:
		var cells := maxi(int(value(&"hunt_time")), 1)
		fx().tell_steps(data.id, floori(share * cells), cells, -1.0, fx().streak_color)
	if wait > 0.0:
		return
	var prey := pick_prey()
	if prey != null:
		hunt(prey)
