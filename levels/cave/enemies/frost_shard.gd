extends "res://levels/cave/enemies/flying_hazard.gd"
## The shard of ice a frost mage flicks at the commander between two spells. It flies straight at where they stood,
## slows whoever it hits and breaks on them.

## The crystal is made standing along Y; laid along its way it is this thick and long.
const SIZE := Vector3(0.28, 0.9, 0.28)
const HEIGHT := 1.0

var _numbers: FrostMageData
var _crystal: MeshInstance3D


## Call before it is added to the tree. from is the caster's feet.
func setup(source: Enemy, numbers: FrostMageData, from: Vector3, way: Vector3, damage: int) -> void:
	_numbers = numbers
	_launch(source, from, [way], numbers.shard_speed, numbers.shard_reach, numbers.shard_width, damage,
			numbers.damage_type)
	_spent_on_hit = true


func _build() -> void:
	_crystal = _add_mesh(self, Fx.spike_mesh(), Fx.ice_material())
	_crystal.basis = Basis(Quaternion(Vector3.UP, _ways[0])).scaled_local(SIZE)


func _travel(_before: float) -> void:
	_crystal.position = _ways[0] * _gone + Vector3.UP * HEIGHT


func _arrive() -> void:
	_shatter(_from + _ways[0] * _gone + Vector3.UP * HEIGHT)


func _landed(foe: Node3D) -> void:
	CaveEnemy.slow_commander(foe, _numbers.shard_slow, _numbers.shard_slow_seconds)
	_shatter(foe.global_position + Vector3.UP * HEIGHT)


func _shatter(at: Vector3) -> void:
	Fx.shards(get_parent(), at, 6, 0.9, 0.2, 0.35)
