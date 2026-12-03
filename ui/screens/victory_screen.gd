class_name VictoryScreen
extends Control
## Shown once when the boss of the victory wave dies. The game keeps running behind it: the panel
## closes by itself after victory_panel_time (real seconds, held while the game is paused) or on
## the |>> button, fades out and sends victory_continue_requested so the run goes on to endless.

const FADE_TIME := 0.35
const DEFAULT_PANEL_TIME := 5.0

var _left := 0.0
var _total := DEFAULT_PANEL_TIME
var _last_real := 0.0
var _closing := false
var _sent := false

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
	_title.text = tr(&"victory.title")
	_subtitle.text = tr(&"victory.subtitle")
	_rank_label.text = tr(&"victory.rank_label")
	_skip.tooltip_text = tr(&"victory.skip")
	_time.icon.kind = EndIcon.Kind.CLOCK
	_prestige.icon.kind = EndIcon.Kind.MEDAL
	_kills.icon.kind = EndIcon.Kind.KILLS
	_level.icon.kind = EndIcon.Kind.LEVEL
	_skip.pressed.connect(close)
	EventBus.run_victory.connect(_on_run_victory)
	EventBus.run_started.connect(hide)


func _on_run_victory(_wave_index: int, stats: Dictionary) -> void:
	show_stats(stats)


## Kept apart from the signal so the test scene can draw it without a run.
func show_stats(stats: Dictionary) -> void:
	var elapsed := float(stats.get("run_elapsed", 0.0))
	_time.set_tile(UiFormat.time_mmss(elapsed), tr(&"victory.tile.time"))
	_prestige.set_tile(str(int(stats.get("prestige_pending", 0))), tr(&"victory.tile.prestige"))
	_kills.set_tile(str(int(stats.get("run_kills", 0))), tr(&"victory.tile.kills"))
	_level.set_tile(UiFormat.tr_fmt(&"panel.tower.level", {"level": int(stats.get("commander_level", 0))}), tr(&"victory.tile.level"))
	_rank.rank = RunRank.victory_rank(elapsed)
	# TODO(kiezroth): read GameConfig.victory_panel_time directly once it is declared there.
	var configured: Variant = GameConfig.get(&"victory_panel_time")
	_total = float(configured) if configured != null else DEFAULT_PANEL_TIME
	_left = _total
	_last_real = TimeManager.real_time
	_closing = false
	_sent = false
	_skip.progress = 0.0
	_skip.disabled = false
	modulate.a = 1.0
	visible = true


func _process(_delta: float) -> void:
	var now := TimeManager.real_time
	var step := now - _last_real
	_last_real = now
	if not visible or _closing or _is_held():
		return
	_left -= step
	_skip.progress = clampf(1.0 - _left / _total, 0.0, 1.0) if _total > 0.0 else 1.0
	if _left <= 0.0:
		close()


## The countdown stands still while the game is paused for anything but this panel.
func _is_held() -> bool:
	# TODO(kiezroth): the wave side still pauses under REASON_VICTORY while this panel is open; once that pause is gone this is just TimeManager.is_paused.
	for reason in TimeManager.REASONS:
		if reason != TimeManager.REASON_VICTORY and TimeManager.has_pause_reason(reason):
			return true
	return false


## Fades out, then sends the run on to endless. Runs once per victory.
func close() -> void:
	if _closing or not visible:
		return
	_closing = true
	_skip.disabled = true
	var fade := create_tween().set_ignore_time_scale()
	fade.tween_property(self, ^"modulate:a", 0.0, FADE_TIME)
	fade.tween_callback(_finish)


func _finish() -> void:
	visible = false
	if _sent:
		return
	_sent = true
	EventBus.victory_continue_requested.emit()


func get_rank() -> String:
	return _rank.rank
