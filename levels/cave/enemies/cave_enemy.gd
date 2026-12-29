## Used by path, not class_name, like the rest of the cave.
extends SkillEnemy
## Base of the cave monsters that have a skill. Running it is all in SkillEnemy, which the arena's
## units share.
## What only an elite can do is asked for with has_elite_skill() in each unit, not with EnemySkillData.elite_only:
## that would take the normal unit's own skill away.

## Game time each elite skill was last used, by its id, whoever used it.
static var _elite_uses: Dictionary[StringName, float] = {}


## A cave monster's numbers are in its own data, not in data.skill: every area of an elite's is the bigger one.
func skill_size_mult() -> float:
	return elite_size_of(self)


## The same for a unit of another base.
static func elite_size_of(unit: Enemy) -> float:
	return GameConfig.enemy_elite_skill_size if unit.has_elite_skill() else 1.0


## True when an elite skill may start: no swing under way, a free place among the casters, and gap game seconds
## since any unit last used it. With every unit an elite they still take turns.
func may_use_elite_skill(id: StringName, gap: float) -> bool:
	return may_cast(self, id, gap)


## The same for a unit of another base (the miner is a grunt, the archer an archer).
static func may_cast(unit: SkillEnemy, id: StringName, gap: float) -> bool:
	if not unit.has_elite_skill() or unit._is_mid_swing() or not unit.has_cast_room():
		return false
	return unit.is_ally or is_turn_free(id, gap)


## True when gap game seconds have gone by since any unit last used the elite skill id.
static func is_turn_free(id: StringName, gap: float) -> bool:
	var since: float = TimeManager.game_time - _elite_uses.get(id, -INF)
	# A record from the future is left over from before the clock was reset.
	return since < 0.0 or since >= gap


func start_elite_skill(id: StringName) -> void:
	cast(self, id)


static func cast(unit: SkillEnemy, id: StringName) -> void:
	unit.start_skill(id)
	if not unit.is_ally:
		unit.add_to_group(CASTER_GROUP)
		take_turn(id)


static func take_turn(id: StringName) -> void:
	_elite_uses[id] = TimeManager.game_time
