extends Control
## Commander XP as a globe inside the avatar circle, with the level in a diamond at the bottom of the ring.
## The tooltip of the diamond gives the numbers. A level up shows as a neon glow and a rising "LV UP", with no alert.

## How long the neon ring stays on a level up, fade included, in real seconds.
@export var glow_time := 1.0
## How far each halo layer of the neon ring spreads past the XP band.
@export var glow_width := 5.0
## How much the core of the glow is whitened, 0..1.
@export var glow_core_white := 0.45
## How far and how long "LV UP" rises while it fades, in real seconds.
@export var level_up_rise := 46.0
@export var level_up_time := 1.2
## How long the ring takes to reach a full turn on a level up before it empties, in real seconds.
@export var level_fill_time := 0.35
## Font size of the diamond for a number and for the longer cap text.
@export var level_font_size := 22
@export var cap_font_size := 15
## Gold of the ring.
@export var xp_color := Color(0.96, 0.74, 0.25)

var _level := 0
var _xp := 0.0
var _to_next := 0.0
var _glow_tween: Tween
var _rise_tween: Tween
var _level_up_home := 0.0
## True while the ring finishes its last turn on a level up; new values wait until it is over.
var _leveling := false

@onready var _fill: XpFill = %XpFill
@onready var _glow: Control = %Glow
@onready var _level_box: Control = %LevelBox
@onready var _level_label: Label = %LevelLabel
@onready var _level_up_label: Label = %LevelUpLabel
const LEVEL_UP_ICON := preload("res://art/icons/ui/level_up_icon.svg")
const LEVEL_UP_ICON_SIZE := 28.0

## An up arrow right after the centred "level up" words; it rises and fades with the label.
func _add_level_up_arrow() -> void:
	var arrow := TextureRect.new()
	arrow.name = "Arrow"
	arrow.texture = LEVEL_UP_ICON
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.self_modulate = _level_up_label.get_theme_color(&"font_color")
	var words := _level_up_label.get_theme_font(&"font").get_string_size(_level_up_label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, _level_up_label.get_theme_font_size(&"font_size")).x
	arrow.size = Vector2(LEVEL_UP_ICON_SIZE, LEVEL_UP_ICON_SIZE)
	arrow.position = Vector2((_level_up_label.size.x + words) * 0.5 + 4.0,
			(_level_up_label.size.y - LEVEL_UP_ICON_SIZE) * 0.5)
	_level_up_label.add_child(arrow)

func _ready() -> void:
	_fill.fill_color = xp_color
	_glow.modulate.a = 0.0
	_glow.draw.connect(_draw_glow)
	_level_up_label.text = tr(&"hud.xp.level_up")
	_add_level_up_arrow()
	_level_up_label.hide()
	_level_up_home = _level_up_label.position.y
	_reset()
	EventBus.run_started.connect(_reset)
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.level_up.connect(_on_level_up)

func _reset() -> void:
	_leveling = false
	_level = 0
	_xp = 0.0
	_to_next = 0.0
	_show()
	_fill.snap_share(0.0)

func _on_xp_changed(xp: float, level: int, to_next: float, _pending_picks: int) -> void:
	_xp = xp
	_level = level
	_to_next = to_next
	_show()

func _is_capped() -> bool:
	return _level > 0 and _to_next <= 0.0

func _show() -> void:
	if _leveling:
		return
	var capped := _is_capped()
	_level_label.text = tr(&"hud.xp.max") if capped else str(_level)
	_level_label.add_theme_font_size_override(&"font_size", cap_font_size if capped else level_font_size)
	if capped:
		_fill.set_share(1.0)
		_level_box.tooltip_text = tr(&"hud.xp.cap_tip")
		return
	if _to_next > 0.0:
		_fill.set_share(_xp / _to_next)
	else:
		_fill.set_share(0.0)
	var tip := UiFormat.tr_fmt(&"hud.xp.tip", {"xp": String.num(_xp, 1), "max": String.num(_to_next, 1)})
	_level_box.tooltip_text = tr(&"hud.xp.rookie") + "\n" + tip if _level == 0 else tip

## The ring first runs on to a full turn, then drops to empty at once without sweeping back; the XP left
## over arrives right after.
func _on_level_up(_new_level: int, _pending_picks: int) -> void:
	_flash_glow()
	_raise_level_up()
	if _is_capped():
		return
	_leveling = true
	_fill.set_share(1.0)
	await get_tree().create_timer(level_fill_time, true, false, true).timeout
	_leveling = false
	_fill.snap_share(0.0)
	_show()

func _flash_glow() -> void:
	if _glow_tween != null:
		_glow_tween.kill()
	_glow.modulate.a = 1.0
	_glow.queue_redraw()
	_glow_tween = create_tween().set_ignore_time_scale()
	_glow_tween.tween_interval(glow_time * 0.7)
	_glow_tween.tween_property(_glow, "modulate:a", 0.0, glow_time * 0.3)

func _raise_level_up() -> void:
	if _rise_tween != null:
		_rise_tween.kill()
	_level_up_label.position.y = _level_up_home
	_level_up_label.modulate.a = 1.0
	_level_up_label.show()
	_rise_tween = create_tween().set_ignore_time_scale().set_parallel()
	_rise_tween.tween_property(_level_up_label, "position:y", _level_up_home - level_up_rise, level_up_time)
	_rise_tween.tween_property(_level_up_label, "modulate:a", 0.0, level_up_time).set_ease(Tween.EASE_IN) \
		.set_trans(Tween.TRANS_CUBIC)
	_rise_tween.chain().tween_callback(_level_up_label.hide)

func neon_color() -> Color:
	return _glow.get_theme_color(&"lvup_neon", &"HudAvatar")

## Lights up the XP band itself: two soft halos spread evenly to both sides of it, under a pale core line.
func _draw_glow() -> void:
	var centre := _glow.size * 0.5
	var half := _glow.size.x * 0.5
	var band := half * (_fill.outer_radius - _fill.inner_radius)
	var radius := half * (_fill.outer_radius + _fill.inner_radius) * 0.5
	var color := neon_color()
	for layer in [2, 1]:
		_glow.draw_arc(centre, radius, 0.0, TAU, 96, Color(color, 0.45 / layer), band + glow_width * layer * 2.0, true)
	_glow.draw_arc(centre, radius, 0.0, TAU, 96, color, band, true)
	_glow.draw_arc(centre, radius, 0.0, TAU, 96, color.lerp(Color.WHITE, glow_core_white), band * 0.4, true)
