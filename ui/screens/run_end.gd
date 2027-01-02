extends Control
## The last wave, battle stats and prestige for defeat, endless and won runs.
## A won run (a mode that ends at the victory wave) is ranked by its time.
## Defeat shows the cause and a tactical tip. Endless shows rank and record instead.
## A campaign map (GameModeData.campaign_map) leaves out the waves and the record, won or lost.
## It opens in steps: the panel and its boxes drop in first, then the words fall into place one by
## one in reading order. On the balance line the old balance shows with the gain beside it; the gain
## fades and every digit that changes drops out for the new one. A click or key skips to the end.

const SURVIVED := &"SURVIVED"
const COOP_SCENE := "res://levels/coop/coop_game.tscn"
const TIP_COUNT := 8

const BOARD := preload("res://ui/screens/parts/run_board.gd")
## Record box: fill and line for a new record; an old record sits on a plain dark box.
const RECORD_FILL := Color("#393022")
const RECORD_LINE := Color("#E8C25A")
const RECORD_PLAIN := Color(0, 0, 0, 0.22)

## Opening: how far boxes and words fall, how long each takes, and the wait between two of them.
## The boxes keep the time of the swords, which both results share.
const SWORDS := preload("res://ui/screens/parts/result_swords.gd")
const FRAME_DROP := 60.0
const TEXT_DROP := 26.0
const TEXT_TIME := 0.26
const TEXT_GAP := 0.07
## How long the gain stays beside the old balance before it fades into it.
const GAIN_HOLD := 0.55
const GAIN_FADE := 0.25

## UI only, never the gameplay RNG.
var _tip_rng := RandomNumberGenerator.new()
## The opening: which run of it is current (a newer one stops an older one), whether it is still
## going, every node it moves with its resting position, and its tweens.
var _intro_id := 0
var _intro_running := false
var _intro_rests: Dictionary[Control, Vector2] = {}
var _intro_tweens: Array[Tween] = []
## Balance before and after this run, below 0 when the save gave none.
var _from_balance := -1
var _to_balance := -1

## Colour of the chest line and the seconds it waits before it fades in.
@export var chests_color := Color(1.0, 0.82, 0.4, 1.0)
@export var chests_delay := 1.4

var _chests_line: Label
## The map the next map button starts, &"" without one.
var _next_map := &""

@onready var _board: BOARD = %RunBoard
@onready var _swords: SWORDS = %ResultSwords
@onready var _result: Label = %Result
@onready var _hero_label: Label = %HeroLabel
@onready var _hero_wave: Label = %HeroWave
@onready var _cause_holder: Control = %CauseHolder
@onready var _cause_text: Label = %CauseText
@onready var _rank_row: Control = %RankRow
@onready var _rank: InkRank = %Rank
@onready var _rank_label: Label = %RankLabel
@onready var _record: PanelContainer = %Record
@onready var _record_title: Label = %RecordTitle
@onready var _record_value: Label = %RecordValue
@onready var _waves: StatTile = %WavesTile
@onready var _time: StatTile = %TimeTile
@onready var _kills: StatTile = %KillsTile
@onready var _level: StatTile = %LevelTile
@onready var _panel: PanelContainer = %Panel
@onready var _prestige_title: Label = %PrestigeTitle
@onready var _balance: Control = %Balance
@onready var _balance_number: RollingNumber = %BalanceNumber
@onready var _gain_label: Label = %Gain
@onready var _formula: Control = %Formula
@onready var _collected: StatTile = %CollectedTerm
@onready var _rate: StatTile = %RateTerm
@onready var _mult: StatTile = %MultTerm
@onready var _gain: StatTile = %ResultTerm
@onready var _tip: PanelContainer = %Tip
@onready var _tip_title: Label = %TipTitle
@onready var _tip_text: Label = %TipText
@onready var _next: Button = %NextMap
@onready var _play_again: Button = %PlayAgain
@onready var _meta_shop: Button = %MetaShop
@onready var _main_menu: Button = %MainMenu


func _ready() -> void:
	_tip_rng.randomize()
	_rank_label.text = tr(&"run_end.rank_label")
	_tip_title.text = tr(&"run_end.tip.title")
	%BalanceLabel.text = tr(&"run_end.prestige.balance")
	_next.text = tr(&"run_end.next_map")
	_play_again.text = tr(&"run_end.play_again")
	_meta_shop.text = tr(&"menu.meta_shop")
	_main_menu.text = tr(&"run_end.main_menu")
	_next.pressed.connect(_go_to_next_map)
	if _is_coop():
		_play_again.pressed.connect(_go_to_coop)
		_main_menu.text = tr(&"coop.to_menu")
	else:
		_play_again.pressed.connect(_go.bind(GameState.AppState.RUN_LOADING))
	_meta_shop.pressed.connect(_go_to_shop)
	_main_menu.pressed.connect(_go_to_map)
	_style_summary()
	# The save has already added this run when the screen opens, so the balance and the best wave
	# are the new ones.
	var profile := SaveManager.get_section(&"profile")
	var summary := GameState.last_run_summary
	var best := -1
	if summary.has("start_wave"):
		best = SaveManager.best_wave(StringName(summary.get("mode", GameModeData.ENDLESS)), int(summary.start_wave))
	show_summary(GameState.last_run_end_type, summary, int(profile.get("prestige_balance", -1)), best)


func _style_summary() -> void:
	var phone := PhoneInput.enabled
	_panel.custom_minimum_size.x = 1680.0 if phone else 1260.0
	%StatsBar.add_theme_stylebox_override(&"panel", BOARD.plate(18, 10))
	var strip := BOARD.plate(24, 12)
	strip.bg_color = Color("#342532")
	strip.border_color = Color("#a47c48")
	%PrestigeStrip.add_theme_stylebox_override(&"panel", strip)
	BOARD.add_medal(_prestige_title.get_parent(), 66 if phone else 56)
	_style_buttons()
	if phone:
		_cause_text.add_theme_font_size_override(&"font_size", 34)
		_hero_label.add_theme_font_size_override(&"font_size", 36)
		_prestige_title.add_theme_font_size_override(&"font_size", 40)
		%BalanceLabel.add_theme_font_size_override(&"font_size", 32)
		for label: Label in [_tip_text, _tip_title, _rank_label, _record_title, _record_value]:
			label.add_theme_font_size_override(&"font_size", 30)


func _buttons() -> Array[Button]:
	return [_next, _play_again, _meta_shop, _main_menu]


## The button that stands out and takes the focus: the next map when there is one.
func _primary() -> Button:
	return _next if _next.visible else _play_again


func _style_buttons() -> void:
	var primary := _primary()
	for button in _buttons():
		BOARD.button_style(button, button == primary)


## Kept apart from _ready so the test scene can draw any summary. A balance below 0 leaves it out
## of the prestige line; best is the saved best wave for this start wave, below 0 when unknown.
func show_summary(end_type: StringName, summary: Dictionary, balance: int, best := -1) -> void:
	var survived: bool = StringName(summary.get("run_result", &"")) == SURVIVED
	var won := end_type == GameState.VICTORY
	var wave := int(summary.get("wave_index", summary.get("waves_cleared", 0)))
	_board.won = survived
	_result.text = UiFormat.tr_fmt(&"run_end.result.survived" if survived else &"run_end.result.defeat", {"wave": wave})
	if won:
		_result.text = tr(&"victory.title")
	_hero_label.text = tr(&"run_end.hero.won" if won else &"run_end.hero.survived" if survived else &"run_end.hero.defeat")
	_hero_wave.text = str(wave)

	_cause_holder.visible = not survived and end_type != &""
	if _cause_holder.visible:
		_cause_text.text = tr(StringName("run_end.type." + String(end_type).to_lower()))

	var campaign := GameModeData.load_mode(StringName(summary.get("mode", GameModeData.ENDLESS))).campaign_map
	_hero_label.visible = not campaign
	_hero_wave.visible = not campaign
	_waves.visible = not campaign
	%Divider1.visible = not campaign
	_record.visible = not campaign
	# Without a win the rank counts waves.
	_rank_row.visible = survived and (won or not campaign)
	%Hero.visible = _rank_row.visible or not campaign
	if survived:
		_rank.rank = RunRank.victory_rank(float(summary.get("run_elapsed", 0.0))) if won else RunRank.endless_rank(wave)
		_rank_label.text = tr(&"victory.rank_label" if won else &"run_end.rank_label")
		_show_record(summary, best)

	_waves.set_tile(str(int(summary.get("waves_cleared", 0))), tr(&"run_end.tile.waves"))
	_time.set_tile(UiFormat.time_mmss(float(summary.get("run_elapsed", 0.0))), tr(&"run_end.tile.time"))
	_kills.set_tile(str(int(summary.get("run_kills", 0))), tr(&"run_end.tile.kills"))
	_level.set_tile(UiFormat.tr_fmt(&"panel.tower.level", {"level": int(summary.get("commander_level", 0))}), tr(&"run_end.tile.level"))
	_show_prestige(summary, balance)
	_show_chests(summary)
	_show_next_map(won, summary)
	if bool(summary.get("coop", false)):
		_hide_account()

	_tip.visible = not survived
	if _tip.visible:
		_tip_text.text = tr(StringName("run_end.tip.%d" % (_tip_rng.randi() % TIP_COUNT + 1)))
	_play_intro()

## The chests of the run in one line above the prestige strip, which
## fades in after the rest of the board. Hidden when the run gave none.
func _show_chests(summary: Dictionary) -> void:
	if _chests_line == null:
		_chests_line = Label.new()
		_chests_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_chests_line.add_theme_font_size_override(&"font_size", 28)
		_chests_line.add_theme_color_override(&"font_color", chests_color)
		var strip := _formula.get_parent().get_parent()
		strip.get_parent().add_child(_chests_line)
		strip.get_parent().move_child(_chests_line, strip.get_index())
	var parts: Array[String] = []
	var chests: Dictionary = summary.get("chests", {})
	for chest_id in chests:
		var chest := ChestData.load_chest(StringName(chest_id))
		if chest != null and int(chests[chest_id]) > 0:
			parts.append("%s x%d" % [tr(chest.name_key), int(chests[chest_id])])
	_chests_line.text = UiFormat.tr_fmt(&"run_end.chests", {"list": ", ".join(parts)})
	_chests_line.visible = not parts.is_empty()
	_chests_line.modulate.a = 0.0
	if _chests_line.visible:
		create_tween().tween_property(_chests_line, ^"modulate:a", 1.0, 0.6).set_delay(chests_delay)


## A co-op run counts for no account: no prestige, chests, record or shop on its board, and
## no next map, which would start a run alone.
func _hide_account() -> void:
	(%PrestigeStrip as Control).hide()
	_chests_line.hide()
	_record.hide()
	_meta_shop.hide()
	_next.hide()
	_style_buttons()


func _is_coop() -> bool:
	return bool(GameState.last_run_summary.get("coop", false))


## Again with others: back to the rooms.
func _go_to_coop() -> void:
	if ScreenManager.is_fading():
		return
	GameState.current = GameState.AppState.MAIN_MENU
	ScreenManager.change_scene(COOP_SCENE)


## Only a won map of the campaign with an open map after it offers to go on.
func _show_next_map(won: bool, summary: Dictionary) -> void:
	_next_map = GameModeData.next_map(StringName(summary.get("mode", GameModeData.ENDLESS))) if won else &""
	_next.visible = _next_map != &"" and RunLoader.mode_unlocked(_next_map)
	_style_buttons()


func _go_to_next_map() -> void:
	var played := RunLoader.mode_id
	RunLoader.mode_id = _next_map
	RunLoader.wants_opening = true
	_go(GameState.AppState.RUN_LOADING)
	# Refused while a fade runs: Play again must still start the map just played.
	if GameState.current != GameState.AppState.RUN_LOADING:
		RunLoader.mode_id = played
		RunLoader.wants_opening = false


## The shop sits on the board in the menu room: back to the menu, which opens it there.
func _go_to_shop() -> void:
	GameState.open_shop_in_menu = true
	_go(GameState.AppState.MAIN_MENU)
	if GameState.current != GameState.AppState.MAIN_MENU:
		GameState.open_shop_in_menu = false


## Back to the map of the menu, where the run was chosen. A co-op run was chosen in a room: the menu alone.
func _go_to_map() -> void:
	GameState.open_map_in_menu = not _is_coop()
	_go(GameState.AppState.MAIN_MENU)
	if GameState.current != GameState.AppState.MAIN_MENU:
		GameState.open_map_in_menu = false


## New record: gold box, "Wave N (old record: wave M)". Otherwise the current best.
func _show_record(summary: Dictionary, best: int) -> void:
	var is_new := bool(summary.get("new_record", false))
	var cleared := int(summary.get("waves_cleared", 0))
	var box := _record.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	box.bg_color = RECORD_FILL if is_new else RECORD_PLAIN
	box.set_border_width_all(3 if is_new else 0)
	box.border_color = RECORD_LINE
	_record.add_theme_stylebox_override(&"panel", box)
	_record_title.text = tr(&"run_end.record.new" if is_new else &"run_end.record.current")
	# TODO(Ender-Via): add previous_best (the saved best for this start wave, read before the run is added) to the run end summary; until then a new record shows without the old one.
	var previous := int(summary.get("previous_best", 0))
	if is_new and previous > 0:
		_record_value.text = UiFormat.tr_fmt(&"run_end.record.beaten", {"wave": cleared, "old": previous})
	else:
		_record_value.text = UiFormat.tr_fmt(&"run_end.record.wave", {"wave": cleared if is_new or best < 0 else maxi(best, cleared)})


## The prestige earned in large type with the new balance beside it, and under them the sum that
## made it: collected, times the conversion rate, times the start wave multiplier.
func _show_prestige(summary: Dictionary, balance: int) -> void:
	var gain_value := int(summary.get("prestige_gain", 0))
	var gain := UiFormat.tr_fmt(&"summary.value.plus", {"value": gain_value})
	_prestige_title.text = tr(&"run_end.tile.prestige")
	_gain_label.text = gain
	_balance.visible = balance >= 0
	_to_balance = balance
	_from_balance = maxi(balance - gain_value, 0) if balance >= 0 else -1
	_balance_number.set_number(maxi(balance, 0))
	_formula.visible = summary.has("prestige_pending")
	if not _formula.visible:
		return
	_collected.set_tile(_collected_text(int(summary.prestige_pending), int(summary.get("wave_prestige_buffer", 0))),
		tr(&"run_end.prestige.collected"))
	_rate.set_tile(UiFormat.num(GameConfig.conversion_rate * 100.0) + "%", tr(&"run_end.prestige.rate"))
	_mult.set_tile(UiFormat.num(float(summary.get("start_mult", 1.0)), 2),
		tr(&"run_end.prestige.mult"))
	_gain.set_tile(gain, tr(&"run_end.prestige.result"))


## The prestige of the waves already summed up, plus the share of the unfinished wave.
func _collected_text(pending: int, buffer: int) -> String:
	if buffer <= 0:
		return str(pending)
	return UiFormat.tr_fmt(&"run_end.value.collected", {"pending": pending, "buffer": buffer,
		"ratio": UiFormat.num(GameConfig.prestige_buffer_ratio * 100.0)})


## Boxes first, then the words in reading order; the balance rolls on its turn.
func _play_intro() -> void:
	_finish_intro()
	_intro_id += 1
	var id := _intro_id
	var frames := _intro_frames()
	var words := _intro_words()
	for node: Control in frames + words:
		node.modulate.a = 0.0
	_gain_label.modulate.a = 0.0
	if _balance.visible:
		_balance_number.set_number(_from_balance)
	# The containers place their children at the end of the frame the texts changed in.
	await get_tree().process_frame
	await get_tree().process_frame
	# A hidden layer is not laid out: the Hazard exit cinematic hides every layer while the boss
	# that ends the victory wave falls. Wait until the screen is drawn, then let the containers sort.
	while is_inside_tree() and not is_visible_in_tree():
		await get_tree().process_frame
		if id != _intro_id:
			return
	await get_tree().process_frame
	if id != _intro_id:
		return
	for node: Control in frames + words + [_gain_label]:
		_intro_rests[node] = node.position
	_intro_running = true
	var words_after := _swords.start(_board.won, frames.size())
	for node in frames:
		_drop(node, FRAME_DROP, SWORDS.FRAME_TIME)
		if not await _wait(SWORDS.FRAME_GAP, id):
			return
	if not await _wait(words_after, id):
		return
	for node in words:
		_drop(node, TEXT_DROP, TEXT_TIME)
		if node == _balance_number and not await _roll_balance(id):
			return
		if not await _wait(TEXT_GAP, id):
			return
	_intro_running = false
	_focus_first()


## The gain lands beside the old balance, waits, fades, and the digits roll to the new balance.
func _roll_balance(id: int) -> bool:
	if not await _wait(TEXT_TIME, id):
		return false
	_drop(_gain_label, TEXT_DROP, TEXT_TIME)
	if not await _wait(TEXT_TIME + GAIN_HOLD, id):
		return false
	var fade := _tween()
	fade.tween_property(_gain_label, ^"modulate:a", 0.0, GAIN_FADE)
	# Awaited as a call, not through rolled: with no digit to change it returns at once.
	await _balance_number.roll_to(_to_balance)
	return id == _intro_id


## The boxes, outermost first, that are shown this time.
func _intro_frames() -> Array[Control]:
	var frames: Array[Control] = []
	for node: Control in [_panel, %StatsBar, %PrestigeStrip, _formula, _record]:
		if node == _panel or _shown(node):
			frames.append(node)
	return frames


## The words in reading order that are shown this time.
func _intro_words() -> Array[Control]:
	var all: Array[Control] = [_result, _cause_holder, _hero_label, _hero_wave, _rank, _rank_label,
		_record_title, _record_value, _waves, _time, _kills, _level, _prestige_title, %BalanceLabel, _balance_number]
	for child in _formula.get_child(0).get_children():
		all.append(child as Control)
	all.append_array([_tip_title, _tip_text])
	all.append_array(_buttons())
	var words: Array[Control] = []
	for node in all:
		if _shown(node):
			words.append(node)
	return words


## Visible itself and up the tree as far as the panel, before the panel is laid out or drawn.
func _shown(node: Control) -> bool:
	var at: Node = node
	while at != null and at != self:
		if at is CanvasItem and not (at as CanvasItem).visible:
			return false
		at = at.get_parent()
	return true


func _drop(node: Control, distance: float, time: float) -> void:
	var rest: Vector2 = _intro_rests.get(node, node.position)
	node.position = rest - Vector2(0.0, distance)
	var tween := _tween().set_parallel()
	tween.tween_property(node, ^"position", rest, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, ^"modulate:a", 1.0, time * 0.7)


func _tween() -> Tween:
	var tween := create_tween().set_ignore_time_scale()
	_intro_tweens.append(tween)
	return tween


## Waits real seconds; false when a newer opening or a skip took over meanwhile.
func _wait(seconds: float, id: int) -> bool:
	await get_tree().create_timer(seconds, true, false, true).timeout
	return id == _intro_id


## Puts everything where it rests at once: the skip, and the start of a newer opening.
func _finish_intro() -> void:
	_swords.settle()
	_intro_id += 1
	for tween in _intro_tweens:
		if tween.is_valid():
			tween.kill()
	_intro_tweens.clear()
	for node: Control in _intro_rests:
		if is_instance_valid(node):
			node.position = _intro_rests[node]
			node.modulate.a = 1.0
			# A box sorted again since the rest was taken: its container puts it right.
			var holder := node.get_parent() as Container
			if holder != null:
				holder.queue_sort()
	_intro_rests.clear()
	_gain_label.modulate.a = 0.0
	if _to_balance >= 0:
		_balance_number.set_number(_to_balance)
	if _intro_running:
		_focus_first()
	_intro_running = false


## The primary button takes the focus once the buttons are on screen, so the key that skips the opening
## cannot press it.
func _focus_first() -> void:
	if get_viewport().gui_get_focus_owner() == null:
		_primary().grab_focus()


## _input, not _unhandled_input: the skip press must not reach a button underneath.
func _input(event: InputEvent) -> void:
	if not _intro_running or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton \
			or event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		_finish_intro()


## Esc goes to the map as well.
func go_back() -> void:
	_go_to_map()


## Accepts one press only and locks the buttons until the screen changes.
func _go(state: GameState.AppState) -> void:
	if GameState.change_state(state):
		for button in _buttons():
			button.disabled = true


func get_rank() -> String:
	return _rank.rank if _rank_row.visible else ""
