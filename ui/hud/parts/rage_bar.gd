class_name RageBar
extends Control
## Ma Kiếm's rage, on a stone bar under the run clock: every enemy a swing cuts fills it a little, the count is under
## the skull. Full, the skull lights up and the bar glows until the next swing calls the dead up. Shown only while the
## commander holds a sword that has rage (EventBus.sword_rage_changed). The effects run on real time.

@export_group("Colours")
@export var count_colour := Color("#f3f0e8")
@export var full_colour := Color("#83f7c0")
@export_group("Effects")
## Seconds the light takes to reach a new count, and to run out after the call.
@export var fill_time := 0.16
@export var spend_time := 0.45
## How much the skull swells when the count goes up, and when it fills.
@export var tick_bump := 1.18
@export var full_bump := 1.7
@export var bump_time := 0.22
## The glow of a full bar: its breaths per second and how far each dims.
@export var breath_rate := 1.1
@export_range(0.0, 1.0) var breath_depth := 0.35
@export_group("Pictures")
@export var skull_cold: Texture2D
@export var skull_lit: Texture2D

var _value := 0
var _most := 0
## Share of the track that is lit right now.
var _lit := 0.0
var _clock := 0.0
var _run: Tween
var _bump: Tween

@onready var _glow: TextureRect = $Glow
@onready var _track: Control = $Track
@onready var _fill: TextureRect = %Fill
@onready var _orb: TextureRect = $Orb
@onready var _skull: TextureRect = $Skull
@onready var _count: Label = %Number


func _ready() -> void:
	visible = false
	_glow.modulate.a = 0.0
	EventBus.sword_rage_changed.connect(show_rage)
	# The commander may have taken the sword up before the HUD was there to hear it.
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander != null and commander.has_method(&"tell_sword_rage"):
		commander.tell_sword_rage()


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta / maxf(Engine.time_scale, 0.001)
	var breath := 1.0 - breath_depth * (0.5 + 0.5 * sin(_clock * TAU * breath_rate))
	_glow.modulate.a = move_toward(_glow.modulate.a, breath if is_full() else 0.0, delta * 6.0)


func is_full() -> bool:
	return _most > 0 and _value >= _most


## A most of 0 or less means the sword in hand has no rage.
func show_rage(value: int, most: int) -> void:
	var was := _value
	var was_full := is_full()
	var fresh := not visible
	_value = clampi(value, 0, maxi(most, 0))
	_most = most
	visible = most > 0
	if not visible:
		return
	_count.text = str(_value)
	_count.add_theme_color_override(&"font_color", full_colour if is_full() else count_colour)
	_skull.texture = skull_lit if is_full() else skull_cold
	var share := float(_value) / float(_most)
	if fresh:
		_set_lit(share)
		return
	if _run != null:
		_run.kill()
	_run = create_tween().set_ignore_time_scale().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_run.tween_method(_set_lit, _lit, share, spend_time if _value < was else fill_time)
	if _value > was:
		_swell(full_bump if is_full() and not was_full else tick_bump)


func _set_lit(share: float) -> void:
	_lit = share
	_fill.size.x = _track.size.x * share
	_orb.position.x = _track.position.x + _track.size.x * share - _orb.size.x * 0.5
	_orb.visible = share > 0.0


func _swell(to: float) -> void:
	if _bump != null:
		_bump.kill()
	_skull.scale = Vector2.ONE * to
	_bump = create_tween().set_ignore_time_scale().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_bump.tween_property(_skull, ^"scale", Vector2.ONE, bump_time)
