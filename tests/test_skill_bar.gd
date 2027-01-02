extends Node
## Skill bar, XP bar, Aura icon, weapon slot and weapon panel with fake EventBus signals and a real
## RunState. Press F6 on this scene: the checks below run first and print a summary, then the keys
## replay each step by hand.
## 1: fill the skill slots. 2: start the skill cooldowns.
## 4: commander kill XP. 5: tower-only kill XP. A: Aura on / off. W: gain the next weapon.
## O: click the weapon slot. S: switch PREP / COMBAT. C: Chain Lightning cooldown.
## V: open / close character status. R: new run.

const SKILL_IDS: Array[StringName] = [&"whirlwind", &"sword_wave", &"firebomb"]
const WEAPON_IDS: Array[StringName] = [&"frost", &"chain_lightning", &"burn", &"rampage", &"swift"]

var _passed := 0
var _failed := 0
var _aura := false
var _prep := true
var _xp := 0.0
var _level := 0
var _pending := 0
var _next_weapon := 0

@onready var _run_state: RunState = $"../RunState"

func _ready() -> void:
	# Keys must work while the game is paused, as the HUD does.
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await _run_checks()
	_new_run()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_fill_slots()
		KEY_2:
			EventBus.skill_cooldown_changed.emit(&"skill_1", 6.0, 6.0)
			EventBus.skill_cooldown_changed.emit(&"skill_2", 3.0, 8.0)
		KEY_4:
			_gain_xp(2.0, true)
		KEY_5:
			_gain_xp(1.0, false)
		KEY_A:
			_aura = not _aura
			EventBus.aura_changed.emit(_aura)
		KEY_W:
			_gain_next_weapon()
		KEY_O:
			_slot().pressed.emit()
		KEY_S:
			_prep = not _prep
			EventBus.state_changed.emit(&"PREP" if _prep else &"COMBAT", GameState.wave_state)
		KEY_C:
			EventBus.skill_cooldown_changed.emit(RunState.SWAP_COOLDOWN_ID, 5.0, 5.0)
		KEY_R:
			_new_run()

func _new_run() -> void:
	_aura = false
	_prep = true
	_xp = 0.0
	_level = 0
	_pending = 0
	_next_weapon = 0
	_run_state.owned_weapons = [RunState.BASE_WEAPON]
	_run_state.equipped_weapon = RunState.BASE_WEAPON
	_run_state.weapon_swap_cd = 0.0
	EventBus.run_started.emit()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.xp_changed.emit(0.0, 0, _to_next(0), 0)

func _fill_slots() -> void:
	EventBus.skill_tiers_changed.emit({&"whirlwind": 2, &"sword_wave": 0, &"sharpness": 3})
	EventBus.skill_slots_changed.emit([&"whirlwind", &"sword_wave", &""], [&"sharpness", &"", &""],
		{&"whirlwind": 1, &"sword_wave": 1, &"sharpness": 1})

## A small stand-in for XpTracker: xp_gained first, level ups, then xp_changed.
func _gain_xp(amount: float, from_commander: bool) -> void:
	EventBus.xp_gained.emit(amount, from_commander)
	_xp += amount
	while _xp >= _to_next(_level):
		_xp -= _to_next(_level)
		_level += 1
		_pending += 1
		EventBus.level_up.emit(_level, _pending)
	EventBus.xp_changed.emit(_xp, _level, _to_next(_level), _pending)

func _to_next(level: int) -> float:
	return 5.0 + 4.0 * level

## Same path as a boss drop once RunState sends weapon_gained.
func _gain_next_weapon() -> void:
	if _next_weapon >= WEAPON_IDS.size():
		return
	var id := WEAPON_IDS[_next_weapon]
	_next_weapon += 1
	_run_state.grant_weapon(id)
	EventBus.weapon_gained.emit(id)

func _cells(row: String) -> Array:
	return get_tree().root.find_child(row, true, false).get_children()

func _slot() -> WeaponSlot:
	return get_tree().root.find_child("WeaponSlot", true, false) as WeaponSlot

func _panel() -> WeaponPanel:
	return get_tree().root.find_child("WeaponPanel", true, false) as WeaponPanel


func _run_checks() -> void:
	_new_run()
	var active := _cells("ActiveRow")
	var passive := _cells("PassiveRow")
	_check(active.size() == 3 and passive.size() == GameConfig.skill_slots_passive, "three active slots and the one for a passive skill")
	var first := active[0] as SkillCell
	_check(first.skill == null and not (first.get_node("%Frame") as Control).visible, "new run: slots are empty (dashed frame)")
	_check((first.get_node("%KeyLabel") as Label).text == "1", "first active slot shows key 1 from the InputMap")
	_check(not (passive[0].get_node("%KeyCap") as Control).visible, "passive slots have no key")

	_fill_slots()
	_check(first.skill != null and first.skill.id == &"whirlwind" and first.level == 1, "slot 1 holds Whirlwind level 1")
	_check((active[1] as SkillCell).level == 1 and (active[2] as SkillCell).skill == null, "slot 2 is filled, slot 3 still empty")
	_check((passive[0] as SkillCell).skill != null and (passive[0] as SkillCell).skill.id == &"sharpness", "passive slot 1 holds Sharpness")
	var square := passive[0] as SkillCell
	_check(first.tooltip_text == tr(&"skill.whirlwind.name"), "the tooltip has the name alone")
	var round_icon := first.get_node("%Icon") as TextureRect
	var round_ring := round_icon.material as ShaderMaterial
	_check(round_icon.visible and round_icon.texture == TierRing.plain_icon(first.skill, first.tier), "a round slot shows the plain icon of its tier")
	_check(round_ring != null and int(round_ring.get_shader_parameter(&"tier")) == 2, "a round slot draws the ring of its skill's tier")
	var square_ring := square.get_node("%Icon").material as ShaderMaterial
	_check(square_ring != null and int(square_ring.get_shader_parameter(&"tier")) == 3, "a passive slot draws the ring of its tier")
	_check(round_ring != square_ring and int((active[1].get_node("%Icon").material as ShaderMaterial).get_shader_parameter(&"tier")) == 0,
		"each slot keeps its own tier")

	EventBus.skill_slots_changed.emit([&"", &"blade_tempest", &""], [], {&"blade_tempest": 1})
	var tempest := active[1] as SkillCell
	_check(tempest.skill != null and tempest.skill.id == &"blade_tempest" and tempest.level == 1, "Blade Tempest shows in its slot")
	_check(tempest.charge_most == 0 and tempest.get_node_or_null("Charges") != null, "a skill with no charges shows no dots")
	EventBus.skill_slots_changed.emit([&"", &"star_chart", &""], [], {&"star_chart": 1})
	var chart := active[1] as SkillCell
	EventBus.skill_charges_changed.emit(&"star_chart", 2, 4)
	_check(chart.skill != null and chart.skill.id == &"star_chart" and chart.charges == 2 and chart.charge_most == 4,
		"the slot holding Star Chart shows 2 of 4 charge dots")
	_check(first.charge_most == 0 and (active[2] as SkillCell).charge_most == 0, "the other slots show none")
	EventBus.skill_slots_changed.emit([&"star_chart", &"", &""], [], {&"star_chart": 1})
	_check(active[1].charge_most == 0, "a slot that no longer holds the skill drops its dots")
	EventBus.skill_charges_changed.emit(&"star_chart", 0, 0)
	_check(not chart._shows_number(), "Star Chart shows its charges as dots")
	EventBus.skill_slots_changed.emit([&"", &"ice_lotus", &""], [], {&"ice_lotus": 1})
	var lotus := active[1] as SkillCell
	EventBus.skill_charges_changed.emit(&"ice_lotus", 3, 3)
	await get_tree().process_frame
	_check(lotus.skill != null and lotus.skill.id == &"ice_lotus" and lotus._shows_number() and lotus.charges == 3 and lotus.charge_most == 3,
		"the slot holding Ice Lotus shows its 3 charges as a number in a round badge")
	_check(lotus.BADGE_FONT.resource_path.ends_with("BeVietnamPro-Bold.ttf"), "the number is drawn in Be Vietnam Pro")
	EventBus.skill_charges_changed.emit(&"ice_lotus", 0, 0)
	_fill_slots()

	EventBus.skill_cooldown_changed.emit(&"skill_1", 6.0, 6.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(first.cooldown_left() > 5.0 and (first.get_node("%CooldownLabel") as Label).text == "6", "cooldown wedge and seconds on slot 1")
	_check((active[1] as SkillCell).cooldown_left() == 0.0, "slot 2 has no cooldown")
	_check(SkillRound.format_seconds(5.0) == "5" and SkillRound.format_seconds(2.4) == "2.4", "whole seconds above 3, tenths below")
	first.start_cooldown(2.4, 6.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check((first.get_node("%CooldownLabel") as Label).text.contains("."), "a short wait shows tenths on the slot")

	_check(not first.locked, "Frontline: active slots are not locked")

	var xp_bar := get_tree().root.find_child("XpBar", true, false)
	var fill := xp_bar.get_node("%XpFill") as XpFill
	# No easing and no held full turn, so the checks do not spend the run's frames waiting.
	fill.follow_rate = 100000.0
	xp_bar.set(&"level_fill_time", 0.0)
	_gain_xp(2.0, true)
	_gain_xp(1.0, false)
	await _settle_xp()
	_check(is_equal_approx(fill.ratio, 0.6), "XP from commander and tower kills fills one ring: 3 out of 5")
	_gain_xp(3.0, true)
	await _settle_xp()
	_check((xp_bar.get_node("%LevelLabel") as Label).text == "1", "level up shows level 1")
	_check(is_equal_approx(fill.ratio * _to_next(1), 1.0), "carried XP keeps adding up to the new level's XP")
	EventBus.xp_changed.emit(4.0, 1, 9.0, 1)
	await _settle_xp()
	_check(is_equal_approx(fill.ratio * 9.0, 4.0), "XP without xp_gained still fills the bar")

	var aura := get_tree().root.find_child("AuraBadge", true, false) as Control
	EventBus.aura_changed.emit(true)
	_check(aura.visible and aura.tooltip_text != "", "Aura icon shows with its tooltip")
	EventBus.aura_changed.emit(false)
	_check(not aura.visible, "Aura icon hides")

	var sheet := get_tree().root.find_child("CharacterPanel", true, false) as Control
	_check(first.is_visible_in_tree() and (passive[0] as SkillCell).is_visible_in_tree(), "the active skills and the passive one appear during play")
	_press_key(KEY_V)
	var mirrored := sheet.find_child("ActiveRow", true, false)
	_check(mirrored.get_child_count() == 3 and (mirrored.get_child(0) as SkillCell).skill == first.skill, "sheet mirrors the three active slots")
	_check(sheet.visible and (passive[0] as SkillCell).is_visible_in_tree() and _slot().is_visible_in_tree(), "V opens passives and weapon")
	_press_key(KEY_ESCAPE)
	_check(not sheet.visible and first.is_visible_in_tree(), "Escape closes status, active slots stay")
	_press_key(KEY_V)

	var slot := _slot()
	var count := slot.get_node("%CountLabel") as Label
	_check((slot.get_node("%NameLabel") as Label).text == tr(&"weapon.sword_base.name"), "weapon slot starts with the base sword")
	_check(count.text == UiFormat.tr_fmt(&"hud.weapon.count", {"value": 1, "max": 6}), "weapon count 1/6")
	_check((slot.get_node("%Icon") as Control).visible and not (slot.get_node("%Placeholder") as Control).visible,
		"the base sword shows its icon")
	_gain_next_weapon()
	_check(count.text == UiFormat.tr_fmt(&"hud.weapon.count", {"value": 2, "max": 6}), "weapon gained: 2/6")

	var panel := _panel()
	slot.pressed.emit()
	_check(panel.visible, "PREP: clicking the slot opens the weapon panel")
	var rows := panel.get_node("%Rows").get_children()
	var base_row := rows[0] as WeaponRow
	var frost_row := rows[1] as WeaponRow
	var chain_row := rows[2] as WeaponRow
	_check(base_row.button_pressed and not frost_row.button_pressed, "base sword row marked as in use")
	_check(chain_row.disabled and (chain_row.get_node("%EffectLabel") as Label).text == tr(&"panel.weapon.locked"), "weapon not owned: locked, dropped by a boss")
	_check((frost_row.get_node("%EffectLabel") as Label).text.contains("20%"), "Frost row shows its numbers from the .tres")
	_check((frost_row.get_node("%RangeLabel") as Label).text.contains("3.0") or (frost_row.get_node("%RangeLabel") as Label).text.contains("2.97"), "Frost row shows its own reach")
	_check(not (frost_row.get_node("%Placeholder") as Control).visible, "panel rows show the weapon icon next to the name")
	await get_tree().process_frame
	_check(base_row.has_focus(), "picker focuses equipped weapon")
	_press_key(KEY_RIGHT)
	_check(frost_row.has_focus(), "Right focuses the next owned weapon")
	_press_key(KEY_ENTER)
	_check(_run_state.equipped_weapon == &"frost", "picking Frost equips it in RunState")
	_check((slot.get_node("%NameLabel") as Label).text == tr(&"weapon.frost.name"), "slot follows weapon_equipped")
	_check(frost_row.button_pressed and not base_row.button_pressed, "Frost row now marked as in use")

	var widths := rows.map(func(r: Control) -> float: return r.custom_minimum_size.x)
	_check(widths.all(func(w: float) -> bool: return is_equal_approx(w, widths[0])), "panel rows share one width")
	await get_tree().process_frame
	for row in rows:
		var inner := (row as Control).get_node("Row") as Control
		_check(inner.get_combined_minimum_size().x + 32.0 <= (row as Control).size.x + 0.5,
			"row text fits: " + ((row as Control).get_node("%NameLabel") as Label).text)
	EventBus.weapon_equipped.emit(&"swift")
	await get_tree().process_frame
	var swift_row := rows.back() as WeaponRow
	var effect := swift_row.get_node("%EffectLabel") as Label
	_check(effect.get_global_rect().end.y <= swift_row.get_global_rect().end.y + 0.5,
		"equipped weapon description stays inside its row")
	_check(panel.size.x >= 800 and get_tree().paused, "weapon picker opens as a paused modal")
	var slot_row := slot.get_node("Row") as Control
	_check(slot_row.get_combined_minimum_size().x + 28.0 <= slot.size.x + 0.5, "longest weapon name fits the HUD slot")
	EventBus.weapon_equipped.emit(&"frost")

	_press_key(KEY_B)
	_check(panel.visible and get_tree().paused, "slot wheel key leaves the picker open")
	(panel.get_node("%CloseButton") as Button).pressed.emit()
	_check(not panel.visible and sheet.visible and not get_tree().paused, "close button returns to the character sheet and resumes play")
	slot.pressed.emit()
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_check(panel.visible, "leaving PREP keeps the panel open: weapons change at any time")
	_check(not slot.disabled and slot.tooltip_text == tr(&"hud.weapon.change_tip"), "COMBAT: slot stays usable")
	slot.pressed.emit()
	_check(panel.visible, "COMBAT: clicking the slot opens the panel")
	_check(not _run_state.equip_weapon(&"sword_base"), "RunState refuses a change during the swap cooldown")
	_check(base_row.disabled and (panel.get_node("%Hint") as Label).visible, "cooldown: rows read only, the hint says why")
	(get_tree().root.find_child("PanelHost", true, false) as PanelHost).close_all()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)

	_gain_next_weapon()
	_run_state.weapon_swap_cd = 0.0
	slot.pressed.emit()
	chain_row.pressed.emit()
	# process_frame comes before _process, so wait one more for the ring to redraw.
	await get_tree().process_frame
	await get_tree().process_frame
	var sweep := slot.get_node("%Sweep") as CooldownSweep
	_check(_run_state.equipped_weapon == &"chain_lightning" and sweep.ratio > 0.9, "the ring runs down the wait before the next change")
	slot.pressed.emit()
	_press_key(KEY_V)
	_check(panel.visible, "V leaves the weapon picker open")
	_run_state.weapon_swap_cd = 0.0
	base_row.pressed.emit()
	frost_row.pressed.emit()
	_check(panel.visible and _run_state.equipped_weapon == &"sword_base", "a pick equips at once, the next one waits for the cooldown")
	_run_state.weapon_swap_cd = 0.0
	frost_row.pressed.emit()
	_check(panel.visible and _run_state.equipped_weapon == &"frost", "after the cooldown the pick equips")
	_press_key(KEY_ESCAPE)
	_check(not panel.visible and sheet.visible and not get_tree().paused, "Esc returns to the character sheet and resumes play")
	_press_key(KEY_ESCAPE)
	_check(not sheet.visible, "second Esc closes the character sheet")

	EventBus.run_started.emit()
	_check(first.is_visible_in_tree() and not sheet.visible, "new run shows only active slots")
	_check(first.skill == null and count.text == UiFormat.tr_fmt(&"hud.weapon.count", {"value": 1, "max": 6}), "new run clears slots and weapons")
	(get_tree().root.find_child("PanelHost", true, false) as PanelHost).close_all()
	await _check_details(sheet)
	await _check_phone_touch()
	print("test_skill_bar: %d passed, %d failed" % [_passed, _failed])

## A click on a filled cell of the character sheet opens the details of the skill; every way of closing them lets the
## run go on.
func _check_details(sheet: Control) -> void:
	_new_run()
	_fill_slots()
	_press_key(KEY_V)
	await _settle_xp()
	var row := sheet.find_child("SheetSkills", true, false).find_child("ActiveRow", true, false)
	var cell := row.get_child(0) as SkillCell
	var other := row.get_child(1) as SkillCell
	var passive := sheet.find_child("PassiveRow", true, false).get_child(0) as SkillCell
	var hud_cell := _cells("ActiveRow")[0] as SkillCell
	_check(cell.tooltip_text == tr(&"skill.whirlwind.name"), "the tooltip in the sheet has the name alone")
	cell.set_locked(true)
	_check(cell.tooltip_text == tr(&"skill.whirlwind.name") + "\n" + tr(cell.lock_tip), "a locked one adds its reason")
	cell.set_locked(false)
	var round_cell := preload("res://ui/hud/parts/skill_round.tscn").instantiate() as SkillCell
	add_child(round_cell)
	round_cell.set_skill(cell.skill, 1)
	_check(round_cell.tooltip_text == tr(&"skill.whirlwind.name"), "the round button too")
	var mark := round_cell.get_node(^"%LockMark") as Control
	_check(not mark.visible, "no padlock on a skill that is free")
	round_cell.start_cooldown(5.0, 5.0)
	round_cell.set_locked(true)
	await get_tree().process_frame
	_check(mark.visible and mark.size.x > round_cell.size.x * 0.5 and not (round_cell.get_node(^"%CooldownLabel") as Control).visible,
			"a locked one shows a large padlock alone, without the seconds under it")
	round_cell.free()

	await _click(cell)
	var detail: SkillDetailPanel = sheet._detail
	_check(is_instance_valid(detail) and detail._name.text.to_lower() == tr(&"skill.whirlwind.name").to_lower() and sheet.visible,
			"a click opens the details over the sheet")
	_check(get_tree().paused and TimeManager.has_pause_reason(TimeManager.REASON_SKILL_DETAIL), "and the run stands still")
	_check(not detail.upgrade_button.visible and not detail.bar.visible and not detail._shards.visible, "nothing to upgrade")
	_check(not _detail_text(detail).contains("›"), "and no numbers of a next level")
	_press_key(KEY_ESCAPE)
	await _closed()
	_check(sheet.visible and _resumed(), "Escape closes the details, not the sheet, and the run goes on")

	await _click_at(cell, cell.size * 0.5, cell.size * 3.0)
	_check(not is_instance_valid(sheet._detail), "a release outside the cell opens nothing")
	await _click(row.get_child(2) as SkillCell)
	_check(not is_instance_valid(sheet._detail), "an empty cell opens nothing")
	await _click(hud_cell)
	_check(not is_instance_valid(sheet._detail), "nor does a cell of the HUD bar")

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	for way: String in ["dim", "button", "close_all"]:
		await _click(cell)
		match way:
			"dim":
				sheet._detail._on_dim_input(press)
			"button":
				sheet._detail.close_button.pressed.emit()
			"close_all":
				ScreenManager.close_all_dialogs()
		await _closed()
		_check(sheet.visible and _resumed(), "closed by %s: the run goes on" % way)
	for way: String in ["commander_died", "hazard_trial_entered", "run_started"]:
		if not sheet.visible:
			_press_key(KEY_V)
			await _settle_xp()
		_fill_slots()
		await _click(cell)
		_check(is_instance_valid(sheet._detail), "open before %s" % way)
		match way:
			"commander_died":
				EventBus.commander_died.emit()
			"hazard_trial_entered":
				EventBus.hazard_trial_entered.emit(5, [])
			"run_started":
				EventBus.run_started.emit()
		await _closed()
		_check(not sheet.visible and _resumed(), "%s closes it with the sheet and the run goes on" % way)
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)

	_fill_slots()
	_press_key(KEY_V)
	await _settle_xp()
	TimeManager.request_pause(TimeManager.REASON_USER)
	await _click(cell)
	_check(not is_instance_valid(sheet._detail), "another pause: a click opens nothing")
	TimeManager.release_pause(TimeManager.REASON_USER)
	var blocker := Control.new()
	ScreenManager.open_dialog(blocker)
	await _click(cell)
	_check(not is_instance_valid(sheet._detail) and not TimeManager.has_pause_reason(TimeManager.REASON_SKILL_DETAIL),
			"another dialog up: nothing opens and no pause is left")
	ScreenManager.close_all_dialogs()
	await _closed()
	_release(cell, cell.size * 0.5, cell.size * 0.5)
	_release(other, other.size * 0.5, other.size * 0.5)
	await _settle_xp()
	_check(ScreenManager.find_children("*", "SkillDetailPanel", false, false).size() <= 1 and is_instance_valid(sheet._detail)
			and sheet._detail._name.text.to_lower() == tr(&"skill.whirlwind.name").to_lower(), "two clicks in one frame open one panel")
	TimeManager.request_pause(TimeManager.REASON_USER)
	ScreenManager.close_all_dialogs()
	await _closed()
	_check(get_tree().paused, "closing it leaves another pause in place")
	TimeManager.release_pause(TimeManager.REASON_USER)

	EventBus.skill_slots_changed.emit([&"whirlwind", &"sword_wave", &""], [&"aftershock", &"", &""],
			{&"whirlwind": 1, &"sword_wave": 1, &"aftershock": 1})
	await _click(passive)
	var tags := _detail_text(sheet._detail)
	_check(tags.contains(tr(&"reward.slots.passive")) and not tags.contains(tr(&"detail.cooldown").get_slice("{", 0)),
			"a passive card says so and has no cooldown")
	ScreenManager.close_all_dialogs()
	await _closed()

	var held := SkillDetailPanel.new()
	add_child(held)
	held.show_held(cell.skill, 2, 3)
	await _settle_xp()
	var high := not cell.skill.single_tier and 2 > SkillRunner.REWARD_CONFIG.tier_of(cell.skill.id)
	var boosted := SkillCollection.CONFIG.boost(cell.skill, 3)
	var text := _detail_text(held)
	var found := 0
	var wanted := 0
	for key: StringName in SkillDetailPanel.DAMAGE_KEYS:
		if not cell.skill.values.has(key) or (key in cell.skill.high_only_values and not high):
			continue
		wanted += 1
		found += int(text.contains(held._with_unit(key, held._shown_value(key, boosted, 2, 3, high))))
	_check(held._level.text.contains("III") and wanted > 0 and found == wanted,
			"tier and meta level of the run: level III and %d of %d damage numbers" % [found, wanted])
	held.free()

	var was_phone := PhoneInput.enabled
	PhoneInput.enabled = true
	await _click(cell)
	_check(is_instance_valid(sheet._detail)
			and get_viewport().get_visible_rect().encloses(sheet._detail._panel.get_global_rect()), "on a phone the panel fits the view")
	PhoneInput.enabled = was_phone
	ScreenManager.close_all_dialogs()
	await _closed()
	var host := get_tree().root.find_child("PanelHost", true, false) as PanelHost
	await _click(cell)
	var parent := sheet.get_parent()
	parent.remove_child(sheet)
	await _closed()
	_check(_resumed(), "the sheet leaving the tree closes the details")
	parent.add_child(sheet)
	host.close_all()


## Real touches on the phone HUD, through the drawer that scrolls: a tap opens the details, also right after they were
## closed, and a swipe over a cell opens nothing.
func _check_phone_touch() -> void:
	var was_phone := PhoneInput.enabled
	PhoneInput.enabled = true
	get_parent().get_node(^"Hud").free()
	var hud: Node = preload("res://ui/hud/hud.tscn").instantiate()
	hud.name = "Hud"
	get_parent().add_child(hud)
	for i in 3:
		await get_tree().process_frame
	_new_run()
	_fill_slots()
	var drawer := get_tree().get_first_node_in_group(&"reward_drawer") as RewardTray
	drawer.expand()
	for i in 20:
		await get_tree().process_frame
	var was_open := drawer.opened
	_press_key(KEY_V)
	for i in 20:
		await get_tree().process_frame
	var sheet := hud.find_child("CharacterPanel", true, false) as Control
	_check(was_open and sheet.visible and not drawer.opened, "phone: the commander's sheet shuts the drawer of the cards, which lay over its skills")
	var cell := sheet.find_child("SheetSkills", true, false).find_child("ActiveRow", true, false).get_child(0) as SkillCell
	var at := cell.get_global_transform_with_canvas() * (cell.size * 0.5)
	at = get_viewport().get_final_transform() * at
	for attempt: String in ["a tap", "a tap right after closing"]:
		await _touch(at, true)
		await _touch(at, false)
		await _until_true(func() -> bool: return is_instance_valid(sheet._detail))
		var opened: bool = sheet.visible and is_instance_valid(sheet._detail)
		_check(opened, "phone: %s opens the details" % attempt)
		if not opened:
			_print_phone_state(hud, sheet)
		ScreenManager.close_all_dialogs()
		await _until_true(func() -> bool: return _resumed() and not is_instance_valid(sheet._detail))
	await _touch(at, true)
	for step in 4:
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = at + Vector2(0.0, -30.0 * (step + 1))
		drag.relative = Vector2(0.0, -30.0)
		Input.parse_input_event(drag)
		Input.flush_buffered_events()
		await get_tree().process_frame
	# Back over the cell before the release: only the swipe itself keeps the details shut.
	var back := InputEventScreenDrag.new()
	back.index = 0
	back.position = at
	back.relative = Vector2(0.0, 120.0)
	Input.parse_input_event(back)
	Input.flush_buffered_events()
	await get_tree().process_frame
	await _touch(at, false)
	await _closed()
	_check(sheet.visible and not is_instance_valid(sheet._detail), "phone: a swipe over the cell opens nothing")
	(hud.find_child("PanelHost", true, false) as PanelHost).close_all()
	PhoneInput.enabled = was_phone


## Waits up to 60 frames for check to hold.
func _until_true(check: Callable) -> void:
	for frame in 60:
		if check.call():
			return
		await get_tree().process_frame


## What could have eaten a tap, printed when one opens nothing.
func _print_phone_state(hud: Node, sheet: Control) -> void:
	var controls := hud.find_children("*", "", true, false).filter(func(node: Node) -> bool:
		return node.get_script() == preload("res://ui/mobile/phone_controls.gd"))
	print("    sheet %s, paused %s, dialog %s, suppress_mouse %s, scroll_finger %s" % [sheet.visible, TimeManager.is_paused,
			ScreenManager.has_dialog(), controls[0]._suppress_mouse if controls else "?",
			controls[0]._scroll_finger if controls else "?"])


func _touch(at: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = at
	touch.pressed = pressed
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _click(cell: SkillCell) -> void:
	await _click_at(cell, cell.size * 0.5, cell.size * 0.5)


func _click_at(cell: SkillCell, down: Vector2, up: Vector2) -> void:
	_release(cell, down, up)
	await _settle_xp()


## A press and a release handed to the cell, without waiting for what follows.
func _release(cell: SkillCell, down: Vector2, up: Vector2) -> void:
	for pressed: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.position = down if pressed else up
		cell._gui_input(button)


func _closed() -> void:
	for i in 3:
		await get_tree().process_frame


func _resumed() -> bool:
	return not get_tree().paused and not ScreenManager.has_dialog() \
			and not TimeManager.has_pause_reason(TimeManager.REASON_SKILL_DETAIL)


## Every line of the panel's text, tags included.
func _detail_text(panel: SkillDetailPanel) -> String:
	var lines := PackedStringArray()
	for node in panel._text.find_children("*", "", true, false):
		if node is Label:
			lines.append((node as Label).text)
		elif node is RichTextLabel:
			lines.append((node as RichTextLabel).text)
	return "\n".join(lines)


## Lets the XP ring and a level up catch up.
func _settle_xp() -> void:
	for i in 3:
		await get_tree().process_frame

func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		print("  [FAIL] ", label)


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	get_viewport().push_input(event)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event)
