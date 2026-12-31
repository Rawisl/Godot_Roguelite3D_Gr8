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

@export_group("Hazards")
## The line of the hazard on the HUD chip; empty shows none. Every number here at 0 leaves that hazard out.
@export var hazard_key: StringName = &""
## Lightning: game seconds between two bolts, warning before one, its radius in metres, how far from the commander it
## falls at most, the share aimed at a unit, the share of the commander's max HP a hit takes, the factor of that HP a
## unit takes instead, and the stun in seconds.
@export var bolt_gap := Vector2.ZERO
@export var bolt_warning := 0.0
@export var bolt_radius := 0.0
@export var bolt_near := 0.0
@export_range(0.0, 1.0) var bolt_on_enemy_chance := 0.0
@export_range(0.0, 1.0) var bolt_hp_share := 0.0
@export var bolt_enemy_mult := 0.0
@export var bolt_stun := 0.0
## Tornado: game seconds from one gone to the next, its life, its speed and pull in metres per second, the radius that
## pulls and the radius that counts as held, the seconds held before the commander is blinded and for how long.
@export var tornado_gap := Vector2.ZERO
@export var tornado_time := 0.0
@export var tornado_speed := 0.0
@export var tornado_pull_radius := 0.0
@export var tornado_hold_radius := 0.0
@export var tornado_pull_speed := 0.0
@export var tornado_blind_after := 0.0
@export var tornado_blind := 0.0
## Ordinary units outside WeatherController.clear_radius() are hidden.
@export var hides_units := false
## Every unit wears the weather's aura.
@export var unit_aura := false
