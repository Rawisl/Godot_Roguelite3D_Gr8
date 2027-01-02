class_name PhantomEchoSkill
extends TimedSkill
## Phantom Echo: for `duration` seconds every plain sword swing of the caster is repeated by a phantom, bigger
## than the caster and standing OFFSET metres ahead of it. The phantom plays the same swing ECHO_DELAY after
## the caster started it (when it is still on the swing before, right after that one, so the swings run on
## without a pause or a second phantom) and, at the point of the swing where its blade is out, sends a Sword Wave
## from itself. The hit area is that wave: SwordWaveSkill's moving blade, as wide as the swing's fan is at the wave's
## length, hitting each enemy it passes over once, for damage. The caster's own hits are not touched, but for the
## duration it swings faster: attack_speed is the share of swings a second it gains. The skill is a state on the
## caster, so the cooldown runs from the cast. A single tier skill.

const COMBO_LIBRARY := preload("res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res")
## Clip of each step of 1the combo.
const CLIPS: Array[StringName] = [&"Combo7_1", &"Combo7_2", &"Combo7_3", &"Combo7_4", &"Combo7_5", &"Combo7_6", &"Combo7_7"]
## Metres the phantom stands ahead of the caster.
const OFFSET := 0.6
## Game seconds from the caster's swing to the phantom's.
const ECHO_DELAY := 0.1
## The 4th and 7th swing of the combo make a big echo: its damage is BIG_MULT times and its wave BIG_WAVE_SCALE times
## as long and as wide.
const BIG_STEPS: Array[int] = [4, 7]
const BIG_MULT := 2.0
const BIG_WAVE_SCALE := 2.0
## The wave: metres it flies from the phantom (its start included), and where it starts in front of the phantom.
const WAVE_DISTANCE := 4.0
const WAVE_START := 0.3
## The StatBlock source of the faster swings.
const SPEED_SOURCE := &"phantom_echo"

var _free_at := 0.0
## Echoes waiting to strike, in order: {strike, dir, reach (the wave's flight), arc, mult}.
var _pending: Array[Dictionary] = []
## The caster's stats while it swings faster; null once the speed is given back.
var _stats: StatBlock


## Where the phantom stands for a caster at caster_at swinging along dir.
static func stand_point(caster_at: Vector3, dir: Vector3) -> Vector3:
	return caster_at + flat_aim(dir) * OFFSET


static func flat_aim(dir: Vector3) -> Vector3:
	var flat := Vector3(dir.x, 0.0, dir.z)
	return flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD


func _ready() -> void:
	super._ready()
	if not SkillActor.is_shown_only(caster):
		EventBus.commander_swing_started.connect(_on_swing_started)
	_stats = caster.get(&"stat_block") as StatBlock if caster != null else null
	if _stats != null:
		# The swing takes 1 / (1 + attack_speed) of its time.
		_stats.set_mul(&"attack_interval", SPEED_SOURCE, 1.0 / (1.0 + value(&"attack_speed")) - 1.0)


func _exit_tree() -> void:
	_give_speed_back()


## The faster swings belong to the new echo; this one only plays out its time.
func _on_cast_again() -> void:
	_stats = null


func _give_speed_back() -> void:
	if _stats != null:
		_stats.clear_source(SPEED_SOURCE)
		_stats = null


func _on_swing_started(swing: Dictionary) -> void:
	if elapsed >= value(&"duration"):
		return
	var start := maxf(elapsed + ECHO_DELAY, _free_at)
	_free_at = start + float(swing.length)
	var dir := flat_aim(swing.direction)
	var big := int(swing.combo_step) in BIG_STEPS
	var reach := WAVE_DISTANCE * (BIG_WAVE_SCALE if big else 1.0)
	_pending.append({"strike": start + float(swing.strike_in), "dir": dir, "reach": reach, "arc": float(swing.arc_deg),
			"mult": BIG_MULT if big else 1.0})
	EventBus.phantom_echo_scheduled.emit(int(swing.combo_step), dir, start - elapsed, float(swing.speed), reach, float(swing.arc_deg))


func _advance(_from: float, to: float) -> bool:
	if to >= value(&"duration"):
		_give_speed_back()
	while not _pending.is_empty() and to >= float(_pending[0].strike):
		var echo: Dictionary = _pending.pop_front()
		_strike(echo, to >= value(&"duration") and _pending.is_empty())
	return to < value(&"duration") or not _pending.is_empty()


func _strike(echo: Dictionary, last: bool) -> void:
	var point := stand_point(caster.global_position, echo.dir)
	EventBus.skill_moment.emit(data.id, &"final" if last else &"slash", point)
	SwordWaveSkill.send_sweep(caster, data, level, damage_mult, echo.dir, value(&"damage") * float(echo.mult), wave_width(echo.reach, echo.arc),
			OFFSET + WAVE_START, OFFSET + float(echo.reach), 0.0, high_tier)


## Width of a wave of length metres: the fan of arc_deg across at its end.
static func wave_width(length: float, arc_deg: float) -> float:
	return 2.0 * length * sin(deg_to_rad(arc_deg) * 0.5)
