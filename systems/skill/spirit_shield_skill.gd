class_name SpiritShieldSkill
extends TimedSkill
## Spirit Shield: for DURATION seconds the caster's CommanderShield blocks hits blows whole and sends
## reflect back at each source. The shield wears away as the time runs, and when it ends, whether its blows
## ran out, the time did or a new cast replaced it, it bursts: a ring of burst_radius slides every enemy in it out by burst_push
## (bosses and knockback-immune units stay put) and hits it with burst_damage. Its cooldown starts when the shield ends, whichever way
## it ends. A single tier skill.

const DURATION := 4.0
## Game seconds the push out of the burst takes.
const PUSH_TIME := 0.25

var _shield: CommanderShield


func effect_length() -> float:
	return DURATION


func cooldown_from_end() -> bool:
	return true


func _ready() -> void:
	super._ready()
	_shield = caster.get(&"shield") as CommanderShield if caster != null else null
	if _shield != null:
		_shield.start(roundi(value(&"hits")), value(&"reflect"), damage_mult, data.damage_type)


func _exit_tree() -> void:
	if _shield != null:
		_shield.end()
		_shield = null


## The caster has one shield and the new cast takes it, so this one ends now, with its burst.
func _on_cast_again() -> void:
	_shield = null
	if is_queued_for_deletion():
		return
	_burst()
	queue_free()


func _advance(_from: float, to: float) -> bool:
	global_position = caster.global_position
	if _shield == null:
		return false
	if _shield.broke or to >= DURATION:
		_burst()
		return false
	return true


func _burst() -> void:
	EventBus.skill_moment.emit(data.id, &"break", global_position)
	var targets := targets_in_circle(global_position, value(&"burst_radius"))
	for enemy in targets:
		hit(enemy, value(&"burst_damage"), TimedSkill.flat_dir(global_position, enemy))
	TimedSkill.push_out(targets.filter(func(e: Node3D) -> bool: return is_instance_valid(e)),
			global_position, value(&"burst_push"), PUSH_TIME)
