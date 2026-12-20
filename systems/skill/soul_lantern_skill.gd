class_name SoulLanternSkill
extends TimedSkill
## Soul Lantern: a paper lantern floats beside the caster for duration seconds. Every enemy that dies within
## range metres of the caster at that moment gives it one soul, whoever killed it, up to SOUL_CAP. A death
## that was no kill (a cull, a self-destruct) or that happened on the other side of the Hazard Trial gives
## nothing. When duration is up the lantern rises over the caster and, BLAST_DELAY seconds later, blasts at
## the place the caster stands then: every enemy within radius + radius_per_soul per soul takes damage + soul_damage
## per soul, once. Deaths during the rise give no soul, and nobody killed by the blast gives one either. The
## cooldown is duration plus the tier's own. The skill is carried on the commander: it goes when the
## commander dies or enters Commander mode. It never moves or holds an enemy. Its moments for the sound are
## "soul", "rise" and "blast". A single tier skill.

const SOUL_CAP := 10
## Game seconds from the lantern rising to the blast.
const BLAST_DELAY := 0.4

## An enemy died in range and became a soul: its number (0 to SOUL_CAP - 1) and where it fell.
signal soul_gathered(index: int, point: Vector3)
## The lantern blasted at point: the radius it hit and the souls it carried.
signal blast(point: Vector3, radius: float, souls: int)

var _souls := 0
var _blasted := false


func effect_length() -> float:
	return value(&"duration")


func ends_with_commander() -> bool:
	return true


func _ready() -> void:
	super._ready()
	EventBus.enemy_died.connect(_on_enemy_died)


## Souls gathered so far.
func soul_count() -> int:
	return _souls


## Game seconds left of the gathering, 0 once the lantern has started to rise.
func time_left() -> float:
	return maxf(effect_length() - elapsed, 0.0)


## True while enemy deaths still count.
func is_gathering() -> bool:
	return elapsed < effect_length() and not _blasted


## How far the rise has come, 0 while gathering to 1 at the blast.
func rise_progress() -> float:
	return clampf((elapsed - effect_length()) / BLAST_DELAY, 0.0, 1.0)


func has_blasted() -> bool:
	return _blasted


## The radius the blast would have with the souls gathered now.
func blast_radius() -> float:
	return value(&"radius") + value(&"radius_per_soul") * float(_souls)


## The damage of one hit of the blast with the souls gathered now, before the damage multiplier.
func blast_damage() -> float:
	return value(&"damage") + value(&"soul_damage") * float(_souls)


func _on_enemy_died(_enemy_type: StringName, _wave_label: int, _gold: int, _xp: float, _mithril: int, world_pos: Vector3,
		killer_source: StringName, _hit_by_commander: bool, in_hazard: bool) -> void:
	if not is_gathering() or _souls >= SOUL_CAP or is_queued_for_deletion():
		return
	if killer_source == &"OTHER":
		return
	if in_hazard != _caster_in_hazard():
		return
	if _flat_distance(caster.global_position, world_pos) > value(&"range"):
		return
	_souls += 1
	EventBus.skill_moment.emit(data.id, &"soul", world_pos)
	soul_gathered.emit(_souls - 1, world_pos)


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	if crossed(from, to, effect_length()):
		EventBus.skill_moment.emit(data.id, &"rise", caster.global_position)
	if not crossed(from, to, effect_length() + BLAST_DELAY):
		return true
	_blast()
	return false


## The blast: one hit on every enemy in the circle. The gathering is closed first so a death it causes counts for nothing.
func _blast() -> void:
	_blasted = true
	var point := caster.global_position
	var radius := blast_radius()
	var damage := blast_damage()
	EventBus.skill_moment.emit(data.id, &"blast", point)
	blast.emit(point, radius, _souls)
	for enemy in targets_in_circle(point, radius):
		if is_instance_valid(enemy):
			hit(enemy, damage, flat_dir(point, enemy))


func _caster_in_hazard() -> bool:
	return caster.has_method(&"is_in_hazard_room") and caster.call(&"is_in_hazard_room") == true


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
