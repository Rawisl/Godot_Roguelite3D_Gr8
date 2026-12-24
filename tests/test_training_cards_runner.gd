extends Node
## The training room offers only the active skills the account has a card of. Passive skills and weapons do not come from chests.
## Run headless: godot --headless --path . res://tests/test_training_cards_runner.tscn


class MemorySaveRepository extends SaveRepository:
	func has_data() -> bool: return false
	func load_data() -> Dictionary:
		last_error = ERR_FILE_NOT_FOUND
		return {}
	func save_data(_envelope: Dictionary) -> Error: return OK


var _passed := 0
var _failed := 0
var _rewards: RewardService
var _hud: TrainingHud


func _ready() -> void:
	var real_repo := SaveManager.repository
	var real_data := SaveManager.data.duplicate(true)
	var real_can_write := SaveManager.can_write
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	_rewards = RewardService.new()
	_rewards.pool = load("res://data/config/reward_pool.tres")
	add_child(_rewards)
	_hud = (load("res://ui/training/training_hud.tscn") as PackedScene).instantiate()
	add_child(_hud)
	await get_tree().process_frame
	_test_new_account()
	_test_after_a_chest()
	_hud._close_all()
	SaveManager.set_repository(real_repo)
	SaveManager.data = real_data
	SaveManager.can_write = real_can_write
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _test_new_account() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	_hud._open_board()
	var wrong: Array[StringName] = []
	for data in _hud._cards(SkillData.Kind.ACTIVE):
		var owned := SkillCollection.owned_cards(meta).any(func(id: StringName) -> bool: return SkillCard.skill_of(id) == data.id)
		if _button(data.id).disabled == owned:
			wrong.append(data.id)
	_check(wrong.is_empty(), "a skill is off exactly when the account has no card of it (wrong: %s)" % [wrong])
	_check(_button(&"fox_fire").disabled and _button(&"fox_fire").text.contains(tr(&"training.locked")), "the button that is off says where the card comes from")
	var passives := _hud._passive_grid.get_children()
	_check(not passives.is_empty() and passives.all(func(cell: Node) -> bool: return not (cell.get_child(0) as Button).disabled), "every passive skill can be tried")


func _test_after_a_chest() -> void:
	var data := _rewards.find_card_data(&"arcane_lance")
	var low := _rewards.config.tier_of(data.id)
	_check(_button(data.id).disabled, "the skill is off before the chest")
	SkillCollection.unlock(SaveManager.get_section(SaveManager.META), SkillCard.make_id(data.id, low))
	_hud._fill_board()
	_check(not _button(data.id).disabled, "its card from a chest opens the skill")
	_hud._ask_tier(data, 1)
	_hud._on_tier(0)
	_hud._on_slot(0)
	_check(_rewards.state.active[0] == data.id and _rewards.state.get_tier(data.id) == low, "the picked card goes into the slot at its tier")


func _button(skill_id: StringName) -> Button:
	var cards := _hud._cards(SkillData.Kind.ACTIVE)
	for i in cards.size():
		if cards[i].id == skill_id:
			return _hud._active_grid.get_child(i).get_child(0) as Button
	return null


func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("  [%s] %s" % ["PASS" if ok else "FAIL", what])
