extends Control
## Top left of the HUD: the commander avatar, which opens the character panel, and the commander HP bar.

signal details_requested

## Portrait inside the avatar ring.
@export var avatar_icon: Texture2D
## Disc behind the portrait. It reaches under the XP ring, which is the border of the avatar, and it
## also hides the heads of the HP bars.
@export var back_color := Color(0.0, 0.0, 0.0)
@export var hp_color := Color(0.702, 0.149, 0.118)
@export var trail_color := Color(1, 1, 1, 0.4)
## Same threshold the commander uses for its low HP event.
@export var commander_stats: CharacterStats = preload("res://data/config/commander_stats.tres")
## One full blink of the low HP border, in real seconds.
@export var blink_period := 0.6
## Radius of the disc as a share of the avatar control, so its edge lies under the XP ring.
@export var disc_scale := 0.95

var _low := false

@onready var _title: Label = %Title
@onready var _bar: HpBar = %Bar
@onready var _avatar: Control = %Avatar
@onready var _shield: HBoxContainer = %Shield
@onready var _shield_label: Label = %ShieldLabel

func _ready() -> void:
	_title.text = tr(&"hud.commander")
	_title.visible = false
	_shield_label.text = tr(&"hud.invulnerable")
	_shield.visible = false
	_bar.fill_color = hp_color
	_bar.trail_color = trail_color
	_bar.always_show_value = true
	_avatar.draw.connect(_draw_avatar)
	_avatar.gui_input.connect(_on_avatar_input)
	EventBus.commander_hp_changed.connect(_on_hp_changed)
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.run_started.connect(_on_run_started)
	EventBus.hazard_trial_entered.connect(_set_in_room.bind(true).unbind(2))
	EventBus.hazard_trial_exited.connect(_set_in_room.bind(false).unbind(5))
	EventBus.settings_changed.connect(_on_settings_changed)

func _draw_avatar() -> void:
	var centre := _avatar.size * 0.5
	var radius := _avatar.size.x * 0.5 * disc_scale
	_avatar.draw_circle(centre, radius, back_color, true, -1.0, true)
	if avatar_icon != null:
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 64:
			var dir := Vector2.from_angle(TAU * i / 64.0)
			points.append(centre + dir * radius)
			uvs.append(Vector2(0.5, 0.5) + dir * 0.5)
		_avatar.draw_colored_polygon(points, Color.WHITE, uvs, avatar_icon)

func _on_avatar_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"select"):
		details_requested.emit()
		_avatar.accept_event()

func _on_hp_changed(hp: int, max_hp: int) -> void:
	_bar.set_hp(hp, max_hp)
	var low := max_hp > 0 and hp < max_hp * commander_stats.commander_low_hp_warning_pct
	if low != _low:
		_set_low(low)

func _set_low(low: bool) -> void:
	_low = low
	_bar.set_low(low, bool(GameState.get_setting(&"reduce_flash", false)), blink_period)

func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_bar.set_low(_low, bool(value), blink_period)

func _on_mode_changed(mode: StringName) -> void:
	_shield.visible = mode == &"COMMANDER"

func _on_run_started() -> void:
	_bar.reset()
	_set_low(false)
	_shield.visible = false

## In the Hazard Trial room the bar shows the room copy's HP, so a title above it says so.
func _set_in_room(in_room: bool) -> void:
	_title.text = tr(&"hud.commander_room") if in_room else tr(&"hud.commander")
	_title.visible = in_room
