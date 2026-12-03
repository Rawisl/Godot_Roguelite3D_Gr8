class_name WeatherStats
extends Resource
## What one kind of weather does to the fight on the main map. Every value is a multiplier: 1
## leaves the stat as it is. They multiply with the other multipliers (Frost, curse cards, tower
## level), never replace them. Nothing applies inside the Hazard Trial room.
## Read them through WeatherController.multiplier(); the files are in data/weather/.

## Weather this belongs to, the id of its WeatherProfile.
@export var id: StringName = &""
## Length of the Burn of the Xích Tiêu Kiếm; damage per tick stays.
@export var burn_duration_mult := 1.0
## Range of every tower.
@export var tower_range_mult := 1.0
## Range of the Arrow tower only, on top of tower_range_mult.
@export var arrow_range_mult := 1.0
## Move speed of enemies, bosses included.
@export var enemy_speed_mult := 1.0
## Damage dealt by enemies, bosses included.
@export var enemy_damage_mult := 1.0
