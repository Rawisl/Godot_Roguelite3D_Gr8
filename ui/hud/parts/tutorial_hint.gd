class_name TutorialHint
extends PanelContainer
## The tutorial's hint card on the left of the HUD. Each step reads at a glance: a bar of segments
## for the progress, one large line for what to do, a line on how, and key caps with the current
## bindings for the keys it needs. It only shows what TutorialService (a run system of the run scene,
## found by its group) says; the hint never blocks the game (the wave 1 lock lives in the
## service). A reminder adds a tag and a short pulse. Without a service it stays hidden.
# TODO(WhoKeng): add "Xem lại hướng dẫn" to the Gameplay tab once that tab exists; it shows these hints again without clearing tutorial_done.

## Keys shown under each step: [what goes on the key cap, what it does]. The cap is an input
## action (its current key), a list of actions joined, or a locale key for what has no action.
const STEP_KEYS := {
	TutorialService.BUILD: [[&"tutorial.key.mouse", &"tutorial.key.select_slot"], [&"slot_highlight_toggle", &"tutorial.key.rings"]],
	TutorialService.FIGHT: [[[&"move_up", &"move_left", &"move_down", &"move_right"], &"tutorial.key.move"],
		[&"tutorial.key.mouse", &"tutorial.key.attack"], [&"dodge", &"tutorial.key.dodge"],
		[&"emergency_repair", &"tutorial.key.repair"]],
	TutorialService.SPEED: [[&"tutorial.key.mouse", &"tutorial.key.speed"]],
	TutorialService.SPEED_BACK: [[&"tutorial.key.mouse", &"tutorial.key.speed"]],
	TutorialService.SKILL: [[&"tutorial.key.mouse", &"tutorial.key.pick_card"]],
	TutorialService.USE_SKILL: [[[&"skill_1", &"skill_2", &"skill_3"], &"tutorial.key.skills"]],
	TutorialService.VIEW_STATS: [[&"character_status", &"tutorial.key.character"]],
	TutorialService.CAMERA: [[&"view_toggle", &"tutorial.key.camera"]],
	TutorialService.TOWN: [[&"interact", &"tutorial.key.enter"]],
	TutorialService.STALLS: [[&"interact", &"tutorial.key.stall"]],
	TutorialService.BUY_POTION: [[&"tutorial.key.mouse", &"tutorial.key.buy"]],
	TutorialService.BUY_SCROLL: [[&"tutorial.key.mouse", &"tutorial.key.buy"]],
	TutorialService.REPAIR_SMALL: [[&"tutorial.key.mouse", &"tutorial.key.repair_one"]],
	TutorialService.REPAIR_BIG: [[&"tutorial.key.mouse", &"tutorial.key.repair_all"]],
	TutorialService.REPAIR_BROKEN: [[&"tutorial.key.mouse", &"tutorial.key.repair_all"]],
	TutorialService.REPAIR_FORTRESS: [[&"emergency_repair", &"tutorial.key.repair"]],
	TutorialService.USE_POTION: [[TownSupplies.ACTION_POTION, &"tutorial.key.potion"]],
	TutorialService.USE_SCROLL: [[TownSupplies.ACTION_SCROLL, &"tutorial.key.scroll"]],
}
## Phones have no keys to show: each step says what to touch instead, from phone.hint.<step>.
## Done, current and waiting segments of the progress bar.
const DOT_DONE := Color(0.9098039, 0.7607843, 0.3529412, 1)
const DOT_NOW := Color(0.9490196, 0.9372549, 0.9019608, 1)
const DOT_WAIT := Color(0.2784314, 0.3019608, 0.3529412, 1)

## The town's stall panels. One that opens while the card shows moves right, clear of the card.
@export var stall_panels: Array[Control] = []
## Space kept between the card and a stall window, and between that window and the screen edge.
@export var stall_gap := 24.0

## How long the reminder pulse lasts, in real seconds.
@export var pulse_time := 0.6

## On PC a gold frame shrinks onto each highlighted key cap, and
## a small hand taps the first one, only while the spotlight's hand points at the place on screen
## (the repair key with the repair button, the potion key with the potion slot), never on its own. Palette
## `lesson_key_ring`: colour, line width, space round the cap, breaths a second, hand width.
@export var key_ring_color := Color("#FFC83D")
@export var key_ring_width := 3.0
@export var key_ring_margin := 5.0
@export var key_ring_speed := 0.55
@export var key_hand_width := 54.0

var _pulse: Tween
var _key_mark_start := -INF
var _key_rings: Array[Panel] = []
var _key_hand: HandPointer
## The key caps that get a ring for the step shown.
var _ringed_caps: Array[Control] = []

var _service: TutorialService
@onready var _title: Label = %Title
@onready var _step: Label = %StepCount
@onready var _dots: HBoxContainer = %StepDots
@onready var _action: Label = %Action
@onready var _where: Label = %Where
@onready var _keys: GridContainer = %Keys
@onready var _key_box: Control = %KeyBox
@onready var _remind: Label = %RemindTag
@onready var _skip: Button = %SkipButton

func _ready() -> void:
	_title.text = tr(&"tutorial.title")
	_remind.text = tr(&"tutorial.remind")
	_skip.text = tr(&"tutorial.skip")
	if PhoneInput.enabled:
		_skip.text = tr("phone.skip")
		_skip.custom_minimum_size = Vector2(195, 120)
		_skip.add_theme_font_size_override("font_size", 36)
		_title.add_theme_font_size_override("font_size", 34)
		_step.add_theme_font_size_override("font_size", 32)
		_action.add_theme_font_size_override("font_size", 38)
		_where.add_theme_font_size_override("font_size", 33)
		_dots.hide()
	_skip.focus_mode = Control.FOCUS_NONE
	_build_key_marks()
	visible = false
	_service = get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	if _service == null:
		return
	_skip.pressed.connect(_service.skip)
	_service.step_changed.connect(show_step)
	_service.reminded.connect(_on_reminded)
	for panel in stall_panels:
		panel.visibility_changed.connect(_clear_stall.bind(panel))
	# When the card goes (the tutorial ends or is skipped), every stall window goes back to the middle.
	visibility_changed.connect(_clear_stalls)
	show_step(_service.step)

## Kept apart from the signal so the test scene can draw any step.
func show_step(step: StringName) -> void:
	visible = TutorialService.is_step(step)
	_remind.visible = false
	# The card's size changes with the step: an open stall window makes room again.
	_clear_stalls.call_deferred()
	if not visible:
		return
	# The lesson's name over its steps.
	_title.text = tr("tutorial.lesson.%s.title" % String(_service.lesson().id)) if _service != null else tr(&"tutorial.title")
	var index := TutorialService.index_of(step)
	_step.text = UiFormat.tr_fmt(&"tutorial.step", {"n": index + 1, "total": TutorialService.steps().size()})
	var dots := _dots.get_children()
	var count := TutorialService.steps().size()
	for i in dots.size():
		var dot := dots[i] as Panel
		dot.visible = i < count
		var box := (dot.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
		box.bg_color = DOT_DONE if i < index else (DOT_NOW if i == index else DOT_WAIT)
		dot.add_theme_stylebox_override(&"panel", box)
	_action.text = tr(StringName("tutorial.%s.action" % step))
	_where.text = tr(StringName("tutorial.%s.where" % step))
	# Inside the quarter the scroll cannot be read yet: the line sends the commander out first.
	if step == TutorialService.USE_SCROLL and _service != null and _service.is_in_town():
		_where.text = tr(&"tutorial.use_scroll.where_inside")
	if PhoneInput.enabled:
		var inside := step == TutorialService.USE_SCROLL and _service != null and _service.is_in_town()
		_where.text = tr(StringName("phone.hint.%s%s" % [step, "_inside" if inside else ""]))
		_key_box.hide()
		return
	var keys: Array = STEP_KEYS.get(step, [])
	var chips := _keys.get_children()
	_ringed_caps.clear()
	for i in chips.size():
		var chip := chips[i] as HBoxContainer
		chip.visible = i < keys.size()
		if chip.visible:
			# Each chip is the key cap (a panel holding its label), then what the key does.
			(chip.get_child(0).get_child(0) as Label).text = cap_text(keys[i][0])
			(chip.get_child(1) as Label).text = tr(keys[i][1])
			if is_key(keys[i][0]):
				_ringed_caps.append(chip.get_child(0) as Control)
	_key_box.visible = not keys.is_empty()


## True for a cap that is a key to press (an input action, a list of them, the view key), not the
## mouse or another word.
static func is_key(cap: Variant) -> bool:
	if cap is Array:
		return true
	return cap == &"view_toggle" or InputMap.has_action(cap)


## The rings and the hand live outside the card's layout (top level), over the key caps.
func _build_key_marks() -> void:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_border_width_all(int(key_ring_width))
	box.border_color = key_ring_color
	box.set_corner_radius_all(10)
	box.corner_detail = 6
	box.anti_aliasing = true
	for i in _keys.get_child_count():
		var ring := Panel.new()
		ring.top_level = true
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_theme_stylebox_override(&"panel", box)
		ring.visible = false
		add_child(ring)
		_key_rings.append(ring)
	_key_hand = HandPointer.new()
	_key_hand.hand_width = key_hand_width
	_key_hand.tap_distance = 10.0
	_key_hand.top_level = true
	add_child(_key_hand)


## Keep the frames over the keys and the hand on the first one.
func _process(_delta: float) -> void:
	if _key_hand == null:
		return
	var spotlight := get_tree().get_first_node_in_group(TutorialSpotlight.GROUP) as TutorialSpotlight
	var pointing := spotlight != null and spotlight.is_pointing()
	var shown := visible and _key_box.visible and not PhoneInput.enabled and pointing
	_update_key_marks(shown, true)


func _update_key_marks(shown: bool, with_hand: bool) -> void:
	if not shown or _ringed_caps.is_empty():
		_key_mark_start = -INF
	elif _key_mark_start == -INF:
		_key_mark_start = TimeManager.real_time
	var zoom := 0.0
	if _key_mark_start != -INF and not GameState.get_setting(&"reduced_motion", false):
		# Start wide, settle on the cap, then hold still before the next reminder.
		var elapsed := TimeManager.real_time - _key_mark_start
		var phase := fmod(elapsed * key_ring_speed, 1.0)
		if not with_hand:
			# One pulse, then leave the shortcut unobstructed for five seconds.
			var cycle := 1.0 / maxf(key_ring_speed, 0.01)
			var since := fmod(elapsed, cycle + 5.0)
			shown = since < cycle
			phase = since / cycle
		zoom = pow(maxf(0.0, 1.0 - phase / 0.35), 2.0)
	for i in _key_rings.size():
		var ring := _key_rings[i]
		ring.visible = shown and i < _ringed_caps.size()
		if ring.visible:
			var cap := _ringed_caps[i].get_global_rect()
			var rect := cap.grow(key_ring_margin + cap.size.y * 0.85 * zoom)
			rect.position = rect.position.clamp(Vector2.ZERO, get_viewport_rect().size - rect.size)
			ring.global_position = rect.position
			ring.size = rect.size
			ring.modulate.a = lerpf(1.0, 0.65, zoom)
	if with_hand and shown and not _ringed_caps.is_empty():
		# Top level: the hand's position is in canvas pixels, like the cap's global rect.
		_key_hand.point_at = _ringed_caps[0].get_global_rect().get_center()
	else:
		_key_hand.point_at = Vector2.INF

## The key cap for an action, a list of actions, or a locale key.
static func cap_text(cap: Variant) -> String:
	if cap is Array:
		var parts := PackedStringArray()
		for action: StringName in cap:
			parts.append(cap_text(action))
		var joined := "".join(parts)
		# Single letters read as one word (WASD); digits and longer names keep a gap.
		var letters := joined.length() == parts.size() and joined.to_upper() != joined.to_lower()
		return joined if letters else " ".join(parts)
	# The view key is the camera's own, not an input action.
	if cap == &"view_toggle":
		return OS.get_keycode_string(CameraRig.DEFAULT_VIEW_TOGGLE_KEY)
	if InputMap.has_action(cap):
		return TownStallPanel.key_text(cap)
	return TranslationServer.translate(cap)

func _clear_stalls() -> void:
	for panel in stall_panels:
		_clear_stall(panel)


## A stall window sits in the middle of the screen, over the card: while the card and the window
## both show, the window moves right just far enough to leave the card clear, never past the screen
## edge, and where the screen is too narrow for both (a phone's larger card) it also shrinks into
## the space right of the card. Otherwise it stands in the middle at its own size.
func _clear_stall(panel: Control) -> void:
	var shift := 0.0
	var zoom := 1.0
	if visible and panel.visible:
		var screen := panel.get_global_rect()
		var width: float = panel.call(&"window_width")
		var middle := screen.get_center().x
		var left := get_global_rect().end.x + stall_gap
		var right := screen.end.x - stall_gap
		if width <= right - left:
			shift = clampf(left - (middle - width * 0.5), 0.0, maxf(right - (middle + width * 0.5), 0.0))
		else:
			zoom = maxf(right - left, 1.0) / width
			shift = (left + right) * 0.5 - middle
	panel.call(&"shift_window", shift, zoom)


func _on_reminded(_step_id: StringName) -> void:
	_remind.visible = true
	if _pulse != null:
		_pulse.kill()
	# One soft pulse, well under three flashes a second, and none with reduced flashing.
	if bool(GameState.get_setting(&"reduce_flash", false)):
		return
	_pulse = create_tween().set_ignore_time_scale()
	_pulse.tween_property(self, "modulate:a", 0.55, pulse_time * 0.5)
	_pulse.tween_property(self, "modulate:a", 1.0, pulse_time * 0.5)
