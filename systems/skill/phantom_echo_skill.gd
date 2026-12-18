class_name PhantomEchoSkill
extends TimedSkill
## Phantom Echo: for `duration` seconds every plain sword swing of the caster is repeated by a phantom, bigger
## than the caster and standing OFFSET metres ahead of it. The phantom plays the same swing ECHO_DELAY after
## the caster started it (when it is still on the swing before, right after that one, so the swings run on
## without a pause or a second phantom) and, at the point of the swing where its blade is out, hits every
## enemy in the fan of the swing's arc and reach_mult times its reach, for damage. The caster's own hits are
## not touched. The skill is a state on the caster, so the cooldown runs from the cast. A single tier skill.

const COMBO_LIBRARY := preload("res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res")
## Clip of each step of the combo.
const CLIPS: Array[StringName] = [&"Combo7_1", &"Combo7_2", &"Combo7_3", &"Combo7_4", &"Combo7_5", &"Combo7_6", &"Combo7_7"]
## Metres the phantom stands ahead of the caster.
const OFFSET := 0.6
## Game seconds from the caster's swing to the phantom's.
const ECHO_DELAY := 0.1
## The 4th and 7th swing of the combo make a big echo: its damage is BIG_MULT times (its wave is bigger too).
const BIG_STEPS: Array[int] = [4, 7]
const BIG_MULT := 2.0

var _free_at := 0.0
## Echoes waiting to strike, in order: {strike, dir, reach, arc, mult}.
var _pending: Array[Dictionary] = []


## Where the phantom stands for a caster at caster_at swinging along dir.
static func stand_point(caster_at: Vector3, dir: Vector3) -> Vector3:
	return caster_at + flat_aim(dir) * OFFSET


static func flat_aim(dir: Vector3) -> Vector3:
	var flat := Vector3(dir.x, 0.0, dir.z)
	return flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD


func _ready() -> void:
	super._ready()
	EventBus.commander_swing_started.connect(_on_swing_started)


func _on_swing_started(swing: Dictionary) -> void:
	if elapsed >= value(&"duration"):
		return
	var start := maxf(elapsed + ECHO_DELAY, _free_at)
	_free_at = start + float(swing.length)
	var dir := flat_aim(swing.direction)
	var reach: float = float(swing.reach) * value(&"reach_mult")
	_pending.append({"strike": start + float(swing.strike_in), "dir": dir, "reach": reach, "arc": float(swing.arc_deg),
			"mult": BIG_MULT if int(swing.combo_step) in BIG_STEPS else 1.0})
	EventBus.phantom_echo_scheduled.emit(int(swing.combo_step), dir, start - elapsed, float(swing.speed), reach, float(swing.arc_deg))


func _advance(_from: float, to: float) -> bool:
	while not _pending.is_empty() and to >= float(_pending[0].strike):
		var echo: Dictionary = _pending.pop_front()
		_strike(echo, to >= value(&"duration") and _pending.is_empty())
	return to < value(&"duration") or not _pending.is_empty()


func _strike(echo: Dictionary, last: bool) -> void:
	var point := stand_point(caster.global_position, echo.dir)
	EventBus.skill_moment.emit(data.id, &"final" if last else &"slash", point)
	for enemy in targets_in_circle(point, echo.reach):
		if is_instance_valid(enemy) and _in_fan(point, echo, enemy):
			hit(enemy, value(&"damage") * float(echo.mult), TimedSkill.flat_dir(point, enemy))


## True when enemy stands inside the fan of the echo in front of the phantom (one on top of it counts).
static func _in_fan(point: Vector3, echo: Dictionary, enemy: Node3D) -> bool:
	var to := enemy.global_position - point
	to.y = 0.0
	return to.length() < 0.5 or (echo.dir as Vector3).angle_to(to) <= deg_to_rad(float(echo.arc)) * 0.5
