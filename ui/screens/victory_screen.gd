class_name VictoryScreen
extends Control
## Shown once a run, when the boss of the victory wave dies: with a hidden boss to come it is the fake victory
## before it, and the fall of that one brings no second panel. The game keeps running behind it, but the commander
## stands and no sword is pulled out (EventBus.victory_hold_changed). The panel
## closes by itself after victory_panel_time (real seconds, held while the game is paused) or on
## the |>> button, fades out and sends victory_continue_requested so the run goes on to endless.
## It opens like the run end screen: the panel and its boxes drop in, then the words fall into place
## one by one and the prestige counts up from 0. The countdown starts once the opening is over.
## Opened while the HUD is hidden (the Hazard exit cutscene hides every other layer), it waits for
## the HUD to show again: the containers do not lay out a hidden panel, so an opening run then would
## drop every box from the wrong place.
## While shown it asks for the mouse cursor, so the third-person view lets go of it and |>> can be clicked.

const BOARD := preload("res://ui/screens/parts/run_board.gd")
const CURSOR_FREE_GROUP := &"frees_cursor"
const FADE_TIME := 0.35
## Opening: how far boxes and words fall, how long each takes, and the wait between two of them.
## The boxes keep the time of the swords, which both results share.
const SWORDS := preload("res://ui/screens/parts/result_swords.gd")
const FRAME_DROP := 60.0
const TEXT_DROP := 26.0
const TEXT_TIME := 0.26
const TEXT_GAP := 0.07
## Seconds the prestige takes to count up from 0.
const COUNT_TIME := 0.7

var _left := 0.0
var _total := 0.0
var _last_real := 0.0
var _closing := false
var _sent := false
var _prestige_value := 0
## The opening: which run of it is current, whether it is still going, every node it moves with
## its resting position, and its tweens.
var _intro_id := 0
var _intro_running := false
var _intro_rests: Dictionary[Control, Vector2] = {}
var _intro_tweens: Array[Tween] = []
## Counts the fake victories and the runs, so one that waits for the skill wheel is dropped with its run.
var _fake_id := 0
## Shown but not opened yet: the HUD was hidden when the victory came.
var _open_pending := false

@onready var _panel: PanelContainer = %Panel
@onready var _swords: SWORDS = %ResultSwords
@onready var _stats_bar: Control = %StatsBar
## True while the panel shows the fake victory before the hidden boss.
var _fake: bool = false
## The fake victory was shown in this run.
var _was_fake := false

@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _time: StatTile = %TimeTile
@onready var _prestige: StatTile = %PrestigeTile
@onready var _kills: StatTile = %KillsTile
@onready var _level: StatTile = %LevelTile
@onready var _rank: InkRank = %Rank
@onready var _rank_label: Label = %RankLabel
@onready var _skip: SkipButton = %Skip


func _ready() -> void:
	visible = false
	_stats_bar.add_theme_stylebox_override(&"panel", BOARD.plate(18, 18))
	if PhoneInput.enabled:
		_panel.custom_minimum_size.x = 1580
		_subtitle.add_theme_font_size_override(&"font_size", 36)
		_rank_label.add_theme_font_size_override(&"font_size", 32)
		_skip.custom_minimum_size = Vector2(124, 124)
		%FooterLeft.custom_minimum_size.x = _skip.custom_minimum_size.x
	_title.text = tr(&"victory.title")
	_subtitle.text = tr(&"victory.subtitle")
	_rank_label.text = tr(&"victory.rank_label")
	_skip.tooltip_text = tr(&"victory.skip")
	_skip.pressed.connect(close)
	EventBus.run_victory.connect(_on_run_victory)
	EventBus.hidden_victory_shown.connect(_on_hidden_victory_shown)
	EventBus.run_started.connect(_on_run_started)


func _on_run_started() -> void:
	_fake_id += 1
	_open_pending = false
	_was_fake = false
	_finish_intro()
	_release_cursor()
	hide()


func _release_cursor() -> void:
	if is_in_group(CURSOR_FREE_GROUP):
		remove_from_group(CURSOR_FREE_GROUP)
		EventBus.victory_hold_changed.emit(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _open_pending and is_visible_in_tree():
		_open_pending = false
		_play_intro()


func _on_run_victory(_wave_index: int, stats: Dictionary) -> void:
	if _was_fake:
		return
	_fake = false
	show_stats(stats)


## The last wave's victory before the hidden boss: it looks the same, but closing it starts the glitch.
## The skill wheel of the last boss comes first.
func _on_hidden_victory_shown(stats: Dictionary) -> void:
	_fake_id += 1
	var id := _fake_id
	while _is_wheel_ahead():
		await get_tree().process_frame
		if not is_inside_tree() or id != _fake_id:
			return
	_fake = true
	_was_fake = true
	show_stats(stats)


func _is_wheel_ahead() -> bool:
	var wheel := get_tree().get_first_node_in_group(&"boss_wheel_service") as BossWheelService
	return wheel != null and (wheel.is_waiting() or wheel.is_open())


## Kept apart from the signal so the test scene can draw it without a run.
func show_stats(stats: Dictionary) -> void:
	var elapsed := float(stats.get("run_elapsed", 0.0))
	_time.set_tile(UiFormat.time_mmss(elapsed), tr(&"victory.tile.time"))
	_prestige_value = int(stats.get("prestige_pending", 0))
	_set_prestige(_prestige_value)
	_kills.set_tile(str(int(stats.get("run_kills", 0))), tr(&"victory.tile.kills"))
	_level.set_tile(UiFormat.tr_fmt(&"panel.tower.level", {"level": int(stats.get("commander_level", 0))}), tr(&"victory.tile.level"))
	_rank.rank = RunRank.victory_rank(elapsed)
	_total = GameConfig.victory_panel_time
	_left = _total
	_last_real = TimeManager.real_time
	_closing = false
	_sent = false
	_skip.progress = 0.0
	_skip.disabled = false
	modulate.a = 1.0
	visible = true
	add_to_group(CURSOR_FREE_GROUP)
	EventBus.victory_hold_changed.emit(true)
	if not is_visible_in_tree():
		_open_pending = true
		return
	_open_pending = false
	_play_intro()


func _process(_delta: float) -> void:
	var now := TimeManager.real_time
	var step := now - _last_real
	_last_real = now
	if not visible or _closing or _intro_running or _open_pending or _is_held():
		return
	_left -= step
	_skip.progress = clampf(1.0 - _left / _total, 0.0, 1.0) if _total > 0.0 else 1.0
	if _left <= 0.0:
		close()


## The countdown stands still while the game is paused; the panel itself pauses nothing.
func _is_held() -> bool:
	return TimeManager.is_paused


## Fades out, then sends the run on to endless. Runs once per victory.
func close() -> void:
	if _closing or not visible:
		return
	_closing = true
	_skip.disabled = true
	_finish_intro()
	var fade := create_tween().set_ignore_time_scale()
	fade.tween_property(self, ^"modulate:a", 0.0, FADE_TIME)
	fade.tween_callback(_finish)


func _finish() -> void:
	visible = false
	_release_cursor()
	if _sent:
		return
	_sent = true
	if _fake:
		_fake = false
		EventBus.hidden_victory_closed.emit()
		return
	EventBus.victory_continue_requested.emit()


func _set_prestige(value: int) -> void:
	_prestige.set_tile(str(value), tr(&"victory.tile.prestige"))


## Boxes first, then the words in reading order; the prestige counts up on its turn.
func _play_intro() -> void:
	_finish_intro()
	_intro_id += 1
	var id := _intro_id
	# The countdown waits for the opening, also while the screen waits to be drawn.
	_intro_running = true
	var frames: Array[Control] = [_panel, _stats_bar]
	var words: Array[Control] = [_title, _subtitle, _time, _prestige, _kills, _level, _rank, _rank_label, _skip]
	for node: Control in frames + words:
		node.modulate.a = 0.0
	_set_prestige(0)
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
	for node: Control in frames + words:
		_intro_rests[node] = node.position
	_intro_running = true
	var words_after := _swords.start(true, frames.size())
	for node in frames:
		_drop(node, FRAME_DROP, SWORDS.FRAME_TIME)
		if not await _wait(SWORDS.FRAME_GAP, id):
			return
	if not await _wait(words_after, id):
		return
	for node in words:
		_drop(node, TEXT_DROP, TEXT_TIME)
		if node == _prestige:
			_tween().tween_method(func(value: float) -> void: _set_prestige(roundi(value)),
				0.0, float(_prestige_value), COUNT_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		if not await _wait(TEXT_GAP, id):
			return
	if not await _wait(TEXT_TIME, id):
		return
	_finish_intro()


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


## Waits real seconds; false when a newer opening or the close took over meanwhile.
func _wait(seconds: float, id: int) -> bool:
	await get_tree().create_timer(seconds, true, false, true).timeout
	return id == _intro_id


## Puts everything where it rests at once: the end of the opening, the close, a newer opening.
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
	_set_prestige(_prestige_value)
	_intro_running = false
	# The countdown starts from now, not from when the panel opened.
	_last_real = TimeManager.real_time


func get_rank() -> String:
	return _rank.rank
