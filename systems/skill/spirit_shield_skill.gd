class_name SpiritShieldSkill
extends TimedSkill
## Spirit Shield: for DURATION seconds the caster's CommanderShield blocks hits blows whole and sends
## reflect back at each source. If the blows run out before the time does, the shield bursts: a ring of
## burst_radius slides every enemy in it out by burst_push (bosses and knockback-immune units stay put).
## Its cooldown starts when the shield ends, whichever way it ends. A single tier skill.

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


func _advance(_from: float, to: float) -> bool:
	global_position = caster.global_position
	if _shield == null:
		return false
	if _shield.broke:
		_burst()
		return false
	if to >= DURATION:
		return false
	return true


func _burst() -> void:
	var targets := targets_in_circle(global_position, value(&"burst_radius"))
	TimedSkill.push_out(targets, global_position, value(&"burst_push"), PUSH_TIME)
