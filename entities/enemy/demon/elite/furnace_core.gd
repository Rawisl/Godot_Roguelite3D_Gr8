class_name FurnaceCore
extends EliteProp
## The core a Living Furnace has set down. It breathes in its place, wider, and beats: each beat sends a wave out along the
## ground, which hurts the commander it runs over except in its gap. The gap wanders from one beat to the next.

const RENEW_INTERVAL := 0.2
const HOLD := 0.35
## Radians the middle of the gap goes on from beat to beat, to either side.
const WANDER := 1.1
const BEAT_SWELL := 0.22
## Game seconds a wave takes to run all the way out.
const WAVE_TIME := 1.4

var furnace: LivingFurnace
const FURNACE: DemonData = preload("res://data/enemies/living_furnace.tres")

## Game seconds from beat to beat; the first comes after half of it.
var _between := 1.0
var _beats := 0
var _gap_at := 0.0
var _breath_clock := 0.0
var _swell := 0.0


func _ready() -> void:
	super()
	var numbers := _numbers()
	life = numbers.elite_life
	_between = numbers.elite_life / (numbers.elite_count + 1)
	_gap_at = hero_rng.randf() * TAU
	var ring := get_node(^"AuraRing") as Node3D
	ring.scale = Vector3(reach() * 2.0, 1.0, reach() * 2.0)


## Metres its breath reaches.
func reach() -> float:
	return _numbers().aura_radius * _numbers().elite_scale


## Its copy in a co-op run has no furnace of its own.
func _numbers() -> DemonData:
	return furnace.demon() if furnace != null else FURNACE


func _tick_prop(delta: float) -> void:
	if not is_instance_valid(furnace) or furnace.is_dead:
		cull(&"OWNER_GONE")
		return
	_breath_clock += delta
	if _breath_clock >= RENEW_INTERVAL:
		_breath_clock = 0.0
		furnace.breathe_at(global_position, reach())
	_swell = maxf(0.0, _swell - delta)
	var model := get_node(^"Model") as Node3D
	model.scale = Vector3.ONE * (1.0 + BEAT_SWELL * sin(PI * _swell / 0.35) + 0.03 * sin(age * 6.0))
	var numbers := furnace.demon()
	if _beats < numbers.elite_count and age >= _between * (_beats + 0.5):
		_beat(numbers)


func _beat(numbers: DemonData) -> void:
	_beats += 1
	_swell = 0.35
	_gap_at += hero_rng.randf_range(-WANDER, WANDER)
	var wave := EliteWave.new()
	get_parent().add_child(wave)
	wave.send(global_position, numbers.elite_radius, WAVE_TIME, _gap_at, DemonStrike.new(furnace, maxi(1, roundi(furnace.hit_damage() * numbers.elite_power))), furnace.look_of_fx())
	EventBus.sfx_requested.emit(&"brute_shock", global_position, -1)


func look_of_fx() -> DemonFxLook:
	return furnace.look_of_fx() if is_instance_valid(furnace) else super()
