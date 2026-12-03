class_name WeatherData
extends Resource
## One kind of weather: its name, what it does to the fight on the main map, how long a change to
## it takes, and its look (a WeatherProfile in art/weather/profiles/, with its ambience). The files
## are in data/weather/; the schedule (weather_start_wave, weather_interval) is in GameConfig.
##
## Every stat is a multiplier: 1 leaves the stat as it is. They multiply with the other
## multipliers (Frost, curse cards, tower level), never replace them. Nothing applies inside the
## Hazard Trial room. Read them through WeatherController.multiplier().

@export var id: StringName = &""
## Locale key of the weather's name, for the HUD and its tooltip.
@export var name_key: StringName = &""
## Real seconds of the change from the weather before to this one.
@export var transition_time := 6.0
## Light, fog, sky, screen effects and ambience while this weather is on.
@export var look: WeatherProfile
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
