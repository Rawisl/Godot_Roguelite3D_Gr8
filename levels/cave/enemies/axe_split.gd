extends "res://levels/cave/enemies/flying_hazard.gd"
## The split a fallen barbarian's chop sends on through the floor: it runs out along its strip, ice and stone
## bursting up behind its front, and hurts whoever it runs under.

const EMBER := Color(1.0, 0.68, 0.3)
const BURST_GAP := 0.8


## Call before it is added to the tree. from is where the split begins.
func setup(source: Enemy, numbers: FallenBarbarianData, from: Vector3, way: Vector3, damage: int, size := 1.0) -> void:
	_launch(source, from, [way], numbers.split_speed, numbers.split_reach, numbers.split_width * size, damage,
			numbers.damage_type)
	_knockback = numbers.split_knockback


func _travel(_before: float) -> void:
	while _next_mark(BURST_GAP):
		var at := _from + _ways[0] * _marked
		Fx.cracks(get_parent(), at, _half_width * 1.2)
		Fx.spikes(get_parent(), at, _half_width * 0.6, 4, 1.0, 0.0, 0.5)
		Fx.shards(get_parent(), at + Vector3.UP * 0.2, 4, 1.2, 0.22, 0.4)


func _landed(foe: Node3D) -> void:
	Fx.flash(get_parent(), foe.global_position + Vector3.UP, EMBER, 2.6)
