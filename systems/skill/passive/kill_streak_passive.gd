class_name KillStreakPassive
extends PassiveEffect
## Spirit Fox, the answer to what stands out of the sword's reach: `foxes` ghost foxes run rounds about the commander. They fight
## along: a hit of the commander's sword or active skills rouses them for `rouse_time` game seconds, and without another one
## in that time they go back to their rounds. While roused each may pounce on an enemy within `range` every `fox_rest` game seconds, one after the other with `hunt_time` between two of
## them, and bites for `bite_damage` percent of a sword hit. Units that shoot, hide or sit up high go first: it pulls a bat off its tower and a stalker off its
## pillar, and shows a hidden assassin. It stuns nobody. Each kill of the commander takes `kill_cut`
## seconds off the rest of every fox.
## Looks: SpiritFox, each grows brighter as its own hunt comes near, and is dim while not roused. One that has bitten is gone
## in a burst of fire and is back at the commander's side once it is rested. It shows no steps on the HUD.

## Metres a unit is dragged from where it held on, and the seconds that takes.
const DRAG := 3.0
const DRAG_TIME := 0.35

## Game seconds before another fox may go.
var wait := 0.0
## Game seconds the foxes still fight along, 0 while they only run their rounds.
var roused := 0.0
## Game seconds each fox still rests.
var _rests: Array[float] = []
var _foxes: Array[SpiritFox] = []
## Whose turn it is.
var _next := 0
## Foxes on their way: {fox, prey (untyped: it may be freed meanwhile), left (seconds until the bite)}.
var _hunts: Array[Dictionary] = []


func on_level_changed() -> void:
	var who := caster()
	if not _foxes.is_empty() or who == null or who.get_parent() == null:
		return
	for i in int(value(&"foxes")):
		var fox := SpiritFox.new()
		fox.master = who
		fox.mates = _foxes
		fox.step_ahead(i, int(value(&"foxes")))
		_foxes.append(fox)
		# The first round comes in turn too.
		_rests.append(value(&"fox_rest"))
		add_child(fox)


## Also a swing a shield took whole: it hit all the same.
func on_sword_hit(_combo_step: int, _direction: Vector3, _targets: Array) -> void:
	rouse()


## What still burns or freezes from an earlier hit is no new one.
func on_hit_landed(_target: Node3D, info: DamageInfo) -> void:
	if not info.is_dot:
		rouse()


func rouse() -> void:
	roused = value(&"rouse_time")


func on_enemy_killed(_world_pos: Vector3) -> void:
	for i in _rests.size():
		_rests[i] = maxf(0.0, _rests[i] - value(&"kill_cut"))


## Whether the foxes fight along: a copy glows and dims with the owner's.
func pack_state() -> Array[int]:
	return [int(roused > 0.0)]


func follow_state(state: Array) -> void:
	# It counts nothing down by itself.
	roused = INF if state[0] != 0 else 0.0


func on_copy_kill() -> void:
	on_enemy_killed(Vector3.ZERO)


func on_commander_died() -> void:
	_hunts.clear()
	roused = 0.0


func on_removed() -> void:
	super()
	for fox in _foxes:
		fox.queue_free()
	_foxes.clear()
	_rests.clear()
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
	tell(&"hunt", [prey])
	if prey == null or _foxes.is_empty():
		return
	var turn := _next
	if is_copy():
		# The moves may arrive closer together than they were made: the next fox that is at home goes.
		turn = -1
		for i in _foxes.size():
			if not _is_out(_foxes[(_next + i) % _foxes.size()]):
				turn = (_next + i) % _foxes.size()
				break
		if turn < 0:
			return
	wait = value(&"hunt_time")
	var fox := _foxes[turn]
	_rests[turn] = value(&"fox_rest")
	_next = (turn + 1) % _foxes.size()
	_hunts.append({"fox": fox, "prey": prey, "left": fox.pounce(prey)})
	sound(&"assassin_dash", caster().global_position)


func bite(prey: Enemy) -> void:
	var way := way_to(prey)
	var countered := is_hard_to_reach(prey)
	if prey.net_link == null and not is_copy():
		prey.reveal()
	prey.take_damage(sword_hit_info(value(&"bite_damage"), way))
	if not prey.is_dead and prey.bring_down():
		prey.apply_skill_slide(-way * DRAG, DRAG_TIME, true)
	var look := fx()
	if look != null:
		look.fox_bite(prey.global_position + Vector3.UP, way)
	if countered:
		counter_foe(prey)
	sound(&"sword_hit_bone", prey.global_position)


func _physics_process(delta: float) -> void:
	if caster() == null or data == null or _foxes.is_empty():
		return
	_tick_hunts(delta)
	wait = maxf(0.0, wait - delta)
	roused = maxf(0.0, roused - delta)
	for i in _foxes.size():
		_rests[i] = maxf(0.0, _rests[i] - delta)
		_foxes[i].charge = 1.0 - _rests[i] / maxf(value(&"fox_rest"), 0.001) if roused > 0.0 else 0.0
		_foxes[i].rested = _rests[i] <= 0.0
	if roused <= 0.0 or wait > 0.0 or _rests[_next] > 0.0 or _is_out(_foxes[_next]):
		return
	var prey := pick_prey()
	if prey != null:
		hunt(prey)


func _is_out(fox: SpiritFox) -> bool:
	return fox.is_vanishing() or _hunts.any(func(run: Dictionary) -> bool: return run.fox == fox)


func _tick_hunts(delta: float) -> void:
	for i in range(_hunts.size() - 1, -1, -1):
		var run := _hunts[i]
		run.left = float(run.left) - delta
		if float(run.left) > 0.0:
			continue
		_hunts.remove_at(i)
		# The copy still shows the bite of a unit whose death has arrived first.
		if can_act() and is_instance_valid(run.prey) and (is_copy() or not run.prey.is_dead):
			bite(run.prey)
