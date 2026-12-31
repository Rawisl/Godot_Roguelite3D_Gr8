class_name PassiveEffect
extends Node
## Base of a passive card's behaviour. PassiveRunner keeps one child of this kind for each passive card in
## a passive slot, sets its level, and calls the hooks below for what the commander does. A card overrides
## only the hooks it needs. Child of the runner, so it ticks on game time and holds while paused.
## In a co-op run the same card also runs as a copy on the other players' machines (CoopCards): a function that shows
## something begins with tell(), and no card connects to EventBus outside listen() or plays a sound but through sound().

var runner: PassiveRunner
var data: SkillData
var level: int = 1


func _ready() -> void:
	if not is_copy():
		listen()


## Where a card connects to EventBus. A copy must not hear this player's game.
func listen() -> void:
	pass


## Whether this card only shows what another player's does.
func is_copy() -> bool:
	return SkillActor.is_shown_only(caster())


## Has the other players' copies of this card do the same: move is the function this line stands in, args all it takes.
func tell(move: StringName, args: Array) -> void:
	if not is_copy() and data != null:
		CoopMode.tell_card(data.id, move, args)


## What the card has gathered, as CoopCards says it goes to the copies.
func pack_state() -> Array[int]:
	return []


## A copy: what the owner's card holds now.
func follow_state(_state: Array) -> void:
	pass


## A copy: the owner has killed an enemy.
func on_copy_kill() -> void:
	pass


## A copy: a plain swing of the owner has hit unit. Once for each unit of a swing.
func on_copy_hit(_unit: Node3D) -> void:
	pass


## A sound of the card at a point. Another player's is heard only from near.
func sound(id: StringName, at: Vector3) -> void:
	if SkillActor.is_heard(caster()):
		EventBus.sfx_requested.emit(id, at, -1)


## The card answered what target was about to do or had up. A copy cannot know: it is told where (counter).
func counter_foe(target: Node3D) -> void:
	if not is_copy() and is_instance_valid(target) and target.is_inside_tree():
		counter(target.global_position)


## The sign of that answer, over the point (PassiveCardFx.counter_at).
func counter(point: Vector3) -> void:
	tell(&"counter", [point])
	var look := fx()
	if look != null:
		look.counter_at(point)


## The card's balance value at its level.
func value(key: StringName) -> float:
	return data.get_value(key, level) if data != null else 0.0


func caster() -> Node3D:
	return runner.caster if runner != null else null


func stat_block() -> StatBlock:
	return runner.stat_block if runner != null else null


## The looks of the passive cards, null outside a runner.
func fx() -> PassiveCardFx:
	return runner.fx if runner != null else null


## False while the commander is down or in the fortress quarter, where it can neither fight nor be hurt: a card then
## finds nobody to act on by itself.
func can_act() -> bool:
	var who := caster()
	return who != null and who.get(&"is_dead") != true \
			and not (who.has_method(&"is_untouchable") and bool(who.call(&"is_untouchable")))


## The card was taken or went up a level (level is already set).
func on_level_changed() -> void:
	pass


## The card left its slot or the run ended: undo whatever it still holds (stat sources, nodes). What every card may
## show goes here: its blade glow, its things round the commander, its steps on the HUD. Overrides call super().
func on_removed() -> void:
	var look := fx()
	if look == null:
		return
	look.clear_aura_source(data.id)
	look.props.clear(data.id)
	look.tell_steps(data.id, 0, 0, -1.0, Color.WHITE)


## The commander died: drop the hits still to come.
func on_commander_died() -> void:
	pass


## A plain sword swing begins (EventBus.commander_swing_started).
func on_swing_started(_swing: Dictionary) -> void:
	pass


## The blade of a plain swing lands, hit or miss (EventBus.commander_swing_struck). A swing cut before that never
## gets here, so what a card sends out with the blade belongs here and not on a timer from the swing's start.
func on_swing_struck(_combo_step: int, _direction: Vector3) -> void:
	pass


## A plain swing hit at least one enemy (EventBus.commander_sword_hit).
func on_sword_hit(_combo_step: int, _direction: Vector3, _targets: Array) -> void:
	pass


## A sword or skill hit of the commander took HP off an enemy. Never called for a passive card's own hits.
func on_hit_landed(_target: Node3D, _info: DamageInfo) -> void:
	pass


## The commander killed an enemy at world_pos.
func on_enemy_killed(_world_pos: Vector3) -> void:
	pass


## The commander cast an active skill.
func on_skill_cast(_skill_id: StringName, _origin: Vector3) -> void:
	pass


## A blow reached the commander and is about to land. True keeps it off whole.
func on_blow(_info: DamageInfo) -> bool:
	return false


## A blow went through the commander's dodge.
func on_dodged(_info: DamageInfo) -> void:
	pass


## An ill effect is about to take hold of the commander; from is who did it, or null. True keeps it off.
func on_debuff(_from: Node3D) -> bool:
	return false


## True while the enemies the commander kills lose what they do in death.
func cleanses() -> bool:
	return false


## Live enemies that can be fought within radius of the commander over the floor, whatever their height, nearest first;
## with which (Enemy -> bool) only those it is true for. None while the commander cannot act.
func foes_near(radius: float, which := Callable()) -> Array[Enemy]:
	var found: Array[Enemy] = []
	# A copy picks nobody by itself.
	if is_copy() or not can_act() or not is_inside_tree():
		return found
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy != null and not enemy.is_ally and enemy.can_be_targeted() and flat_gap(enemy) <= radius \
				and (not which.is_valid() or bool(which.call(enemy))):
			found.append(enemy)
	found.sort_custom(func(a: Enemy, b: Enemy) -> bool: return flat_gap(a) < flat_gap(b))
	return found


## Those of foes_near something may pick by itself: none hidden in the dark.
func seen_foes(radius: float, which := Callable()) -> Array[Enemy]:
	return foes_near(radius, which).filter(func(enemy: Enemy) -> bool: return Enemy.is_seen(enemy))


func flat_gap(node: Node3D) -> float:
	var to := node.global_position - caster().global_position
	return Vector2(to.x, to.z).length()


## The way over the floor from the commander to node; forward when they stand in the same place.
func way_to(node: Node3D) -> Vector3:
	var way := node.global_position - caster().global_position
	way.y = 0.0
	return way.normalized() if not way.is_zero_approx() else Vector3.FORWARD


## A hit of percent of the commander's Attack (100 = one plain sword hit), with the sword's type and the
## bonuses of the basic attack. Marked as a passive hit so no card reacts to it.
func sword_hit_info(percent: float, direction: Vector3) -> DamageInfo:
	var who := caster()
	var raw := DamageInfo.attack_of(who)
	var dealt := 1.0
	var type := Enums.DamageType.PHYSICAL
	if is_instance_valid(who):
		if who.has_method(&"get_sword_dealt_mult"):
			dealt = float(who.call(&"get_sword_dealt_mult"))
		if who.has_method(&"get_sword_damage_type"):
			type = who.call(&"get_sword_damage_type")
	var info := DamageInfo.outgoing(raw * percent / 100.0, dealt, type, who, 0.0, direction)
	return _mark(info)


## A hit of percent of the commander's Attack, raised like an active skill's hit (skill damage
## bonus, weapon, level). Marked as a passive hit.
func skill_hit_info(percent: float, type: Enums.DamageType, direction: Vector3) -> DamageInfo:
	var block := stat_block()
	var mult := block.get_dealt_mult(&"skill_damage") if block != null else 1.0
	return _mark(DamageInfo.skill_hit(percent, mult, type, caster(), direction))


## A hit worth amount before the target's resist, from the commander. Marked as a passive hit.
func flat_hit_info(amount: float, type: Enums.DamageType, direction: Vector3) -> DamageInfo:
	return _mark(DamageInfo.outgoing(amount, 1.0, type, caster(), 0.0, direction))


## Deals info to every enemy round centre, in hit order. Each gets its own copy. Those whose instance id is in spared are
## left out. Returns the enemies hit.
func hit_circle(centre: Vector3, radius: float, info: DamageInfo, spared: Dictionary[int, bool] = {}) -> Array[Node3D]:
	var hit := PassiveFx.enemies_round(caster(), centre, radius)
	if not spared.is_empty():
		hit = hit.filter(func(enemy: Node3D) -> bool: return not spared.has(enemy.get_instance_id()))
	for enemy in hit:
		var each := _copy(info)
		var away := enemy.global_position - centre
		away.y = 0.0
		if not away.is_zero_approx():
			each.hit_direction = away.normalized()
		enemy.call(&"take_damage", each)
	return hit


func _mark(info: DamageInfo) -> DamageInfo:
	info.is_passive = true
	# Not a sword hit: no hit stop, no slash spark, no poise.
	info.is_skill = true
	return info.caused_by(data.id if data != null else &"")


func _copy(info: DamageInfo) -> DamageInfo:
	var each := DamageInfo.outgoing(info.raw, info.dealt_mult, info.damage_type, info.source, info.knockback_force,
			info.hit_direction, info.is_dot)
	each.is_passive = info.is_passive
	each.is_skill = info.is_skill
	each.is_area = info.is_area
	each.heavy_number = info.heavy_number
	each.guard_break = info.guard_break
	return each.caused_by(info.cause)
