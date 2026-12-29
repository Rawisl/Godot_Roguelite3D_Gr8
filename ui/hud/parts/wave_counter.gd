extends Control
## One line "Wave N / 30" with a skull beside it. The skull is red and horned during a boss wave only.
## The border of the clock plate under it flashes once for every wave warning second. The block
## grows and shrinks once when a new wave starts. Both run on real time.
## On a campaign map (GameModeData.campaign_map) the waves are not numbered: a bar in the place of the
## line fills as the map goes on, with a small skull where each boss was met, and the clock under the plate only
## slides out in PREP. The next wave button of the HUD takes the place of the skull, to skip the PREP.
## The hidden boss gives it no line of its own either: the bar breaks up and turns red.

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
## Health the boss of this wave had at most, to tell how far its fight is.
var _boss_health := 0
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
@onready var _progress: WaveProgress = %Progress
@onready var _button_slot: Control = %ButtonSlot
@onready var _clock: WaveClock = $Clock
@onready var _endless: Label = %EndlessTag

func _ready() -> void:
	_endless.text = tr(&"hud.endless")
	_glow.self_modulate = glow_color
	_progress.mark_icon = boss_skull_icon
	_glow.modulate.a = 0.0
	_glow.draw.connect(_draw_glow)
	item_rect_changed.connect(_update_chains)
	_update_chains.call_deferred()
	EventBus.run_started.connect(_on_run_started)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.hidden_wave_started.connect(_on_hidden_wave_started)
	EventBus.hidden_wave_ended.connect(_on_hidden_wave_ended)
	EventBus.wave_warning.connect(_on_wave_warning.unbind(2))
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.enemy_count_changed.connect(_on_enemy_count_changed)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed.unbind(1))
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

## Takes the next wave button beside this counter into the plate.
func _seat_button() -> void:
	var button := get_node_or_null(^"../StartWaveButton") as StartWaveButton
	if button != null:
		button.sit_in(_button_slot)


func is_boss_skull() -> bool:
	return _is_boss

func _on_hidden_wave_started(glitch_time: float) -> void:
	_hidden = true
	_write_wave()
	if _progress.visible:
		_progress.corrupt(glitch_time)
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
	_boss_health = 0
	_progress.reset()
	_write_wave()

func _on_wave_started(wave_index: int, is_boss: bool) -> void:
	_wave_index = wave_index
	_is_boss = is_boss
	_boss_health = 0
	_advance(0.0)
	if is_boss:
		_progress.add_mark(float(wave_index - 1) / maxi(1, GameConfig.victory_wave))
	_write_wave()
	_play_bump()

## A cleared wave is a whole share of the map.
func _on_wave_cleared(wave_index: int) -> void:
	_progress.advance_to(float(wave_index) / maxi(1, GameConfig.victory_wave))


## A normal wave fills its share as its units fall, a boss wave as its boss does.
func _on_enemy_count_changed(alive: int, queued: int, total: int) -> void:
	if not _is_boss and total > 0:
		_advance(1.0 - float(alive + queued) / total)


func _on_boss_hp_changed(armor_hp: int, core_hp: int) -> void:
	if not _is_boss:
		return
	var left := armor_hp + core_hp
	_boss_health = maxi(_boss_health, left)
	if _boss_health > 0:
		_advance(1.0 - float(left) / _boss_health)


## Fills the bar up to done (0 to 1) of the running wave.
func _advance(done: float) -> void:
	_progress.advance_to((_wave_index - 1 + clampf(done, 0.0, 1.0)) / maxi(1, GameConfig.victory_wave))


## "Wave N / 18" up to the victory wave, then "Wave N" with the Endless tag; on a campaign map the bar.
func _write_wave() -> void:
	var campaign := GameModeData.of_run(get_tree()).campaign_map
	_clock.prep_only = campaign
	_progress.visible = campaign
	_skull.visible = not campaign
	_button_slot.visible = campaign
	if campaign:
		_seat_button.call_deferred()
	_wave.visible = not campaign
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
	_endless.visible = endless and not campaign
	if victory > 0 and not endless:
		_wave.text = UiFormat.tr_fmt(&"hud.wave_of", {"wave": _wave_index, "max": victory})
	else:
		_wave.text = UiFormat.tr_fmt(&"hud.wave_value", {"wave": _wave_index})
	var boss := is_boss_skull()
	_skull.texture = boss_skull_icon if boss else normal_skull_icon
	_skull.self_modulate = boss_skull_color if boss else normal_skull_color

func _on_wave_warning() -> void:
	# The flash runs round the clock, so it needs one to be out.
	if _clock.prep_only and not _clock.is_out():
		return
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
