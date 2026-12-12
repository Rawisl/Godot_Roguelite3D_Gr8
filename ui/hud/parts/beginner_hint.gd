class_name BeginnerHint
extends TutorialHint
## The hint card of the beginner run: the look of the lessons' card, with the texts and keys of
## BeginnerSteps and one segment per chapter. Around the first fall it shows that instead of the
## step. Skip asks first, with the fight paused.

const CONFIRM_SCENE := preload("res://ui/screens/wood_confirm.tscn")

## Keys under each step, as TutorialHint.STEP_KEYS.
const KEYS := {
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
	_skip.text = tr(&"beginner.skip")
	_run = get_tree().get_first_node_in_group(BeginnerRun.GROUP) as BeginnerRun
	if _run == null:
		return
	_skip.pressed.connect(_ask_skip)
	_run.step_changed.connect(_refresh.unbind(1))
	_run.overlay_changed.connect(_refresh.unbind(1))
	_refresh()


func _refresh() -> void:
	show_step(_run.overlay if _run.overlay != BeginnerSteps.OFF else _run.step)


func show_step(step: StringName) -> void:
	visible = step != BeginnerSteps.OFF and step != BeginnerSteps.FREE
	_clear_stalls.call_deferred()
	if not visible:
		return
	_remind.visible = false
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
	_action.text = tr(StringName("beginner.%s.action" % step))
	var phone := PhoneInput.enabled
	_where.text = tr(StringName(("phone.beginner.%s" if phone else "beginner.%s.where") % step))
	var keys: Array = KEYS.get(step, [])
	_ringed_caps.clear()
	var chips := _keys.get_children()
	for i in chips.size():
		var chip := chips[i] as HBoxContainer
		chip.visible = i < keys.size()
		if not chip.visible:
			continue
		(chip.get_child(0).get_child(0) as Label).text = cap_text(keys[i][0])
		(chip.get_child(1) as Label).text = tr(keys[i][1])
		if is_key(keys[i][0]):
			_ringed_caps.append(chip.get_child(0) as Control)
	_key_box.visible = not phone and not keys.is_empty()


## A stall's window grows as its rows come in, so it is kept clear of the card for as long as it is
## open. The lessons' hand on the key caps is left out.
func _process(_delta: float) -> void:
	for panel in stall_panels:
		if visible and panel.visible:
			_clear_stall(panel)


func _ask_skip() -> void:
	var dialog := CONFIRM_SCENE.instantiate() as WoodConfirm
	if not ScreenManager.open_dialog(dialog):
		return
	TimeManager.request_pause(TimeManager.REASON_GUIDE)
	dialog.setup(&"beginner.skip_title", &"beginner.skip_body_late" if _run.is_late() else &"beginner.skip_body", &"beginner.skip_yes", &"beginner.skip_no")
	dialog.confirmed.connect(_run.skip)
	dialog.tree_exited.connect(TimeManager.release_pause.bind(TimeManager.REASON_GUIDE))
