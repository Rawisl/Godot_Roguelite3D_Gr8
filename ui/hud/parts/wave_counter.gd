extends Control
## One line "Wave N / 30" with a skull beside it. The skull is red and horned during a boss wave only.
## The border of the clock plate under it flashes once for every wave warning second. The block
## grows and shrinks once when a new wave starts. Both run on real time.

@export var normal_skull_icon: Texture2D
@export var boss_skull_icon: Texture2D
@export var normal_skull_color := Color(1, 1, 1)
@export var boss_skull_color := Color(0.898, 0.282, 0.302)
## One warning flash, kept under a second so two warnings never overlap.
@export var pulse_time := 0.8
@export var bump_scale := 1.2
@export var bump_time := 0.6

## Flashes and bumps played so far.
var pulse_count := 0
var bump_count := 0

var _wave_index := 1
var _is_boss := false
## True from the glitch after the last wave's victory until the hidden boss falls: the label reads WAVE ???.
var _hidden := false
var _pulse: Tween
var _bump: Tween
var _rest_scale := Vector2.ONE

## Cut corner of the plate art and the gap between the plate edge and the glow, in px.
@export var glow_chamfer := 13.0
@export var glow_inset := 2.0
## Colour of the warning flash around the plate.
@export var glow_color := Color(0.898, 0.282, 0.302)
## How far the chains reach down behind the plate, so they look hooked to it.
@export var chain_overlap := 14.0

@onready var _glow: Control = %Glow
@onready var _chains: Array[TextureRect] = [%ChainLeft, %ChainRight]
@onready var _skull: TextureRect = %Skull
## Colour of the WAVE ??? text during the hidden boss fight.
@export var hidden_wave_color := Color(0.85, 0.12, 0.12)

@onready var _wave: Label = %Wave
@onready var _endless: Label = %EndlessTag

func _ready() -> void:
	_endless.text = tr(&"hud.endless")
	_glow.self_modulate = glow_color
	_glow.modulate.a = 0.0
	_glow.draw.connect(_draw_glow)
	item_rect_changed.connect(_update_chains)
	_update_chains.call_deferred()
	EventBus.run_started.connect(_on_run_started)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.hidden_wave_started.connect(_on_hidden_wave_started)
	EventBus.hidden_wave_ended.connect(_on_hidden_wave_ended)
	EventBus.wave_warning.connect(_on_wave_warning.unbind(2))
	_write_wave()

## The chains hang from the top edge of the screen, whatever the plate's position is.
func _update_chains() -> void:
	var top := maxf(global_position.y, 0.0)
	for chain in _chains:
		chain.position.y = -top
		chain.size.y = top + chain_overlap

## The outline of the plate, drawn as a bright line with two wider, fainter ones around it.
func _draw_glow() -> void:
	var a := glow_inset
	var c := glow_chamfer
	var r := _glow.size - Vector2(a, a)
	var points := PackedVector2Array([Vector2(a + c, a), Vector2(r.x - c, a), Vector2(r.x, a + c), Vector2(r.x, r.y - c),
		Vector2(r.x - c, r.y), Vector2(a + c, r.y), Vector2(a, r.y - c), Vector2(a, a + c), Vector2(a + c, a)])
	for layer in 3:
		_glow.draw_polyline(points, Color(Color.WHITE, 1.0 / (layer * 2 + 1)), 3.0 * (layer * 2 + 1), true)

func is_boss_skull() -> bool:
	return _is_boss

func _on_hidden_wave_started(glitch_time: float) -> void:
	_hidden = true
	_write_wave()
	_play_bump()
	var glitch := GlitchOverlay.new()
	glitch.duration = glitch_time
	get_tree().root.add_child(glitch)


func _on_hidden_wave_ended() -> void:
	_hidden = false
	_write_wave()


func _on_run_started() -> void:
	_hidden = false
	_wave_index = 1
	_is_boss = false
	_write_wave()

func _on_wave_started(wave_index: int, is_boss: bool) -> void:
	_wave_index = wave_index
	_is_boss = is_boss
	_write_wave()
	_play_bump()

## "Wave N / 18" up to the victory wave, then "Wave N" with the Endless tag.
func _write_wave() -> void:
	if _hidden:
		_endless.visible = false
		_wave.text = tr(&"hud.wave_hidden")
		_wave.add_theme_color_override(&"font_color", hidden_wave_color)
		_skull.texture = boss_skull_icon
		_skull.self_modulate = boss_skull_color
		return
	_wave.remove_theme_color_override(&"font_color")
	var victory := GameConfig.victory_wave
	var endless := victory > 0 and _wave_index > victory
	_endless.visible = endless
	if victory > 0 and not endless:
		_wave.text = UiFormat.tr_fmt(&"hud.wave_of", {"wave": _wave_index, "max": victory})
	else:
		_wave.text = UiFormat.tr_fmt(&"hud.wave_value", {"wave": _wave_index})
	var boss := is_boss_skull()
	_skull.texture = boss_skull_icon if boss else normal_skull_icon
	_skull.self_modulate = boss_skull_color if boss else normal_skull_color

func _on_wave_warning() -> void:
	pulse_count += 1
	if _pulse:
		_pulse.kill()
	_glow.modulate.a = 0.0
	var half := pulse_time * 0.5
	_pulse = create_tween().set_ignore_time_scale()
	_pulse.tween_property(_glow, "modulate:a", 1.0, half)
	_pulse.tween_property(_glow, "modulate:a", 0.0, half)

func _play_bump() -> void:
	bump_count += 1
	if _bump and _bump.is_running():
		_bump.kill()
	else:
		# The phone HUD scales the counter; bump around that size, not around 1.
		_rest_scale = scale
	scale = _rest_scale
	# Moving the pivot to the middle must not move the scaled counter on screen.
	var middle := size * 0.5
	position += (pivot_offset - middle) * (Vector2.ONE - scale)
	pivot_offset = middle
	_bump = create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_SINE)
	_bump.tween_property(self, "scale", _rest_scale * bump_scale, bump_time * 0.5)
	_bump.tween_property(self, "scale", _rest_scale, bump_time * 0.5)
