class_name FirstAction
extends CenterCard
## Present the current objective without changing the run. Replays own their extra lessons.
const S := preload("res://systems/tutorial/beginner_steps.gd")
const FOES := [&"normal", &"elite", &"boss"]
const PORTRAITS := [
	preload("res://art/cards/portraits/grunt.png"),
	preload("res://art/cards/portraits/grunt.png"),
	preload("res://art/cards/portraits/bulwark.png"),
]
const ICONS := {
	S.BUILD_ARROW: preload("res://art/icons/arrow_icon.png"),
	S.BUILD_CANNON: preload("res://art/icons/cannon_icon.png"),
	S.DRINK: preload("res://art/icons/ui/potion_icon.svg"),
	S.BUY_SCROLL: preload("res://art/icons/ui/scroll_icon.svg"),
	S.READ_SCROLL: preload("res://art/icons/ui/scroll_icon.svg"),
	S.SMITHY: preload("res://art/icons/ui/anvil_icon.svg"),
	S.GO_REPAIR: preload("res://art/icons/fortress_icon.png"),
	S.REPAIR: preload("res://art/icons/emergency_repair_icon.png"),
	S.FULL_REPAIR: TownStallPanel.ITEM_ICONS[TownSupplies.FULL_REPAIR],
	&"gold": preload("res://art/icons/gold_icon.png"),
	&"mithril": preload("res://art/icons/mithril_icon.png"),
	S.VISIT_SMITHY: preload("res://art/icons/ui/anvil_icon.svg"),
	S.ATTACK: preload("res://art/icons/frontline_mode_icon.png"),
}
@export var supplies_bar: SuppliesBar
var _run: BeginnerRun
var _flight: Control
var _seen := {}
var _pending: Array[int] = []
var _custom_art := &""
var _showing_note := false
var _portrait := TextureRect.new()
var _health := ProgressBar.new()
var _emphasis := RichTextLabel.new()
var _preview := Control.new()
## The commander's HP bar, as on the HUD, on the card about more potions.
var _hero_bar := (preload("res://ui/hud/parts/commander_status.tscn") as PackedScene).instantiate() as Control
var _hero_bar_box := Control.new()
const HERO_BAR_SCALE := 0.9
const SKILLS := [
	preload("res://art/icons/skills/firebomb_icon.png"),
	preload("res://art/icons/skills/blade_rain_icon.png"),
	preload("res://art/icons/skills/sword_wave_icon.png"),
]
@onready var _rows := %Rows as VBoxContainer
@onready var _lead := %Lead as Label


func _ready() -> void:
	super()
	_run = BeginnerRun.find(get_tree())
	if _run == null:
		set_process(false)
		# Built with the node but only added to it for the beginner run; otherwise they would stay
		# behind, out of the tree, once this panel goes.
		for part in [_portrait, _health, _emphasis, _preview, _hero_bar, _hero_bar_box]:
			part.free()
		return
	%Steps.hide()
	_lead.custom_minimum_size.x = 1000
	_lead.add_theme_font_size_override(&"font_size", 30 if PhoneInput.enabled else 27)
	%Title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Title.add_theme_font_size_override(&"font_size", 46)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size.y = 155
	_health.theme_type_variation = &"EnemyBar"
	_health.show_percentage = false
	_health.value = 70
	_health.custom_minimum_size = Vector2(168, 16)
	_health.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rows.add_child(_health)
	_rows.move_child(_health, _lead.get_index())
	_rows.add_child(_portrait)
	_rows.move_child(_portrait, _lead.get_index())
	# The avatar hangs out past the bar's left and top edges, so the box holds both.
	var avatar := _hero_bar.get_node(^"%Avatar") as Control
	var drawn := Rect2(Vector2.ZERO, _hero_bar.custom_minimum_size).merge(
			Rect2(avatar.position, avatar.size))
	_hero_bar_box.custom_minimum_size = drawn.size * HERO_BAR_SCALE
	_hero_bar_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hero_bar_box.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_hero_bar_box.add_child(_hero_bar)
	_hero_bar.scale = Vector2.ONE * HERO_BAR_SCALE
	_hero_bar.position = -drawn.position * HERO_BAR_SCALE
	_rows.add_child(_hero_bar_box)
	_rows.move_child(_hero_bar_box, _lead.get_index())
	_hero_bar_box.hide()
	_portrait.draw.connect(_draw_art)
	_portrait.add_child(_preview)
	_preview.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_preview.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_emphasis.bbcode_enabled = true
	_emphasis.fit_content = true
	_emphasis.scroll_active = false
	_emphasis.custom_minimum_size.x = _lead.custom_minimum_size.x
	_emphasis.add_theme_font_override(&"normal_font", _lead.get_theme_font(&"font"))
	_emphasis.add_theme_font_size_override(&"normal_font_size", _lead.get_theme_font_size(&"font_size"))
	_emphasis.add_theme_color_override(&"default_color", _lead.get_theme_color(&"font_color"))
	_rows.add_child(_emphasis)
	_rows.move_child(_emphasis, _lead.get_index())
	_emphasis.hide()
	_button.text = tr(&"practice.go")
	closed.connect(_resume)
	_run.step_changed.connect(_changed)
	_run.overlay_changed.connect(_changed)
	if _run.practice == &"combat":
		EventBus.enemy_spawned.connect(_enemy)
	EventBus.run_ended.connect(_stop.unbind(2))
	set_process(false)


func _resume() -> void:
	if _showing_note:
		_showing_note = false
		_run.acknowledge_notice()


func _art(key: StringName, image: Texture2D = null) -> void:
	_custom_art = key
	_lead.show()
	_emphasis.hide()
	_hero_bar_box.visible = key == &"more_potions"
	_preview.visible = key == S.CARD_MORE
	if _preview.visible:
		_show_card_preview()
	_portrait.texture = image if image != null else ICONS.get(key)
	_portrait.visible = _portrait.texture != null or key in [S.BUY_POTIONS, S.CARD_MORE, &"afford", &"prepare", &"stock", &"elite"]
	_portrait.queue_redraw()


## Use the actual offers in the drawer, with the central card above its neighbours.
func _show_card_preview() -> void:
	for child in _preview.get_children():
		child.queue_free()
	var cards := _run.stage.rewards().get_current_offer()
	# Same order as the icons above: firebomb left, rain right, sword wave in front.
	for i: int in [1, 2, 0]:
		if i >= cards.size():
			continue
		var card := RewardTray.CARD_SCENE.instantiate() as RewardCard
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2.ZERO
		_preview.add_child(card)
		card.size = RewardTray.CARD_SIZE
		card.show_card(cards[i])
		card.set_price(int(cards[i].get("price", 0)), true)
		card.pivot_offset = card.size * 0.5
		card.position = Vector2([0, -89, 89][i], 0.0) - card.pivot_offset
		card.scale = Vector2.ONE * (0.34 if i == 0 else 0.29)


## The potion, then the scroll while it is in the game.
func _supply_count() -> int:
	return 2 if GameConfig.recall_scroll_enabled else 1


func _supply_rect(index: int) -> Rect2:
	var left := -68 if _supply_count() == 1 else -155 + index * 175
	return Rect2(_portrait.size * 0.5 + Vector2(left, -68), Vector2(136, 136))


## The card and the inventory are on different canvas layers. Use the live slot
## positions so the same animation lands next to HP on phones and bottom right on PC.
func _flight_rect(index: int, progress: float) -> Rect2:
	var slot := supplies_bar.get_slot(TownSupplies.POTION if index == 0 else TownSupplies.SCROLL)
	var icon := slot.get_node(^"Icon") as Control
	var to_layer := _flight.get_global_transform_with_canvas().affine_inverse()
	var start := to_layer * _portrait.get_global_transform_with_canvas() * _supply_rect(index)
	var end := to_layer * icon.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, icon.size)
	var at := smoothstep(0.0, 1.0, progress)
	var size_now := start.size.lerp(end.size, at)
	var center := start.get_center().lerp(end.get_center(), at)
	# Approach the phone slots from below so the potion never flies through the scroll.
	var bend := Vector2(-135, 25) if PhoneInput.enabled else Vector2(0, -105 + 65 * index)
	center += bend * sin(PI * at)
	return Rect2(center - size_now * 0.5, size_now)


func _draw_flight() -> void:
	var progress := _run.supply_flight_progress()
	for i in _supply_count():
		var rect := _flight_rect(i, progress)
		var glow := sin(PI * progress)
		_flight.draw_circle(rect.get_center(), rect.size.x * 0.62, Color(0.19, 0.1, 0.04, 0.62 * glow))
		_flight.draw_circle(rect.get_center(), rect.size.x * 0.62, Color(1, 0.79, 0.32, glow), false, 3.0, true)
		_flight.draw_texture_rect(ICONS[S.DRINK if i == 0 else S.READ_SCROLL], rect, false)


func _draw_art() -> void:
	var center := _portrait.size * 0.5
	match _custom_art:
		S.BUY_POTIONS, &"stock":
			for i in _supply_count():
				var icon: Texture2D = ICONS[S.DRINK if i == 0 else S.READ_SCROLL]
				_portrait.draw_texture_rect(icon, _supply_rect(i), false)
		&"afford", &"prepare":
			for i in 3:
				var r := 76.0 if i == 2 else 62.0
				var at := center + Vector2([-100, 100, 0][i], 0)
				_portrait.draw_circle(at, r + 2, Color("#dbb561"))
				_portrait.draw_texture_rect(SKILLS[i], Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2), false)
		&"elite":
			for i in 14:
				var half := 104.0 - 5.0 * i
				_portrait.draw_rect(Rect2(center - Vector2(half, 77), Vector2(2 * half, 154)), Color(0.58, 0.13, 1, 0.07))
			for side in [-1, 1]:
				for i in 4:
					var base := center + Vector2(side * (55 + i * 11), 74)
					_portrait.draw_line(base, base + Vector2.UP * (144 - 18 * i), Color(0.85, 0.58, 1, 0.65), 3)
			_portrait.draw_texture_rect(PORTRAITS[1], Rect2(center - Vector2.ONE * 77, Vector2.ONE * 154), false)


func _stop() -> void:
	set_process(false)
	close()


func _changed(_step: StringName) -> void:
	if _run.step == S.SUPPLY_FLIGHT and _flight == null and supplies_bar != null:
		# A sibling remains visible after the modal and its dim layer close.
		_flight = Control.new()
		_flight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flight.draw.connect(_draw_flight)
		get_parent().add_child(_flight)
	elif _run.step != S.SUPPLY_FLIGHT and _flight != null:
		_flight.queue_free()
		_flight = null
	set_process(true)
	# Read the latest objective again when the delay ends, even if the player moved on.
	_process(0.0)


func _enemy(node: Node) -> void:
	var unit := node as Enemy
	if unit == null or unit.in_hazard_room or (not unit is BossEnemy and unit.spawn_wave <= 0):
		return
	var index := 2 if unit is BossEnemy else (1 if unit.is_elite else 0)
	if index not in _pending and not _known(FOES[index]):
		_pending.append(index)
		set_process(true)


## Opening prompts are local to this attempt. Ignore individual flags left by older saves.
func _save_individually(key: StringName) -> bool:
	return _run.practice.is_empty() and not S.is_basic(key)


func _known(key: StringName) -> bool:
	return _seen.has(key) or (_save_individually(key) and SaveManager.has_seen_guide_page("intro_%s" % key))


func _show_once(key: StringName) -> void:
	_seen[key] = true
	if _run.practice == &"combat" and key in [S.VIEW, S.VIEW_BACK]:
		closed.connect(_run.acknowledge_view.bind(key), CONNECT_ONE_SHOT)
	if _save_individually(key):
		SaveManager.mark_guide_page_seen("intro_%s" % key)
	open(true)


func _process(_delta: float) -> void:
	if visible or TimeManager.is_paused or ScreenManager.has_dialog():
		return
	if _flight != null:
		_flight.queue_redraw()
		return
	var step := _run.overlay if _run.overlay != S.OFF else _run.step
	# The beginner run's camera tip is BeginnerViewToast, which stays until the view is switched.
	if step == S.FREE and _run.practice.is_empty():
		set_process(false)
		return
	if _run.prompt_pending():
		return
	if _run.practice.is_empty():
		# The beginner run teaches on the HUD and in the world. Its card says where more potions come
		# from (show_more_potions); where a broken weapon is mended comes the way gifts do.
		set_process(false)
		return
	if _run.notice != &"":
		var note := _run.notice
		_showing_note = true
		_health.hide()
		%Kicker.hide()
		%Title.text = tr("practice.%s.title" % note)
		var suffix := "phone" if PhoneInput.enabled and note in [&"gold", &"prepare", &"stock", &"mithril"] else "body"
		_lead.text = tr("practice.%s.%s" % [note, suffix])
		_button.text = tr(&"practice.go")
		if note == &"done":
			_button.text = tr(&"practice.return")
		elif note == &"retry":
			_button.text = tr(&"practice.retry.button")
		if note == &"new_weapon":
			var weapon := load(RunState.WEAPON_DATA_PATH % _run.get_boss_weapon()) as WeaponData
			_lead.text = _lead.text.format({"name": tr(weapon.name_key)})
			_art(note, weapon.icon)
		else:
			_art(note)
		if note == &"mithril" and not PhoneInput.enabled:
			_emphasize("{key}", TutorialHint.cap_text(&"emergency_repair"))
		open(note not in [&"done", &"retry"])
		return
	_button.text = tr(&"practice.go")
	# Explain the objective while the first group approaches, before the dodge prompt.
	if _run.practice == &"combat" and step in [S.WAIT_ENEMY, S.DASH] and not _known(S.ATTACK):
		step = S.ATTACK
	if (step == S.BUY_SCROLL and _known(S.BUY_POTIONS)) or (step == S.BUILD_REST and _run.stage.builds().get_placements_left() == 0):
		set_process(false)
		return
	var already_explained := (_run.practice == &"skills" and step == S.SWAP_PICK) or (
			_run.practice == &"trade" and step in [S.SMITHY, S.REPAIR])
	var early := _run.practice == &"combat" and step == S.COUNTDOWN
	if (early or BeginnerHint.KEYS.has(step)) and not already_explained and not _known(step):
		_show_step(step)
		_show_once(step)
		return
	if not _pending.is_empty():
		if _run.wave_manager.wave_state == Enums.WaveState.BOSS_INTRO or step in S.SCENES:
			return
		var index: int = _pending.pop_front()
		_show_enemy(index)
		_show_once(FOES[index])
		return
	set_process(false)


## The potion handed over was drunk: more are sold in the shop of the quarter.
func show_more_potions() -> void:
	if visible:
		return
	_health.hide()
	%Kicker.hide()
	_art(&"more_potions")
	var health := _run.stage.hero_health()
	if health != null:
		(_hero_bar.get_node(^"%Bar") as HpBar).set_hp(health.hp, health.max_hp)
	%Title.text = tr(&"beginner.more_potions.title")
	_lead.text = tr(&"phone.beginner.more_potions" if PhoneInput.enabled else &"beginner.more_potions.body")
	_button.text = tr(&"practice.go")
	open(true)



func _show_enemy(index: int) -> void:
	_health.visible = index != 2
	%Kicker.show()
	%Kicker.text = tr(&"practice.foes")
	%Title.text = tr("practice.%s" % FOES[index])
	_lead.text = tr("practice.%s.body" % FOES[index])
	_art(FOES[index], null if index == 1 else PORTRAITS[index])


func _show_step(step: StringName) -> void:
	_health.hide()
	if _run.practice.is_empty() and step == S.BUY_POTIONS:
		_art(S.DRINK)
	elif step == S.CARD_SKILL:
		_art(S.CARD_MORE)
	else:
		_art(step)
	%Kicker.hide()
	%Title.text = BeginnerHint.action_text(step, _run)
	_lead.text = BeginnerHint.where_text(step, _run)
	if _run.practice.is_empty() and step == S.CARD_SKILL:
		_lead.text = BeginnerHint.where_text(S.CARD_RISE, _run) + "\n" + _lead.text
	if PhoneInput.enabled:
		return
	if step == S.CHARACTER:
		_emphasize("{key}", TutorialHint.cap_text(&"character_status"))
	elif step in [S.VIEW, S.VIEW_BACK] or (step == S.DASH and _run.practice == &"combat"):
		_emphasize("{key}", TutorialHint.cap_text(&"view_toggle" if step != S.DASH else &"dodge"))
	elif step in [S.WHEEL_SWAP, S.TAP_SWAP]:
		var action := tr(&"practice.wheel.key" if step == S.WHEEL_SWAP else &"practice.quick_swap.key")
		_emphasize("{action}", action.format({"key": TutorialHint.cap_text(&"weapon_swap")}))


func _emphasize(placeholder: String, phrase: String) -> void:
	var marked := "[outline_size=5][outline_color=black][color=#ff4444]%s[/color][/outline_color][/outline_size]" % phrase
	_emphasis.text = "[center]%s[/center]" % _lead.text.replace(placeholder, marked)
	_lead.hide()
	_emphasis.show()
