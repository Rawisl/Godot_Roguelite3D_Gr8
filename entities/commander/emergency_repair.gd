class_name EmergencyRepair
extends Node
## The one Fortress repair: key R on the HUD and the button of the Fortress panel
## both end here. It runs in combat or PREP when three things hold: a charge is
## left and the cooldown is over, the run has repair_mithril_cost Mithril, and the commander is
## near the Fortress (DeployLocator.is_near_fortress). One repair takes a charge and the Mithril,
## heals emg_repair_heal_pct of max HP and starts the cooldown, all in one step.
## A boss killed on the map gives one charge back in the frame it dies, unless the Fortress or the
## commander falls in that same frame (whichever signal comes first).
##
## The node keeps working while the game is paused so it can refuse the key with a reason.
## It is a child of the commander and finds the Fortress through the "fortress" group.

const SKILL_ID: StringName = &"emg_repair"
const FORTRESS_GROUP: StringName = &"fortress"
const GROUP: StringName = &"emergency_repair"

# Refusal reasons. The three conditions are listed together when several are
# missing; the other reasons stand alone.
const REASON_PAUSED: StringName = &"PAUSED"
const REASON_BOSS_INTRO: StringName = &"BOSS_INTRO"
const REASON_FORTRESS_UNAVAILABLE: StringName = &"FORTRESS_DOWN"
const REASON_FORTRESS_FULL: StringName = &"FORTRESS_FULL"
const REASON_NO_CHARGE: StringName = &"NO_CHARGE"
const REASON_NO_MITHRIL: StringName = &"NO_MITHRIL"
const REASON_NOT_NEAR: StringName = &"NOT_NEAR_FORTRESS"
## Co-op: the line to the server is broken.
const REASON_NO_LINE: StringName = &"NO_LINE"
## Reason -> text key for the HUD slot and the Fortress panel. Each text may use {value} (Mithril).
const REASON_TEXT_KEYS := {
	REASON_PAUSED: &"repair.reason.paused",
	REASON_BOSS_INTRO: &"repair.reason.paused",
	REASON_FORTRESS_UNAVAILABLE: &"repair.reason.broken",
	REASON_FORTRESS_FULL: &"repair.reason.full",
	REASON_NO_CHARGE: &"repair.reason.no_charge",
	REASON_NO_MITHRIL: &"repair.reason.no_mithril",
	REASON_NOT_NEAR: &"repair.reason.not_near",
	REASON_NO_LINE: &"coop.reconnecting",
}

var charges: int = 0
## Extra share of max HP healed on top of the base. The run setup sets it from the meta shop.
## Charges and cooldown have no such hook on purpose: nothing may change them.
var heal_bonus_pct: float = 0.0

var _cooldown_left: float = 0.0
var _last_game_time: float = 0.0
var _last_whole_second: int = 0
## A boss died this frame; its charge is granted at the end of the frame, after the loss check.
var _charge_pending: bool = false
## The Fortress fell in this run.
var _run_lost: bool = false
## The win has the screen: the key does nothing.
var _is_won := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	EventBus.run_started.connect(reset)
	# The room boss sends no boss_defeated, so it never gives a charge.
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.fortress_destroyed.connect(_on_run_lost)
	EventBus.victory_hold_changed.connect(func(is_held: bool) -> void: _is_won = is_held)
	reset.call_deferred()


## Start of a run: full charges, no cooldown.
func reset() -> void:
	charges = GameConfig.emg_repair_charges_start
	_charge_pending = false
	_run_lost = false
	_cooldown_left = 0.0
	_last_game_time = TimeManager.game_time
	_last_whole_second = 0
	_emit_state()
	_emit_cooldown()


func get_cooldown_left() -> float:
	return _cooldown_left


func get_heal_pct() -> float:
	return GameConfig.emg_repair_base_heal_pct + heal_bonus_pct


func _process(_delta: float) -> void:
	# Game time already stops on Pause and follows the speed, so the cooldown does too.
	var now := TimeManager.game_time
	var elapsed := maxf(0.0, now - _last_game_time)
	_last_game_time = now
	if _cooldown_left <= 0.0 or elapsed <= 0.0:
		return
	_cooldown_left = maxf(0.0, _cooldown_left - elapsed)
	var whole := ceili(_cooldown_left)
	if _cooldown_left == 0.0 or whole != _last_whole_second:
		_last_whole_second = whole
		_emit_cooldown()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_won and event.is_action_pressed(&"emergency_repair", false):
		try_use()


## Every reason the repair cannot run now; empty when it can. Pause, the boss
## intro, a broken or full Fortress and a broken line of a co-op run stand alone. Otherwise each missing condition is listed:
## NO_CHARGE (no charge left or still cooling down), NO_MITHRIL, NOT_NEAR_FORTRESS.
func get_denial_reasons() -> Array[StringName]:
	if TimeManager.is_paused or get_tree().paused:
		return [REASON_PAUSED]
	if GameState.wave_state == &"BOSS_INTRO":
		return [REASON_BOSS_INTRO]
	if not CoopMode.is_heard():
		return [REASON_NO_LINE]
	var fortress := _fortress()
	if fortress == null or fortress.is_destroyed():
		return [REASON_FORTRESS_UNAVAILABLE]
	if fortress.is_full():
		return [REASON_FORTRESS_FULL]
	var reasons: Array[StringName] = []
	if charges <= 0 or _cooldown_left > 0.0:
		reasons.append(REASON_NO_CHARGE)
	if get_mithril() < GameConfig.repair_mithril_cost:
		reasons.append(REASON_NO_MITHRIL)
	if not is_near_fortress():
		reasons.append(REASON_NOT_NEAR)
	return reasons


## The first reason of get_denial_reasons(), empty when the repair can run.
func get_denial_reason() -> StringName:
	var reasons := get_denial_reasons()
	return reasons[0] if not reasons.is_empty() else &""


## Mithril of the run, 0 without a RunState.
func get_mithril() -> int:
	var rs := _run_state()
	return rs.mithril if rs != null else 0


## Asks the commander's DeployLocator.
func is_near_fortress() -> bool:
	var commander := get_parent()
	var locator: Node = commander.get_node_or_null("DeployLocator") if commander != null else null
	if locator != null and locator.has_method(&"is_near_fortress"):
		return bool(locator.call(&"is_near_fortress"))
	return false


## Runs the repair. Returns the HP healed, 0 when refused: nothing is spent then, every
## reason goes out on fortress_repair_denied and the first one on emergency_repair_denied.
func try_use() -> int:
	var reasons := get_denial_reasons()
	if not reasons.is_empty():
		_emit_denied(reasons)
		return 0
	var rs := _run_state()
	# Checked above in the same call, so spending cannot fail here.
	if rs == null or not rs.spend_mithril(GameConfig.repair_mithril_cost):
		_emit_denied([REASON_NO_MITHRIL])
		return 0
	var healed := _fortress().repair(get_heal_pct())
	charges -= 1
	_cooldown_left = GameConfig.emergency_repair_cooldown
	_last_whole_second = ceili(_cooldown_left)
	_emit_state()
	_emit_cooldown()
	EventBus.fortress_repaired.emit(healed, charges)
	return healed


## Co-op: the other player used one of the charges both share.
func share_use() -> void:
	charges = maxi(0, charges - 1)
	_cooldown_left = GameConfig.emergency_repair_cooldown
	_last_whole_second = ceili(_cooldown_left)
	_emit_state()
	_emit_cooldown()


func _on_boss_defeated() -> void:
	if _charge_pending:
		return
	_charge_pending = true
	_settle_charge.call_deferred()


func _on_run_lost() -> void:
	_run_lost = true
	_charge_pending = false


## End of the frame the boss died: the charge, unless the run was lost in the meantime.
func _settle_charge() -> void:
	if not _charge_pending:
		return
	_charge_pending = false
	if _run_lost or _is_run_lost_now():
		return
	grant_charge()


## A Fortress at 0 HP whose signal has not been sent yet still counts as a loss.
func _is_run_lost_now() -> bool:
	var fortress := _fortress()
	return fortress != null and fortress.is_destroyed()


## One charge back, capped at the maximum; a spare charge is lost. The cooldown keeps running.
func grant_charge() -> bool:
	if charges >= GameConfig.emg_repair_charges_max:
		return false
	charges = mini(charges + GameConfig.emg_repair_boss_refund, GameConfig.emg_repair_charges_max)
	EventBus.emergency_repair_charge_granted.emit(charges)
	_emit_state()
	return true


func _fortress() -> Fortress:
	return get_tree().get_first_node_in_group(FORTRESS_GROUP) as Fortress


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState


## The full list for listeners that show every missing condition, then the first one for the
## HUD slot that shakes on a single reason.
func _emit_denied(reasons: Array[StringName]) -> void:
	EventBus.fortress_repair_denied.emit(reasons.duplicate())
	EventBus.emergency_repair_denied.emit(reasons[0])


func _emit_state() -> void:
	EventBus.emergency_repair_state_changed.emit(charges, _cooldown_left, get_heal_pct())


func _emit_cooldown() -> void:
	EventBus.skill_cooldown_changed.emit(SKILL_ID, _cooldown_left, GameConfig.emergency_repair_cooldown)
