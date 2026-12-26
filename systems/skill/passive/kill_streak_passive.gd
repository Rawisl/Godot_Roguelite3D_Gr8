class_name KillStreakPassive
extends PassiveEffect
## Spirit Fox, the answer to what stands out of the sword's reach: `foxes` ghost foxes run beside the commander, and every
## `hunt_time` game seconds the next of them pounces on an enemy within `range` and bites for `bite_damage` percent of a
## sword hit. Units that shoot, hide or sit up high go first: it pulls a bat off its tower and a stalker off its
## pillar, and shows a hidden assassin. It stuns nobody. Each kill of the commander brings the next hunt `kill_cut`
## seconds closer.
## Looks: SpiritFox, the one whose turn it is grows brighter as the hunt comes near.

## Metres a unit is dragged from where it held on, and the seconds that takes.
const DRAG := 3.0
const DRAG_TIME := 0.35
## Where each fox runs, seen from the commander: at its right, at its left, behind it.
const PLACES: Array[Vector3] = [Vector3(1.35, 0.0, 0.25), Vector3(-1.35, 0.0, 0.25), Vector3(0.0, 0.0, 1.6)]

var wait := 0.0
var _foxes: Array[SpiritFox] = []
## Whose turn it is.
var _next := 0
## Foxes on their way: {fox, prey (untyped: it may be freed meanwhile), left (seconds until the bite)}.
var _hunts: Array[Dictionary] = []


func on_level_changed() -> void:
	var who := caster()
	if not _foxes.is_empty() or who == null or who.get_parent() == null:
		return
	wait = value(&"hunt_time")
	for i in int(value(&"foxes")):
		var fox := SpiritFox.new()
		fox.master = who
		fox.side_offset = PLACES[i % PLACES.size()]
		fox.step_ahead(i)
		_foxes.append(fox)
		add_child(fox)


func on_enemy_killed(_world_pos: Vector3) -> void:
	wait = maxf(0.0, wait - value(&"kill_cut"))


func on_commander_died() -> void:
	_hunts.clear()


func on_removed() -> void:
	super()
	for fox in _foxes:
		fox.queue_free()
	_foxes.clear()
	_hunts.clear()


func fox_count() -> int:
	return _foxes.size()


## The enemy to hunt now: the nearest of those a sword has trouble with, else the nearest. One another fox is already
## after is only taken when there is nobody else.
func pick_prey() -> Enemy:
	var near := seen_foes(value(&"range"))
	var free := near.filter(func(enemy: Enemy) -> bool: return not _is_hunted(enemy))
	if not free.is_empty():
		near = free
	for enemy in near:
		if is_hard_to_reach(enemy):
			return enemy
	return near[0] if not near.is_empty() else null


func _is_hunted(enemy: Enemy) -> bool:
	return _hunts.any(func(run: Dictionary) -> bool: return is_instance_valid(run.prey) and run.prey == enemy)


static func is_hard_to_reach(enemy: Enemy) -> bool:
	return enemy.is_hidden_from_towers() or (enemy.data != null and enemy.data.is_ranged)


## Sends the fox whose turn it is after prey.
func hunt(prey: Enemy) -> void:
	wait = value(&"hunt_time")
	var fox := _foxes[_next]
	_next = (_next + 1) % _foxes.size()
	_hunts.append({"fox": fox, "prey": prey, "left": fox.pounce(prey)})
	EventBus.sfx_requested.emit(&"assassin_dash", caster().global_position, -1)


func bite(prey: Enemy) -> void:
	var way := way_to(prey)
	var countered := is_hard_to_reach(prey)
	prey.reveal()
	prey.take_damage(sword_hit_info(value(&"bite_damage"), way))
	if not prey.is_dead and prey.pull_down():
		prey.apply_skill_slide(-way * DRAG, DRAG_TIME, true)
	var look := fx()
	if look != null:
		look.fox_bite(prey.global_position + Vector3.UP, way)
		if countered:
			look.counter(prey)
	EventBus.sfx_requested.emit(&"sword_hit_bone", prey.global_position, -1)


func _physics_process(delta: float) -> void:
	if caster() == null or data == null or _foxes.is_empty():
		return
	_tick_hunts(delta)
	wait = maxf(0.0, wait - delta)
	var share := 1.0 - wait / maxf(value(&"hunt_time"), 0.001)
	for i in _foxes.size():
		_foxes[i].charge = share if i == _next else 0.0
	if fx() != null:
		fx().tell_steps(data.id, _foxes.size() - _hunts.size(), _foxes.size(), -1.0, fx().streak_color)
	if wait > 0.0 or _is_out(_foxes[_next]):
		return
	var prey := pick_prey()
	if prey != null:
		hunt(prey)


func _is_out(fox: SpiritFox) -> bool:
	return _hunts.any(func(run: Dictionary) -> bool: return run.fox == fox)


func _tick_hunts(delta: float) -> void:
	for i in range(_hunts.size() - 1, -1, -1):
		var run := _hunts[i]
		run.left = float(run.left) - delta
		if float(run.left) > 0.0:
			continue
		_hunts.remove_at(i)
		if can_act() and is_instance_valid(run.prey) and not run.prey.is_dead:
			bite(run.prey)
