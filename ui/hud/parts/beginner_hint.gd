class_name BeginnerHint
extends TutorialHint
## Runs keep the chapter progress, instructions and shortcuts together.
## Replays use a compact card because FirstAction already explains each step.
## Keys under each step, as TutorialHint.STEP_KEYS.
const KEYS := {
	BeginnerSteps.VIEW: [[&"view_toggle", &"tutorial.key.camera"]],
	BeginnerSteps.VIEW_BACK: [[&"view_toggle", &"tutorial.key.camera"]],
	BeginnerSteps.LURE: [[&"battle_cry", &"tutorial.key.battle_cry"]],
	BeginnerSteps.MOVE: [[[&"move_up", &"move_left", &"move_down", &"move_right"], &"tutorial.key.move"]],
	BeginnerSteps.BUILD_ARROW: [[&"tutorial.key.mouse", &"tutorial.key.select_slot"]],
	BeginnerSteps.BUILD_CANNON: [[&"tutorial.key.mouse", &"tutorial.key.select_slot"]],
	BeginnerSteps.BUILD_REST: [[&"tutorial.key.mouse", &"tutorial.key.select_slot"]],
	BeginnerSteps.LEAVE_TOWN: [[&"interact", &"beginner.key.leave"]],
	BeginnerSteps.DASH: [[&"dodge", &"tutorial.key.dodge"]],
	BeginnerSteps.ATTACK: [[&"tutorial.key.mouse", &"tutorial.key.attack"], [&"dodge", &"tutorial.key.dodge"]],
	BeginnerSteps.CARD_SKILL: [[&"tutorial.key.mouse", &"tutorial.key.pick_card"]],
	BeginnerSteps.CARD_TOWER: [[&"tutorial.key.mouse", &"tutorial.key.pick_card"]],
	BeginnerSteps.CARD_PASSIVE: [[&"tutorial.key.mouse", &"tutorial.key.pick_card"]],
	BeginnerSteps.CHARACTER: [[&"character_status", &"tutorial.key.character"]],
	BeginnerSteps.ENTER_TOWN: [[&"interact", &"tutorial.key.enter"]],
	BeginnerSteps.BUY_POTIONS: [[&"interact", &"tutorial.key.stall"]],
	BeginnerSteps.BUY_SCROLL: [[&"interact", &"tutorial.key.stall"]],
	BeginnerSteps.DRINK: [[TownSupplies.ACTION_POTION, &"tutorial.key.potion"]],
	BeginnerSteps.DEFEND_OUT: [[&"interact", &"beginner.key.leave"]],
	BeginnerSteps.TAUNT: [[&"battle_cry", &"tutorial.key.battle_cry"], [&"tutorial.key.mouse", &"tutorial.key.attack"]],
	BeginnerSteps.CAST: [[&"skill_1", &"tutorial.key.skills"]],
	BeginnerSteps.CLEAR_SIEGE: [[&"tutorial.key.mouse", &"tutorial.key.attack"], [&"skill_1", &"tutorial.key.skills"]],
	BeginnerSteps.GO_REPAIR: [[[&"move_up", &"move_left", &"move_down", &"move_right"], &"tutorial.key.move"]],
	BeginnerSteps.REPAIR: [[&"emergency_repair", &"tutorial.key.repair"]],
	BeginnerSteps.READ_SCROLL: [[TownSupplies.ACTION_SCROLL, &"tutorial.key.scroll"]],
	BeginnerSteps.FULL_REPAIR: [[&"interact", &"tutorial.key.stall"], [&"tutorial.key.mouse", &"tutorial.key.buy"]],
	BeginnerSteps.LEAVE_AGAIN: [[&"interact", &"beginner.key.leave"]],
	BeginnerSteps.WHEEL_SWAP: [[&"weapon_swap", &"beginner.key.hold_swap"]],
	BeginnerSteps.TAP_SWAP: [[&"weapon_swap", &"beginner.key.tap_swap"]],
	BeginnerSteps.LOOT_TOWN: [[&"interact", &"tutorial.key.enter"]],
	BeginnerSteps.SMITHY: [[&"tutorial.key.mouse", &"tutorial.key.repair_all"]],
	BeginnerSteps.CARD_MORE: [[&"tutorial.key.mouse", &"tutorial.key.pick_card"]],
	BeginnerSteps.SPEED_UP: [[&"tutorial.key.mouse", &"tutorial.key.speed"]],
	BeginnerSteps.SPEED_DOWN: [[&"tutorial.key.mouse", &"tutorial.key.speed"]],
	BeginnerSteps.CALL_WAVE: [[&"tutorial.key.mouse", &"beginner.key.call_wave"]],
	BeginnerSteps.SWAP_CANCEL: [[&"tutorial.key.mouse", &"beginner.key.back_out"]],
	BeginnerSteps.SWAP_AGAIN: [[&"tutorial.key.mouse", &"tutorial.key.pick_card"]],
	BeginnerSteps.SWAP_PICK: [[&"tutorial.key.mouse", &"beginner.key.give_up"]],
	BeginnerSteps.REVIVE_PICK: [[[&"skill_1", &"skill_2", &"skill_3"], &"beginner.key.pick_buff"]],
	BeginnerSteps.REVIVE_BUFF: [[&"interact", &"beginner.key.leave"]],
}

var _run: BeginnerRun


func _ready() -> void:
	super()
	# The card belongs to the beginner run alone; the lessons have their own.
	if _service != null:
		_skip.pressed.disconnect(_service.skip)
		_service.step_changed.disconnect(show_step)
		_service.reminded.disconnect(_on_reminded)
		_service = null
	_skip.hide()
	_run = get_tree().get_first_node_in_group(BeginnerRun.GROUP) as BeginnerRun
	if _run == null:
		return
	if not _run.practice.is_empty():
		_title.get_parent().hide()
		_dots.hide()
		_where.hide()
		_keys.columns = 1
	_run.step_changed.connect(_refresh.unbind(1))
	_run.overlay_changed.connect(_refresh.unbind(1))
	_refresh()


func _refresh() -> void:
	show_step(_run.overlay if _run.overlay != BeginnerSteps.OFF else _run.step)


func show_step(step: StringName) -> void:
	visible = step not in [BeginnerSteps.OFF, BeginnerSteps.FREE, BeginnerSteps.DRINK_PAUSE, BeginnerSteps.LURE_APPROACH]
	if step == BeginnerSteps.VIEW_BACK and _run.practice == &"combat":
		visible = false
	_clear_stalls.call_deferred()
	if not visible:
		return
	_remind.visible = false
	if _run.practice.is_empty():
		_show_chapter(step)
		_where.text = where_text(step, _run)
	_action.text = tr(&"practice.swap.short") if step == BeginnerSteps.SWAP_AGAIN and _run.practice == &"skills" else action_text(step, _run)
	var keys: Array = KEYS.get(step, [])
	match step:
		BeginnerSteps.BUY_SCROLL:
			if _run.practice == &"trade":
				keys = [[&"tutorial.key.mouse", &"tutorial.key.buy"]]
		BeginnerSteps.SECOND_DRINK:
			keys = KEYS[BeginnerSteps.DRINK]
		BeginnerSteps.USE_KIT:
			keys = [[&"tutorial.key.mouse", &"tutorial.key.repair_all"]]
		BeginnerSteps.LURE_WAIT:
			keys = KEYS[BeginnerSteps.MOVE]
		BeginnerSteps.COUNTDOWN:
			if _run.practice == &"combat":
				keys = KEYS[BeginnerSteps.CALL_WAVE]
		BeginnerSteps.WAIT_ENEMY:
			if _run.practice == &"combat":
				keys = [[&"tutorial.key.mouse", &"tutorial.key.attack"]]
	_ringed_caps.clear()
	var chips := _keys.get_children()
	for i in chips.size():
		var chip := chips[i] as HBoxContainer
		chip.visible = i < keys.size()
		if not chip.visible:
			continue
		(chip.get_child(0).get_child(0) as Label).text = cap_text(keys[i][0])
		(chip.get_child(1) as Label).text = tr(keys[i][1])
		if not _run.practice.is_empty() or is_key(keys[i][0]):
			_ringed_caps.append(chip.get_child(0) as Control)
	_key_box.visible = not PhoneInput.enabled and not keys.is_empty()
	if not _run.practice.is_empty():
		reset_size.call_deferred()


func _show_chapter(step: StringName) -> void:
	_title.text = tr(&"beginner.title_late" if _run.is_late() else &"beginner.title")
	var chapter := -1 if _run.is_late() else BeginnerSteps.chapter_of(step)
	_step.visible = chapter >= 0
	_step.text = UiFormat.tr_fmt(&"tutorial.step", {"n": chapter + 1, "total": BeginnerSteps.CHAPTERS.size()})
	var dots := _dots.get_children()
	for i in dots.size():
		var dot := dots[i] as Panel
		dot.visible = chapter >= 0 and i < BeginnerSteps.CHAPTERS.size()
		var box := (dot.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
		box.bg_color = DOT_DONE if i < chapter else (DOT_NOW if i == chapter else DOT_WAIT)
		dot.add_theme_stylebox_override(&"panel", box)


func _process(_delta: float) -> void:
	if _run != null and not _run.practice.is_empty():
		_update_key_marks(visible and _key_box.visible and not TimeManager.is_paused, false)
	for panel in stall_panels:
		if visible and panel.visible:
			_clear_stall(panel)


static func action_text(step: StringName, run: BeginnerRun) -> String:
	if run.practice == &"combat" and step in [BeginnerSteps.WHEEL_SWAP, BeginnerSteps.TAP_SWAP]:
		return TranslationServer.translate(&"practice.wheel.title" if step == BeginnerSteps.WHEEL_SWAP else &"practice.quick_swap.title")
	if run.practice == &"combat" and step == BeginnerSteps.COUNTDOWN:
		return TranslationServer.translate(&"practice.early.title")
	if run.practice == &"combat" and step == BeginnerSteps.WAIT_ENEMY:
		step = BeginnerSteps.ATTACK
	if step == BeginnerSteps.SWAP_AGAIN and run.practice == &"skills":
		return TranslationServer.translate(&"practice.swap.title")
	if step == BeginnerSteps.CAST and run.practice == &"skills":
		return TranslationServer.translate(&"practice.cast.title")
	if not run.practice.is_empty() and step in [BeginnerSteps.BUY_POTIONS, BeginnerSteps.DRINK, BeginnerSteps.READ_SCROLL, BeginnerSteps.CARD_MORE]:
		return TranslationServer.translate("practice.%s.action" % step)
	return TranslationServer.translate("beginner.%s.action" % step)


static func where_text(step: StringName, run: BeginnerRun) -> String:
	if run.practice == &"combat" and step in [BeginnerSteps.WHEEL_SWAP, BeginnerSteps.TAP_SWAP]:
		var prefix := "practice.wheel" if step == BeginnerSteps.WHEEL_SWAP else "practice.quick_swap"
		return TranslationServer.translate(prefix + (".phone" if PhoneInput.enabled else ".body"))
	if run.practice == &"combat" and step == BeginnerSteps.COUNTDOWN:
		return TranslationServer.translate(&"practice.early.phone" if PhoneInput.enabled else &"practice.early.body")
	if run.practice == &"combat" and step == BeginnerSteps.WAIT_ENEMY:
		step = BeginnerSteps.ATTACK
	if run.practice == &"skills":
		if step == BeginnerSteps.SWAP_AGAIN:
			return TranslationServer.translate(&"practice.swap.phone" if PhoneInput.enabled else &"practice.swap.body")
		if step == BeginnerSteps.CAST:
			return TranslationServer.translate(&"practice.cast.phone" if PhoneInput.enabled else &"practice.cast.body")
	if run.practice == &"trade" and step == BeginnerSteps.FULL_REPAIR:
		return TranslationServer.translate(&"practice.kit.phone" if PhoneInput.enabled else &"practice.kit.buy")
	if not run.practice.is_empty():
		if PhoneInput.enabled and step == BeginnerSteps.BUY_SCROLL:
			return TranslationServer.translate(&"practice.buy_scroll.phone")
		if step in [BeginnerSteps.DASH, BeginnerSteps.ATTACK, BeginnerSteps.BUY_POTIONS, BeginnerSteps.DRINK,
				BeginnerSteps.READ_SCROLL, BeginnerSteps.SMITHY, BeginnerSteps.CARD_MORE]:
			return TranslationServer.translate(("practice.%s.phone" if PhoneInput.enabled else "practice.%s.where") % step)
	return TranslationServer.translate(("phone.beginner.%s" if PhoneInput.enabled else "beginner.%s.where") % step)
