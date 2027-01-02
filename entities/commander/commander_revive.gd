class_name CommanderRevive
extends Node
## What happens when the commander falls: the Fortress pays, a short countdown runs while one of
## three buffs is picked, then the commander lands in the fortress quarter. The buff waits until
## the commander walks out through the gate and then lasts for a fixed game time. Child of the
## commander.

const BUFF_NONE := &""
const BUFF_NORMAL := &"NORMAL"
const BUFF_BOSS := &"BOSS"
const BUFF_ARMOR := &"ARMOR"
const BUFFS: Array[StringName] = [BUFF_NORMAL, BUFF_BOSS, BUFF_ARMOR]
const EPSILON := 0.000001

## True between the fall and the landing.
var counting: bool = false
var countdown_left: float = 0.0
## The card chosen during the countdown, BUFF_NONE while none is.
var picked: StringName = BUFF_NONE
var buff: StringName = BUFF_NONE
var buff_left: float = 0.0
## False while the buff waits inside the quarter.
var buff_running: bool = false

var _commander: CharacterBody3D
## Falls of this run, part of the seed of the random pick.
var _falls: int = 0
var _last_real_time: float = 0.0
var _last_game_time: float = 0.0


func _ready() -> void:
	_commander = get_parent() as CharacterBody3D
	EventBus.commander_died.connect(_on_commander_died)
	EventBus.revive_buff_pick_requested.connect(pick)
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.run_started.connect(reset)
	EventBus.run_ended.connect(_on_run_ended)
	_last_real_time = TimeManager.pausable_real_time
	_last_game_time = TimeManager.game_time


func _process(_delta: float) -> void:
	# The countdown is real time and the buff is game time; both stand still on a pause.
	var real_now := TimeManager.pausable_real_time
	var game_now := TimeManager.game_time
	var real_delta := maxf(0.0, real_now - _last_real_time)
	var game_delta := maxf(0.0, game_now - _last_game_time)
	_last_real_time = real_now
	_last_game_time = game_now
	tick_countdown(real_delta)
	tick_buff(game_delta)


## The countdown starts over from this many seconds.
func give_time(seconds: float) -> void:
	if not counting:
		return
	countdown_left = seconds
	EventBus.revive_countdown_changed.emit(countdown_left)


func tick_countdown(seconds: float) -> void:
	if not counting or seconds <= 0.0:
		return
	var shown := ceili(countdown_left - EPSILON)
	countdown_left = maxf(0.0, countdown_left - seconds)
	if countdown_left <= EPSILON:
		_finish()
	elif ceili(countdown_left - EPSILON) != shown:
		EventBus.revive_countdown_changed.emit(countdown_left)


func tick_buff(seconds: float) -> void:
	if not buff_running or seconds <= 0.0:
		return
	var shown := ceili(buff_left - EPSILON)
	buff_left = maxf(0.0, buff_left - seconds)
	if buff_left <= EPSILON:
		_clear_buff()
	elif ceili(buff_left - EPSILON) != shown:
		_send_buff()


## The first card chosen during the countdown stays.
func pick(id: StringName) -> void:
	if not counting or picked != BUFF_NONE or not BUFFS.has(id):
		return
	picked = id
	EventBus.revive_buff_picked.emit(id)


## Factor on the commander's own damage against a target, 1 without a matching buff.
func get_dealt_mult(is_boss: bool) -> float:
	if buff_running and buff == BUFF_BOSS and is_boss:
		return 1.0 + GameConfig.revive_buff_boss_damage_pct
	if buff_running and buff == BUFF_NORMAL and not is_boss:
		return 1.0 + GameConfig.revive_buff_normal_damage_pct
	return 1.0


func get_armor_bonus() -> float:
	return GameConfig.revive_buff_armor_pct if buff_running and buff == BUFF_ARMOR else 0.0


func reset() -> void:
	counting = false
	countdown_left = 0.0
	picked = BUFF_NONE
	_falls = 0
	_clear_buff()


func _on_run_ended(_end_type: StringName, _summary: Dictionary) -> void:
	counting = false
	_clear_buff()


func _on_commander_died() -> void:
	if counting or not _commander.is_dead:
		return
	_clear_buff()
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	if fortress != null:
		var run := get_tree().get_first_node_in_group(&"run_state") as RunState
		var paid: float = run.fall_cost_mult if run != null else 1.0
		fortress.apply_death_penalty(GameModeData.of_run(get_tree()).get_fall_cost() * paid)
		# The price was the last of the Fortress: the run is over, nobody comes back.
		if fortress.is_destroyed():
			return
	_falls += 1
	counting = true
	# The countdown and the buff pick run on real time: the game goes back to x1 so nothing moves
	# faster than the clock the player reads.
	TimeManager.reset_time_scale()
	picked = BUFF_NONE
	countdown_left = GameConfig.revive_countdown
	_last_real_time = TimeManager.pausable_real_time
	EventBus.revive_countdown_changed.emit(countdown_left)


func _finish() -> void:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	counting = false
	if (fortress != null and fortress.is_destroyed()) or (run_state != null and run_state.is_run_ended()):
		return
	if picked == BUFF_NONE:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([run_state.run_seed if run_state != null else 0, "revive", _falls])
		picked = BUFFS[rng.randi_range(0, BUFFS.size() - 1)]
		EventBus.revive_buff_picked.emit(picked)
	buff = picked
	buff_left = GameConfig.revive_buff_duration + (run_state.revive_buff_add if run_state != null else 0.0)
	buff_running = false
	_commander.revive()
	_send_buff()
	EventBus.commander_revived.emit()


## Walking out through the gate starts the clock of a waiting buff.
func _on_town_state_changed(inside: bool) -> void:
	if inside or buff == BUFF_NONE or buff_running:
		return
	buff_running = true
	_last_game_time = TimeManager.game_time
	_send_buff()


func _clear_buff() -> void:
	if buff == BUFF_NONE:
		return
	buff = BUFF_NONE
	buff_left = 0.0
	buff_running = false
	_send_buff()


func _send_buff() -> void:
	EventBus.revive_buff_changed.emit(buff, buff_left, buff_running)
