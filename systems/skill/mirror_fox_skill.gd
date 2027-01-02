class_name MirrorFoxSkill
extends TimedSkill
## Mirror Fox: the caster steps back (back metres, over BACK_TIME) and leaves a decoy where it stood
## for DURATION seconds. Every enemy within radius of the decoy is taunted onto it (the Battle Cry
## taunt, for taunt_time; bosses ignore it) and the decoy takes the blows aimed at it without harm.
## It cuts a ring of radius PULSE_COUNT times with pulse_damage, PULSE seconds apart, and when the time is up it blows
## up for explode_damage. The decoy is a thing left on the field, so the cooldown runs from the
## cast. A single tier skill.

const DURATION := 5.0
const PULSE_COUNT := 7
## The pulses and the blast share DURATION out evenly: the blast comes alone at its end, never together with a pulse.
const PULSE := DURATION / (PULSE_COUNT + 1)
## The step back: a pull at BACK_SPEED that fades over BACK_TIME, about 3 m.
const BACK_SPEED := 24.0
const BACK_TIME := 0.25
## The taunt is laid on again this often for enemies that walk into the circle.
const TAUNT_REFRESH := 0.5

var _pulses_done := 0
var _next_taunt := 0.0


## Where the caster ends a step back along aim_dir.
static func back_point(caster_at: Vector3, aim_dir: Vector3, back_m: float) -> Vector3:
	var flat := Vector3(aim_dir.x, 0.0, aim_dir.z)
	flat = flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD
	return caster_at - flat * back_m


## The decoy takes any blow aimed at it without harm. It has no hurt box on purpose: swings and arrows aimed at it land
## on empty ground, and anything that does reach it is dropped here.
func take_damage(_info: Variant) -> void:
	pass


## Seconds it still stands, for the stand-in a co-op server puts in its place.
func time_left() -> float:
	return maxf(0.0, DURATION - elapsed)


func _ready() -> void:
	super._ready()
	var aim: Variant = caster.get(&"aim_dir")
	var back := back_point(caster.global_position, aim if aim is Vector3 else Vector3.FORWARD, value(&"back"))
	if caster.has_method(&"apply_pull"):
		caster.call(&"apply_pull", back, BACK_SPEED, BACK_TIME)


func _advance(from: float, to: float) -> bool:
	var radius := value(&"radius")
	if to >= _next_taunt and to < DURATION:
		_next_taunt = to + TAUNT_REFRESH
		for enemy in targets_in_circle(global_position, radius):
			if is_instance_valid(enemy) and enemy.has_method(&"apply_commander_taunt") and enemy.get(&"taunt_anchor") != self:
				enemy.call(&"apply_commander_taunt", self, value(&"taunt_time"))
	while _pulses_done < PULSE_COUNT and crossed(from, to, float(_pulses_done + 1) * PULSE):
		_pulses_done += 1
		EventBus.skill_moment.emit(data.id, &"pulse", global_position)
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"pulse_damage"), TimedSkill.flat_dir(global_position, enemy))
	if to >= DURATION:
		EventBus.skill_moment.emit(data.id, &"explode", global_position)
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"explode_damage"), TimedSkill.flat_dir(global_position, enemy))
		return false
	return true
