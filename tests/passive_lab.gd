extends "res://tests/sword_lab.gd"
## Passive card lab. Run with F6. The sword lab with a panel for the ten passive cards: a card's button puts it on the
## commander and drops a few of the enemies it answers, which fight back and come again once they are all dead. One
## card at a time as in a run, or any number of them together. The panel says what the card does and counts what it dealt;
## the rows over the commander show its steps, as in a run.
## Some cards wait for something that may take long to come by itself, so each of those has a key: 1 casts the active
## skill in the slot, K fells the nearest enemy with a blow of the commander, J heals every enemy, L puts an ill effect
## on the commander, T drops the enemies again. The other keys are those of the sword lab; its swords are on the panel.

const CAVE := preload("res://levels/cave/cave_game.gd")
const INFERNO := preload("res://levels/inferno/inferno_game.gd")
const DARK_POINT := preload("res://levels/dark_point/dark_point_game.gd")
## Enough to fell anything the lab drops.
const FELLING_BLOW := 1000000.0
const HEAL := 500
## Game seconds after the last one died until they come again.
const RETURN_TIME := 1.5

## The cards the commander holds, the oldest first.
var _held: Array[StringName] = []
## The card whose text, enemies and numbers the panel shows.
var _shown: StringName = &""
var _kinds: Array[StringName] = []
var _card_hits := 0
var _card_damage := 0
var _card_last := 0
var _return_left := RETURN_TIME

@onready var _cards: HFlowContainer = %Cards
@onready var _together: CheckButton = %Together
@onready var _about: Label = %About
@onready var _kind_pick: OptionButton = %Kind
@onready var _come_again: CheckButton = %ComeAgain
@onready var _cast_pick: OptionButton = %CastPick


func _ready() -> void:
	super()
	_choose_sword(SWORDS.find(&"sword_base"))
	_set_cast(0)
	_choose_card(PassiveRunner.PASSIVES[0].id)


func _process(delta: float) -> void:
	super(delta)
	if get_tree().paused or not _come_again.button_pressed or _crowd.is_empty() or _crowd.any(_is_standing):
		_return_left = RETURN_TIME
		return
	_return_left -= delta
	if _return_left <= 0.0:
		_spawn_crowd()


#region Cards
## Takes the card, or puts it down when it is held together with others. The enemies it answers come with it.
func _choose_card(id: StringName) -> void:
	var runner := _commander.passive_runner as PassiveRunner
	if not _together.button_pressed:
		while not _held.is_empty():
			runner.remove_card(_held.pop_back())
	if _held.has(id):
		_held.erase(id)
		runner.remove_card(id)
	else:
		_held.append(id)
		runner.set_card_level(id, 1)
	for i in _cards.get_child_count():
		(_cards.get_child(i) as Button).set_pressed_no_signal(_held.has(PassiveRunner.PASSIVES[i].id))
	_announce_slots()
	if not _held.is_empty() and _shown != _held.back():
		_show_card(_held.back())


func _show_card(id: StringName) -> void:
	_shown = id
	_card_hits = 0
	_card_damage = 0
	_card_last = 0
	var data := PassiveRunner.PASSIVES[_index_of(id)]
	_about.text = UiFormat.plain(tr(data.description_key))
	_kinds = data.counters.filter(func(kind: StringName) -> bool: return _scene_of(kind) != null)
	_kind_pick.clear()
	for kind in _kinds:
		_kind_pick.add_item(tr(StringName("enemy.%s" % kind)))
	_spawn_crowd()


func _index_of(id: StringName) -> int:
	return PassiveRunner.PASSIVES.find_custom(func(data: SkillData) -> bool: return data.id == id)


## The slots on the screen show the active skill and the card taken last: a run has room for one.
func _announce_slots() -> void:
	var runner := _runner()
	# The tiers go first, as in a run, so that every ring has the colour of its tier.
	var tiers := {}
	for id: StringName in runner.state.active + _held:
		if id != &"":
			tiers[id] = SkillRunner.REWARD_CONFIG.tier_of(id)
	EventBus.skill_tiers_changed.emit(tiers)
	super()
	var levels := runner.state.levels.duplicate()
	var cards := _held.duplicate()
	cards.reverse()
	for id in cards:
		levels[id] = 1
	EventBus.skill_slots_changed.emit(runner.state.active.duplicate(), cards, levels)


## Counts what the shown card itself did, to whichever enemy.
func _count_card_hit(amount: int, info: DamageInfo) -> void:
	if info == null or not info.is_passive or info.cause != _shown:
		return
	_card_hits += 1
	_card_last = amount
	_card_damage += amount


func _on_dummy_damaged(amount: int, info: DamageInfo) -> void:
	super(amount, info)
	_count_card_hit(amount, info)


func _update_timer_label() -> void:
	super()
	var frozen := (_crowd + [_dummy]).filter(func(unit: Variant) -> bool: return _is_standing(unit) and unit.frozen_timer > 0.0)
	_numbers.text += "\nRiêng thẻ: %d lần, lần cuối %d, tổng %d. Đang đóng băng: %d quân" % [_card_hits, _card_last,
			_card_damage, frozen.size()]
#endregion


#region What the cards wait for
func _set_cast(index: int) -> void:
	var runner := _runner()
	var old := runner.get_skill_id(0)
	if old != &"":
		runner.remove_skill(old)
	runner.set_skill_slot(_skill_ids[index], 0, 1)
	_announce_slots()


func _fell_nearest() -> void:
	var near: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy != null and enemy != _dummy and _is_standing(enemy):
			near.append(enemy)
	if near.is_empty():
		return
	var from := _commander.global_position
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	near[0].take_damage(DamageInfo.outgoing(FELLING_BLOW, 1.0, Enums.DamageType.PHYSICAL, _commander, 0.0,
			from.direction_to(near[0].global_position)))


## The enemies lose half their HP first, so that there is something to heal.
func _heal_enemies() -> void:
	for unit: Enemy in _crowd.filter(_is_standing) + [_dummy]:
		if _is_standing(unit):
			unit.health.hp = mini(unit.health.hp, ceili(unit.health.max_hp * 0.5))
			unit.health.heal(HEAL)


func _harm_commander() -> void:
	_commander.apply_slow_status()


func _on_number_key(_index: int) -> void:
	pass  # 1 casts, as in a run


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_K:
			_fell_nearest()
		KEY_J:
			_heal_enemies()
		KEY_L:
			_harm_commander()
		KEY_T:
			_spawn_crowd()
#endregion


#region Panel
func _build_skill_rows() -> void:
	super()
	for i in PassiveRunner.PASSIVES.size():
		var button := _cards.get_child(i) as Button
		button.text = tr(PassiveRunner.PASSIVES[i].name_key)
		button.pressed.connect(_choose_card.bind(PassiveRunner.PASSIVES[i].id))
	_kind_pick.item_selected.connect(func(_index: int) -> void: _spawn_crowd())
	for data in SkillRunner.SKILLS:
		_cast_pick.add_item(tr(data.name_key))
	_cast_pick.item_selected.connect(_set_cast)
	(%Cast as Button).pressed.connect(func() -> void: _commander._try_skill(0))
	(%NoCooldown as CheckButton).toggled.connect(func(on: bool) -> void: _no_cooldown = on)
	(%Fell as Button).pressed.connect(_fell_nearest)
	(%Heal as Button).pressed.connect(_heal_enemies)
	(%Harm as Button).pressed.connect(_harm_commander)


## The areas of the cards are asked for under one name.
func _build_hit_rows() -> void:
	super()
	(%HitArea as CheckButton).toggled.connect(func(on: bool) -> void: _hit_on[&"passive"] = on)
#endregion


#region Enemies
func _spawn_crowd() -> void:
	_clear_summons()
	super()
	_return_left = RETURN_TIME
	for unit in _crowd:
		unit.health.damaged.connect(_count_card_hit)


func _crowd_scene() -> PackedScene:
	return _scene_of(_kinds[maxi(_kind_pick.selected, 0)]) if not _kinds.is_empty() else super()


## The unit of that kind, from whichever map sends it.
func _scene_of(kind: StringName) -> PackedScene:
	if CAVE.UNITS.has(kind) and not ResourceLoader.exists(ENEMY_SCENE % kind):
		return CAVE.UNITS[kind]
	if INFERNO.UNITS.has(kind):
		return INFERNO.UNITS[kind]
	if DARK_POINT.DEMONS.has(kind):
		return DARK_POINT.DEMONS[kind]
	return load(ENEMY_SCENE % kind) if ResourceLoader.exists(ENEMY_SCENE % kind) else null


func _is_standing(unit: Variant) -> bool:
	return is_instance_valid(unit) and not (unit as Enemy).is_dead and not (unit as Enemy).is_queued_for_deletion()
#endregion
