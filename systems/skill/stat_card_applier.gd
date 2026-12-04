class_name StatCardApplier
extends Node
## Writes picked cards into a StatBlock. Listens to EventBus.reward_picked while inside the tree.

signal applied(card_id: StringName)

@export var table: StatCardTable

var stat_block: StatBlock
## While true (the commander is in the Hazard Trial room) a reward pick waits here instead of
## changing anything, so the copy in the room keeps what it took in. Turning it off applies the
## waiting picks in order, onto the state restored outside the room.
var hold_picks := false:
	set(value):
		hold_picks = value
		if not value:
			var waiting := _held.duplicate()
			_held.clear()
			for apply: Callable in waiting:
				apply.call()
var _held: Array[Callable] = []


func _ready() -> void:
	if table == null:
		push_warning("StatCardApplier has no card table, picked cards will have no effect")
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.skill_granted.connect(_on_skill_granted)
	EventBus.skill_removed.connect(_on_skill_removed)


func apply_pick(card_id: StringName, new_level: int) -> void:
	if stat_block == null or table == null:
		return
	var entries := table.entries_for(card_id)
	if entries.is_empty():
		return
	# Setting a source again overwrites it, so there is no clear step that listeners could observe.
	for entry in entries:
		var value := entry.card.get_value(entry.stat_key, new_level)
		if entry.kind == StatCardEntry.Kind.ADD:
			stat_block.set_add(entry.stat_key, card_id, value)
		else:
			stat_block.set_mul(entry.stat_key, card_id, value)
	applied.emit(card_id)


func _on_reward_picked(card_id: StringName, _slot_kind: StringName, new_level: int) -> void:
	if hold_picks:
		_held.append(apply_pick.bind(card_id, new_level))
		return
	apply_pick(card_id, new_level)


func _on_skill_granted(card_id: StringName, _slot_kind: StringName, new_level: int, _slot_index: int) -> void:
	if hold_picks:
		_held.append(apply_pick.bind(card_id, new_level))
		return
	apply_pick(card_id, new_level)


## A card pushed out of its slot stops giving its bonus.
func _on_skill_removed(card_id: StringName, _slot_kind: StringName) -> void:
	if hold_picks:
		_held.append(_on_skill_removed.bind(card_id, _slot_kind))
		return
	if stat_block != null:
		stat_block.clear_source(card_id)
