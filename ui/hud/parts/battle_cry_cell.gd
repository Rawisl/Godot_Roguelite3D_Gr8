extends Control
## Battlecry uses the same cooldown event and game clock as the active skill slots.

const ACTION := &"battle_cry"

var _cooldown_end := 0.0
var _cooldown_total := 0.0

@onready var _guide := BeginnerRun.find(get_tree())
@onready var _sweep: CooldownSweep = %Sweep
@onready var _countdown: Label = %CooldownLabel
@onready var _title: Label = %Title
@onready var _key_cap: PanelContainer = %KeyCap


func _ready() -> void:
	%KeyLabel.text = TownStallPanel.key_text(ACTION)
	_key_cap.visible = not PhoneInput.enabled and not %KeyLabel.text.is_empty()
	if PhoneInput.enabled:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Same word as on PC, only larger for the phone.
		_title.add_theme_font_size_override(&"font_size", 19)
	tooltip_text = _title.text
	EventBus.run_started.connect(_reset)
	EventBus.skill_cooldown_changed.connect(_on_cooldown_changed)
	_reset()


func _reset() -> void:
	_cooldown_end = 0.0
	_cooldown_total = 0.0
	_process(0.0)


func _on_cooldown_changed(action: StringName, remaining: float, total: float) -> void:
	if action == ACTION:
		_cooldown_end = TimeManager.game_time + remaining
		_cooldown_total = maxf(remaining, total)


func _process(_delta: float) -> void:
	# The HUD clock keeps running while the skill lesson stops only the combat nodes.
	if _cooldown_total > 0.0 and is_instance_valid(_guide) and _guide.practice.is_empty() and _guide.stage.is_fight_frozen():
		var left_on_hero: float = _guide.stage.commander().get(&"_battle_cry_cd_timer")
		_cooldown_end = TimeManager.game_time + left_on_hero
	var left := maxf(0.0, _cooldown_end - TimeManager.game_time)
	_sweep.ratio = left / _cooldown_total if _cooldown_total > 0.0 else 0.0
	_countdown.visible = left > 0.0
	_title.visible = left <= 0.0
	if _countdown.visible:
		_countdown.text = SkillRound.format_seconds(left)


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(center.x, center.y) - 1.25
	draw_circle(center, radius, Color(0.2471, 0.2039, 0.1725, 0.96), true, -1.0, true)
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.9686, 0.8941, 0.749), 2.5, true)


func _has_point(point: Vector2) -> bool:
	return SkillRound.is_in_circle(point, size)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if not event.pressed or TimeManager.is_paused or ScreenManager.has_dialog():
		return
	for pressed: bool in [true, false]:
		var action := InputEventAction.new()
		action.action = ACTION
		action.pressed = pressed
		Input.parse_input_event(action)
