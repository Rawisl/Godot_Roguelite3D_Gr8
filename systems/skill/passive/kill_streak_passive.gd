class_name KillStreakPassive
extends PassiveEffect
## Kill Streak: each kill of the commander that comes within `streak_gap` game seconds of the last one adds a
## step, up to `max_stacks`; each step makes the sword `speed_per_stack` faster. A gap longer than that drops
## every step at once.

const MATERIAL := preload("res://art/materials/passive_streak.tres")
const RING_RADIUS := 1.2

var stacks := 0
var _gap_left := 0.0


func on_enemy_killed(_world_pos: Vector3) -> void:
	var had := stacks
	stacks = mini(stacks + 1, int(value(&"max_stacks"))) if _gap_left > 0.0 else 1
	_gap_left = value(&"streak_gap")
	_apply()
	var who := caster()
	if stacks > had and who != null:
		PassiveFx.ring(who, who.global_position, RING_RADIUS * (1.0 + 0.15 * stacks), MATERIAL, 0.25)


## Share faster the sword swings now (0.1 = 10% more swings per second).
func speed_bonus() -> float:
	return value(&"speed_per_stack") * stacks


func on_level_changed() -> void:
	_apply()


func on_removed() -> void:
	stacks = 0
	var block := stat_block()
	if block != null:
		block.clear_source(data.id)


func _physics_process(delta: float) -> void:
	if _gap_left <= 0.0:
		return
	_gap_left -= delta
	if _gap_left <= 0.0:
		stacks = 0
		_apply()


## The swing interval divided by 1 + the bonus, through the stat block.
func _apply() -> void:
	var block := stat_block()
	if block != null:
		block.set_mul(&"attack_interval", data.id, 1.0 / (1.0 + speed_bonus()) - 1.0)
