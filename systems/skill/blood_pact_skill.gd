class_name BloodPactSkill
extends TimedSkill
## Blood Pact: at the press the caster pays cost_pct of its current HP (rounded, never taking it below 1 HP;
## at 1 HP it costs nothing and still casts). The payment is no hit: it goes round armour, shields and
## i-frames and nothing reacts to it. The damage multiplier is fixed there, from the share of max HP that
## is left: 1.0 at full HP, rising evenly to low_hp_mult at low_hp_pct of max HP and below; HP gained or lost
## in the wind-up does not change it. BURST_DELAY seconds later the burst goes off round the place the
## caster stands then: every enemy within radius takes damage times the multiplier, once. The cooldown
## counts from the cast. The skill is carried on the commander: it goes when the commander dies or enters
## Commander mode, and a burst not yet gone off is lost. It never moves or holds an enemy. Its moments for
## the sound are "pay" and "burst". A single tier skill.

## Game seconds from the press to the burst.
const BURST_DELAY := 0.5

## The caster paid: the HP paid, the share of max HP left and the damage multiplier fixed from it.
signal paid(amount: int, hp_share: float, multiplier: float)
## The burst went off at point: the radius it hit and the multiplier it carries.
signal burst(point: Vector3, radius: float, multiplier: float)

var _paid := 0
var _multiplier := 1.0
var _hp_share := 1.0
var _burst_done := false


## The damage multiplier for an HP share left: 1.0 at full, top at top_share and below, a straight line between.
static func multiplier_for(hp_share: float, top: float, top_share: float) -> float:
	if hp_share >= 1.0:
		return 1.0
	if hp_share <= top_share or top_share >= 1.0:
		return top
	return lerpf(top, 1.0, (hp_share - top_share) / (1.0 - top_share))


func ends_with_commander() -> bool:
	return true


func _ready() -> void:
	super._ready()
	_pay()


## HP paid at the press.
func paid_amount() -> int:
	return _paid


## The damage multiplier of this cast.
func multiplier() -> float:
	return _multiplier


## The share of max HP the caster had left after paying.
func hp_share() -> float:
	return _hp_share


## True once the burst has gone off.
func has_burst() -> bool:
	return _burst_done


## The seconds still to go before the burst.
func time_to_burst() -> float:
	return maxf(BURST_DELAY - elapsed, 0.0)


## Takes the payment, fixes the multiplier from the HP left, and tells the effect and the sound.
func _pay() -> void:
	if caster.has_method(&"pay_health"):
		_paid = int(caster.call(&"pay_health", value(&"cost_pct")))
	_hp_share = _caster_hp_share()
	_multiplier = multiplier_for(_hp_share, value(&"low_hp_mult"), value(&"low_hp_pct"))
	EventBus.skill_moment.emit(data.id, &"pay", caster.global_position)
	paid.emit(_paid, _hp_share, _multiplier)


func _caster_hp_share() -> float:
	var health := caster.get(&"health") as HealthComponent
	return health.get_health_ratio() if health != null else 1.0


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	if not crossed(from, to, BURST_DELAY):
		return true
	_burst()
	return false


## The burst: one hit on every enemy in the circle round where the caster stands now.
func _burst() -> void:
	_burst_done = true
	var point := caster.global_position
	var radius := value(&"radius")
	var damage := value(&"damage") * _multiplier
	EventBus.skill_moment.emit(data.id, &"burst", point)
	burst.emit(point, radius, _multiplier)
	for enemy in targets_in_circle(point, radius):
		if is_instance_valid(enemy):
			hit(enemy, damage, flat_dir(point, enemy))
