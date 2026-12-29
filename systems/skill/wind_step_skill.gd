class_name WindStepSkill
extends TimedSkill
## Wind Step: for DURATION seconds the caster runs faster (speed, a share added to its move speed) and
## every PULSE seconds a circle of wind round its feet hits every enemy in it with damage and slides
## it straight out by push metres (bosses and knockback-immune units stay put). The effect follows the
## caster and gives the speed back when it ends, whatever ends it, unless a newer cast has the speed by then. It is an instant skill (SkillData.instant): it starts
## at the press, with no cast. A single tier skill.

const DURATION := 3.0
const PULSE := 0.5
const SPEED_SOURCE := &"wind_step"
## Game seconds a push out of the wind takes.
const PUSH_TIME := 0.2

var _stats: StatBlock
var _pulses_done := 0


func effect_length() -> float:
	return DURATION


func _ready() -> void:
	super._ready()
	_stats = caster.get(&"stat_block") as StatBlock if caster != null else null
	if _stats != null:
		_stats.set_mul(&"move_speed", SPEED_SOURCE, value(&"speed"))


func _exit_tree() -> void:
	if _stats != null:
		_stats.clear_source(SPEED_SOURCE)
		_stats = null


## The speed belongs to the new wind; this one only plays out its pulses.
func _on_cast_again() -> void:
	_stats = null


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	var total := roundi(DURATION / PULSE)
	while _pulses_done < total and crossed(from, to, float(_pulses_done + 1) * PULSE):
		_pulses_done += 1
		_pulse()
	return to < DURATION


func _pulse() -> void:
	EventBus.skill_moment.emit(data.id, &"pulse", global_position)
	var targets := targets_in_circle(global_position, value(&"radius"))
	for enemy in targets:
		hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
	TimedSkill.push_out(targets.filter(func(e: Node3D) -> bool: return is_instance_valid(e)),
			global_position, value(&"push"), PUSH_TIME)
