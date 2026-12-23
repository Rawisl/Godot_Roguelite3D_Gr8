extends "res://levels/cave/cave_level.gd"
## The ash plain under the ice cave: the cave level's run contract on its own ground. Two trenches
## for the enemy to come down, the fallen boiler between them, an iron wall, and siege engines that
## bring part of each wave.

const SiegeDirector := preload("res://levels/inferno/siege_director.gd")
## Smoke and fire on the hull, as [damage stage, place in the wall model's space, size].
const HULL_SMOKE := [
	[1, Vector3(1.6, 0.6, -13.0), 0.9],
	[1, Vector3(1.6, 0.6, 13.0), 0.8],
]
const HULL_FIRE := [
	[2, Vector3(2.0, 1.2, -15.6), 1.0],
	[2, Vector3(2.0, 1.2, 15.6), 1.1],
	[2, Vector3(0.2, 2.4, -6.6), 1.0],
	[3, Vector3(0.2, 2.4, 6.6), 1.2],
	[3, Vector3(1.4, 0.6, -19.6), 1.3],
	[3, Vector3(1.4, 0.6, 19.6), 1.3],
	[3, Vector3(-2.4, 6.2, -6.1), 1.1],
	[3, Vector3(-2.4, 6.2, 6.1), 1.1],
	[3, Vector3(0.2, 3.6, 0.0), 0.9],
]


func _outline() -> Array[Vector2]:
	return _scenery.outline()


func _holes() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = _scenery.holes()
	found.append_array(_camp.holes())
	return found


func _dress_damage(damage: FortressDamageFx) -> void:
	damage.metal = true
	damage.fieldworks = false
	damage.smoke_spots = HULL_SMOKE
	damage.fire_spots = HULL_FIRE
	damage.block_reach = Vector2(0.8, 2.6)


## Low: the chase camera looks over them at the open land.
func _edge_height() -> float:
	return 2.2


## Siege wagons and the fought-over stone thrower (siege_director.gd).
func _add_director() -> void:
	var siege := SiegeDirector.new()
	siege.name = "SiegeDirector"
	add_child(siege)
