class_name PassiveRunner
extends Node
## Plays the passive cards of the commander. Child of the commander, beside SkillRunner. For each passive card
## in a passive slot (one whose SkillData has a passive_effect script) it keeps one PassiveEffect child at the
## card's level, and passes it what the commander does: swings, sword hits, sword and skill hits, kills and
## skill casts. Cards are taken, levelled and removed through the same reward signals as the other cards.
## The cards' looks go through one PassiveCardFx child (fx): each swing it collects the cards' requests for the
## blade, and the cards add and take away their own lasting blade glows.
## A runner whose caster is another player's fox is a copy (CoopAllyFx): it hears nothing of this player's game, and
## what it holds and does is what the server says.

const PASSIVES: Array[SkillData] = [
	preload("res://data/skills/fourth_edge.tres"),
	preload("res://data/skills/aftershock.tres"),
	preload("res://data/skills/perfect_rhythm.tres"),
	preload("res://data/skills/frost_edge.tres"),
	preload("res://data/skills/corpse_blast.tres"),
	preload("res://data/skills/kill_streak.tres"),
	preload("res://data/skills/soul_harvest.tres"),
	preload("res://data/skills/spell_echo.tres"),
	preload("res://data/skills/spirit_charge.tres"),
	preload("res://data/skills/elemental_resonance.tres"),
]

## Passive cards the runner knows about. Tests may replace it.
var catalog: Array[SkillData] = PASSIVES.duplicate()
var caster: Node3D
var stat_block: StatBlock

var _effects: Dictionary[StringName, PassiveEffect] = {}
## The looks of every card.
var fx: PassiveCardFx


func _ready() -> void:
	fx = PassiveCardFx.new()
	fx.name = "PassiveCardFx"
	fx.caster = caster
	add_child(fx)
	set_physics_process(is_copy())
	if is_copy():
		return
	add_to_group(&"passive_runner")
	EventBus.run_started.connect(reset)
	EventBus.reward_picked.connect(_on_card_levelled)
	EventBus.skill_granted.connect(_on_skill_granted)
	EventBus.skill_removed.connect(_on_skill_removed)
	EventBus.commander_swing_started.connect(_on_swing_started)
	EventBus.commander_swing_struck.connect(_on_swing_struck)
	EventBus.commander_sword_hit.connect(_on_sword_hit)
	EventBus.commander_hit_landed.connect(_on_hit_landed)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.commander_died.connect(_on_commander_died)


func is_copy() -> bool:
	return SkillActor.is_shown_only(caster)


## A copy ticks its cards itself, so that all they do counts as the other player's.
func _physics_process(delta: float) -> void:
	for effect: PassiveEffect in _effects.values():
		if effect.has_method(&"_physics_process"):
			SkillActor.play(caster, Callable(effect, &"_physics_process").bind(delta))


## The held cards a co-op run tells the others of, as rows of [card, level, state] (CoopCards).
func shown_rows() -> Array:
	var rows: Array = []
	for card: StringName in CoopCards.CARDS:
		var effect := get_effect(card)
		if effect != null:
			rows.append([card, effect.level, effect.pack_state()])
	return rows


## A copy: the owner's card does move.
func show_move(card_id: StringName, move: StringName, args: Array) -> void:
	var effect := get_effect(card_id)
	if effect == null:
		return
	SkillActor.play(caster, func() -> void:
		fx.begin_swing()
		effect.callv(move, args)
		fx.apply_swing())


## A copy: the owner begins a plain swing, as the cards hear of it on the owner's machine.
func show_swing(swing: Dictionary) -> void:
	SkillActor.play(caster, _on_swing_started.bind(swing))


## A copy: the owner's sword hit unit.
func show_hit(unit: Node3D) -> void:
	for effect: PassiveEffect in _effects.values():
		SkillActor.play(caster, effect.on_copy_hit.bind(unit))


## A copy: the owner has killed.
func show_kill() -> void:
	for effect: PassiveEffect in _effects.values():
		SkillActor.play(caster, effect.on_copy_kill)


## Start of a run: no passive card.
func reset() -> void:
	for card_id in _effects.keys():
		remove_card(card_id)


## Puts the card at level, making its effect when it has none yet. Cards without a passive effect are ignored.
func set_card_level(card_id: StringName, new_level: int) -> void:
	if new_level <= 0:
		remove_card(card_id)
		return
	var data := _find(card_id)
	if data == null or data.passive_effect == null:
		return
	var effect: PassiveEffect = _effects.get(card_id)
	if effect == null:
		effect = data.passive_effect.new() as PassiveEffect
		if effect == null:
			push_warning("PassiveRunner: the passive_effect of '%s' is not a PassiveEffect" % card_id)
			return
		effect.runner = self
		effect.data = data
		effect.name = String(card_id).to_pascal_case()
		_effects[card_id] = effect
		add_child(effect)
		# Only now: a node turns its ticking on as it becomes ready.
		if is_copy():
			effect.set_physics_process(false)
	effect.level = new_level
	effect.on_level_changed()


func remove_card(card_id: StringName) -> void:
	var effect: PassiveEffect = _effects.get(card_id)
	if effect == null:
		return
	_effects.erase(card_id)
	effect.on_removed()
	# It lives until the end of the frame: without its runner a last tick or signal shows and does nothing any more.
	effect.set_physics_process(false)
	effect.runner = null
	effect.queue_free()


## The effect of a card in a passive slot, null when the card is not held.
func get_effect(card_id: StringName) -> PassiveEffect:
	return _effects.get(card_id)


func has_card(card_id: StringName) -> bool:
	return _effects.has(card_id)


## True when a held card keeps this blow off the commander.
func parries(info: DamageInfo) -> bool:
	for effect: PassiveEffect in _effects.values():
		if effect.on_blow(info):
			return true
	return false


func on_hit_dodged(info: DamageInfo) -> void:
	for effect: PassiveEffect in _effects.values():
		effect.on_dodged(info)


## True when a held card keeps an ill effect off the commander.
func blocks_debuff(from: Node3D) -> bool:
	for effect: PassiveEffect in _effects.values():
		if effect.on_debuff(from):
			return true
	return false


## True while a held card burns what the commander's kills would do in death.
static func cleanses_dead(tree: SceneTree) -> bool:
	var runner := tree.get_first_node_in_group(&"passive_runner") as PassiveRunner if tree != null else null
	if runner == null:
		return false
	for effect: PassiveEffect in runner._effects.values():
		if effect.cleanses():
			return true
	return false


func _find(card_id: StringName) -> SkillData:
	for data in catalog:
		if data != null and data.id == card_id:
			return data
	return null


func _on_card_levelled(card_id: StringName, _slot_kind: StringName, new_level: int) -> void:
	set_card_level(card_id, new_level)


func _on_skill_granted(card_id: StringName, _slot_kind: StringName, new_level: int, _slot_index: int) -> void:
	set_card_level(card_id, new_level)


func _on_skill_removed(card_id: StringName, _slot_kind: StringName) -> void:
	remove_card(card_id)


func _on_commander_died() -> void:
	for effect: PassiveEffect in _effects.values():
		effect.on_commander_died()
	fx.clear_effects()


func _on_swing_started(swing: Dictionary) -> void:
	if fx != null:
		fx.begin_swing()
	for effect: PassiveEffect in _effects.values():
		effect.on_swing_started(swing)
	if fx != null:
		fx.apply_swing()



func _on_swing_struck(combo_step: int, direction: Vector3) -> void:
	for effect: PassiveEffect in _effects.values():
		effect.on_swing_struck(combo_step, direction)


func _on_sword_hit(combo_step: int, direction: Vector3, targets: Array) -> void:
	for effect: PassiveEffect in _effects.values():
		effect.on_sword_hit(combo_step, direction, targets)


func _on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if info == null or info.is_passive or info.source != caster:
		return
	for effect: PassiveEffect in _effects.values():
		effect.on_hit_landed(target, info)


func _on_enemy_died(_enemy_type: StringName, _wave_label: int, _gold: int, _xp: float, _mithril: int, world_pos: Vector3,
		killer_source: StringName, _hit_by_commander: bool, _in_hazard: bool) -> void:
	if killer_source != &"HERO":
		return
	for effect: PassiveEffect in _effects.values():
		effect.on_enemy_killed(world_pos)


func _on_skill_cast(skill_id: StringName, _slot_index: int, _level: int, origin: Vector3, _radius: float) -> void:
	for effect: PassiveEffect in _effects.values():
		effect.on_skill_cast(skill_id, origin)
