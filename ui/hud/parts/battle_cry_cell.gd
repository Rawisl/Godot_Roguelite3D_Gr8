extends Control
## A round action button: Battlecry, and Dash on PC. It shows the action's icon and uses the same
## cooldown event and game clock as the active skill slots.

const COOLING_TINT := Color(1.0, 1.0, 1.0, 0.3)

## The input action it presses and whose cooldown it shows.
@export var action := &"battle_cry"
## The commander's own countdown for it, read while a lesson holds the fight.
@export var hero_timer := &"_battle_cry_cd_timer"
@export var icon: Texture2D
@export var title_key := &"controls.battle_cry"

var _cooldown_end := 0.0
var _cooldown_total := 0.0
## Hidden by the beginner run until it hands the action over. A cell another part hides stays hidden.
var _held_back := false

@onready var _guide := BeginnerRun.find(get_tree())
@onready var _sweep: CooldownSweep = %Sweep
@onready var _countdown: Label = %CooldownLabel
@onready var _icon: TextureRect = %Icon
@onready var _key_cap: PanelContainer = %KeyCap


func _ready() -> void:
	%KeyLabel.text = TownStallPanel.key_text(action)
	_key_cap.visible = not PhoneInput.enabled and not %KeyLabel.text.is_empty()
	if PhoneInput.enabled:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.texture = icon
	tooltip_text = tr(title_key)
	EventBus.run_started.connect(_reset)
	EventBus.skill_cooldown_changed.connect(_on_cooldown_changed)
	_reset()


func _reset() -> void:
	_cooldown_end = 0.0
	_cooldown_total = 0.0
	_process(0.0)


func _on_cooldown_changed(id: StringName, remaining: float, total: float) -> void:
	if id == action:
		_cooldown_end = TimeManager.game_time + remaining
		_cooldown_total = maxf(remaining, total)


func _process(_delta: float) -> void:
	var hidden := BeginnerRun.hides_action(get_tree(), action)
	if hidden and visible:
		_held_back = true
		hide()
	elif not hidden and _held_back:
		_held_back = false
		show()
	# The HUD clock keeps running while the skill lesson stops only the combat nodes.
	if _cooldown_total > 0.0 and is_instance_valid(_guide) and _guide.practice.is_empty() and _guide.stage.is_fight_frozen():
		var left_on_hero: float = _guide.stage.commander().get(hero_timer)
		_cooldown_end = TimeManager.game_time + left_on_hero
	var left := maxf(0.0, _cooldown_end - TimeManager.game_time)
	_sweep.ratio = left / _cooldown_total if _cooldown_total > 0.0 else 0.0
	_countdown.visible = left > 0.0
	_icon.modulate = COOLING_TINT if left > 0.0 else Color.WHITE
	if _countdown.visible:
		_countdown.text = SkillRound.format_seconds(left)


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(center.x, center.y) - 1.25
	var mesh := WoodMesh.new(get_canvas_item())
	mesh.disc(center, radius, Color(0.2471, 0.2039, 0.1725, 0.96), 64)
	mesh.arc(center, radius, 0.0, TAU, 2.5, Color(0.9686, 0.8941, 0.749), 64)
	mesh.flush()


func _has_point(point: Vector2) -> bool:
	return SkillRound.is_in_circle(point, size)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if not event.pressed or TimeManager.is_paused or ScreenManager.has_dialog():
		return
	for pressed: bool in [true, false]:
		var press := InputEventAction.new()
		press.action = action
		press.pressed = pressed
		Input.parse_input_event(press)
