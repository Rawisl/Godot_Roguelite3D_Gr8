extends Control
## Run end for both results in one panel. A defeat (red) names the wave and the reason and adds a
## random tactical tip. Survived after the victory wave (green, endless) is not a loss: it shows
## the endless rank and the record box instead. Both share the five stat tiles and three buttons.

const SURVIVED := &"SURVIVED"
const TIP_COUNT := 8

const DEFEAT_TONE := {"panel": Color("#2a1214"), "line": Color("#b3261e"), "chip": Color("#43191c"),
	"ink": Color("#f2c9c6"), "disc": Color("#8a1d1a"), "button": Color("#8a1d1a"), "title": Color("#ff7668")}
const SURVIVED_TONE := {"panel": Color("#12281a"), "line": Color("#4fae62"), "chip": Color("#1c4026"),
	"ink": Color("#d3f3d9"), "disc": Color("#2f8a45"), "button": Color("#2f8a45"), "title": Color("#8fe39a")}
const RECORD_FILL := Color("#5a4a12")
const RECORD_LINE := Color("#e8c34a")
const RECORD_ICON := Color("#ffd76a")

## UI only, never the gameplay RNG.
var _tip_rng := RandomNumberGenerator.new()

@onready var _panel: Panel = %Panel
@onready var _result: Label = %Result
@onready var _cause_holder: Control = %CauseHolder
@onready var _cause: PanelContainer = %Cause
@onready var _cause_text: Label = %CauseText
@onready var _rank_row: Control = %RankRow
@onready var _rank: InkRank = %Rank
@onready var _rank_label: Label = %RankLabel
@onready var _record: PanelContainer = %Record
@onready var _record_icon: EndIcon = %RecordIcon
@onready var _record_title: Label = %RecordTitle
@onready var _record_value: Label = %RecordValue
@onready var _waves: StatTile = %WavesTile
@onready var _time: StatTile = %TimeTile
@onready var _kills: StatTile = %KillsTile
@onready var _level: StatTile = %LevelTile
@onready var _prestige: StatTile = %PrestigeTile
@onready var _tip: PanelContainer = %Tip
@onready var _tip_title: Label = %TipTitle
@onready var _tip_text: Label = %TipText
@onready var _play_again: Button = %PlayAgain
@onready var _meta_shop: Button = %MetaShop
@onready var _main_menu: Button = %MainMenu


func _ready() -> void:
	_tip_rng.randomize()
	_rank_label.text = tr(&"run_end.rank_label")
	_tip_title.text = tr(&"run_end.tip.title")
	_play_again.text = tr(&"run_end.play_again")
	_meta_shop.text = tr(&"menu.meta_shop")
	_main_menu.text = tr(&"run_end.main_menu")
	_waves.icon.kind = EndIcon.Kind.FLAG
	_time.icon.kind = EndIcon.Kind.CLOCK
	_kills.icon.kind = EndIcon.Kind.KILLS
	_level.icon.kind = EndIcon.Kind.LEVEL
	_prestige.icon.kind = EndIcon.Kind.MEDAL
	_play_again.pressed.connect(_go.bind(GameState.AppState.RUN_LOADING))
	_meta_shop.pressed.connect(_go_to_shop)
	_main_menu.pressed.connect(_go.bind(GameState.AppState.MAIN_MENU))
	# The save has already added this run when the screen opens, so the balance and the best wave
	# are the new ones.
	var profile := SaveManager.get_section(&"profile")
	var summary := GameState.last_run_summary
	var best_by_start: Variant = profile.get("best_by_start", {})
	var best := -1
	if best_by_start is Dictionary and summary.has("start_wave"):
		best = int((best_by_start as Dictionary).get(str(summary.start_wave), -1))
	show_summary(GameState.last_run_end_type, summary, int(profile.get("prestige_balance", -1)), best)
	_play_again.grab_focus()


## Kept apart from _ready so the test scene can draw any summary. A balance below 0 leaves it out
## of the prestige line; best is the saved best wave for this start wave, below 0 when unknown.
func show_summary(end_type: StringName, summary: Dictionary, balance: int, best := -1) -> void:
	var survived: bool = StringName(summary.get("run_result", &"")) == SURVIVED
	var wave := int(summary.get("wave_index", summary.get("waves_cleared", 0)))
	var tone: Dictionary = SURVIVED_TONE if survived else DEFEAT_TONE
	_apply_tone(tone)
	_result.text = UiFormat.tr_fmt(&"run_end.result.survived" if survived else &"run_end.result.defeat", {"wave": wave})

	_cause_holder.visible = not survived and end_type != &""
	if _cause_holder.visible:
		_cause_text.text = tr(StringName("run_end.type." + String(end_type).to_lower()))

	_rank_row.visible = survived
	if survived:
		_rank.rank = RunRank.endless_rank(wave)
		_show_record(summary, best, tone)

	_waves.set_tile(str(int(summary.get("waves_cleared", 0))), tr(&"run_end.tile.waves"))
	_time.set_tile(UiFormat.time_mmss(float(summary.get("run_elapsed", 0.0))), tr(&"run_end.tile.time"))
	_kills.set_tile(str(int(summary.get("run_kills", 0))), tr(&"run_end.tile.kills"))
	_level.set_tile(UiFormat.tr_fmt(&"panel.tower.level", {"level": int(summary.get("commander_level", 0))}), tr(&"run_end.tile.level"))
	_prestige.set_tile(UiFormat.tr_fmt(&"summary.value.plus", {"value": int(summary.get("prestige_gain", 0))}),
		_prestige_detail(summary, balance))

	_tip.visible = not survived
	if _tip.visible:
		_tip_text.text = tr(StringName("run_end.tip.%d" % (_tip_rng.randi() % TIP_COUNT + 1)))

## The shop sits on the board in the menu room: back to the menu, which opens it there.
func _go_to_shop() -> void:
	GameState.open_shop_in_menu = true
	_go(GameState.AppState.MAIN_MENU)
	if GameState.current != GameState.AppState.MAIN_MENU:
		GameState.open_shop_in_menu = false


## New record: gold box, "Wave N (old record: wave M)". Otherwise the current best.
func _show_record(summary: Dictionary, best: int, tone: Dictionary) -> void:
	var is_new := bool(summary.get("new_record", false))
	var cleared := int(summary.get("waves_cleared", 0))
	var box := _record.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	box.bg_color = RECORD_FILL if is_new else tone.chip
	box.set_border_width_all(3 if is_new else 0)
	box.border_color = RECORD_LINE
	_record.add_theme_stylebox_override(&"panel", box)
	_record_icon.ink = RECORD_ICON if is_new else tone.ink
	_record_title.text = tr(&"run_end.record.new" if is_new else &"run_end.record.current")
	# TODO(Ender-Via): add previous_best (the saved best for this start wave, read before the run is added) to the run end summary; until then a new record shows without the old one.
	var previous := int(summary.get("previous_best", 0))
	if is_new and previous > 0:
		_record_value.text = UiFormat.tr_fmt(&"run_end.record.beaten", {"wave": cleared, "old": previous})
	else:
		_record_value.text = UiFormat.tr_fmt(&"run_end.record.wave", {"wave": cleared if is_new or best < 0 else maxi(best, cleared)})


## Name line of the prestige tile with how it was converted: collected, rate, start multiplier and
## the new balance.
func _prestige_detail(summary: Dictionary, balance: int) -> String:
	var parts := PackedStringArray([tr(&"run_end.tile.prestige")])
	if summary.has("prestige_pending"):
		parts.append(UiFormat.tr_fmt(&"run_end.prestige.conversion", {
			"collected": _collected_text(int(summary.prestige_pending), int(summary.get("wave_prestige_buffer", 0))),
			"rate": UiFormat.num(GameConfig.conversion_rate * 100.0),
			"mult": UiFormat.num(float(summary.get("start_mult", 1.0)), 2)}))
	if balance >= 0:
		parts.append(UiFormat.tr_fmt(&"run_end.prestige.balance", {"value": balance}))
	return " · ".join(parts)


## The prestige of the waves already summed up, plus the share of the unfinished wave.
func _collected_text(pending: int, buffer: int) -> String:
	if buffer <= 0:
		return str(pending)
	return UiFormat.tr_fmt(&"run_end.value.collected", {"pending": pending, "buffer": buffer,
		"ratio": UiFormat.num(GameConfig.prestige_buffer_ratio * 100.0)})


func _apply_tone(tone: Dictionary) -> void:
	var box := _panel.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	box.bg_color = Color(tone.panel, 0.97)
	box.border_color = tone.line
	_panel.add_theme_stylebox_override(&"panel", box)
	_result.add_theme_color_override(&"font_color", tone.title)
	var pill := _cause.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	pill.bg_color = tone.chip
	_cause.add_theme_stylebox_override(&"panel", pill)
	_cause_text.add_theme_color_override(&"font_color", tone.ink)
	_rank_label.add_theme_color_override(&"font_color", tone.ink)
	_record_value.add_theme_color_override(&"font_color", tone.ink)
	var tip := _tip.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	tip.bg_color = tone.chip
	_tip.add_theme_stylebox_override(&"panel", tip)
	_tip_text.add_theme_color_override(&"font_color", tone.ink)
	for tile: StatTile in [_waves, _time, _kills, _level, _prestige]:
		tile.set_tone(tone.chip, tone.disc, tone.ink)
	for button: Button in [_play_again, _meta_shop, _main_menu]:
		_style_pill(button, tone.button)


func _style_pill(button: Button, colour: Color) -> void:
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(30)
		box.content_margin_left = 30
		box.content_margin_right = 30
		box.content_margin_top = 10
		box.content_margin_bottom = 10
		match state:
			&"hover", &"pressed":
				box.bg_color = colour.lightened(0.15)
			&"focus":
				box.draw_center = false
				box.set_border_width_all(3)
				box.border_color = Color("#f2efe6")
				box.set_expand_margin_all(3)
			&"disabled":
				box.bg_color = Color(colour, 0.5)
			_:
				box.bg_color = colour
		button.add_theme_stylebox_override(state, box)
	for colour_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(colour_name, Color.WHITE)


## Esc goes to MainMenu.
func go_back() -> void:
	_go(GameState.AppState.MAIN_MENU)


## Accepts one press only and locks the buttons until the screen changes.
func _go(state: GameState.AppState) -> void:
	if GameState.change_state(state):
		for button in [_play_again, _meta_shop, _main_menu]:
			button.disabled = true


func get_rank() -> String:
	return _rank.rank if _rank_row.visible else ""
