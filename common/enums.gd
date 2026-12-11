class_name Enums
extends RefCounted
## GLOBAL ENUMS
## IF NEEDED, ADD ENUMS FROM THE BOTTOM, DO NOT CHANGE ANYTHING ABOVE

enum WaveState { PREP = 0, COMBAT = 1, SUMMARY = 2, BOSS_INTRO = 3, BOSS_COMBAT = 4, REWARD_PICK = 5, HAZARD_TRIAL = 6 }
enum EndType { FORTRESS_DESTROYED = 0, ABANDONED = 2 }
## Values 0, 1, 4 and 5 were PIERCE, BLAST, TRAP and TRUE; they stay unused so saved data keeps its meaning.
enum DamageType { PHYSICAL = 2, MAGIC = 3 }
enum SlotState { EMPTY = 0, OCCUPIED = 1, RUINED = 2 }
enum SlotZone { WALL = 0, GROUND = 1 }
enum BossPhase { ARMORED = 0, TRANSITION = 1, EXPOSED = 2 }
enum AlertTier { T1 = 1, T2 = 2, T3 = 3 }
enum EnemyState { SPAWN = 0, ADVANCE = 1, CHASE = 2, ATTACK = 3, WAIT = 4, STAGGER = 5, FRENZY = 6, DEAD = 7 }


## Name of a damage type ("PHYSICAL", "MAGIC"); the enum values are not 0-based, so keys()[value] is wrong.
static func damage_type_key(damage_type: int) -> String:
	var key: Variant = DamageType.find_key(damage_type)
	return String(key) if key != null else ""
