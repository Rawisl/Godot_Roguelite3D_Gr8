class_name NightVeil
extends ShadowStain
## The veil of night round the Shadow Dragon: whoever is in it is slowed, and free again a moment after leaving. It is no
## disc pushed along: its edge comes after the dragon and is drawn out behind it.

const BEAT := 0.2
## Never shortens a longer slow that runs already.
const MOST_SECONDS := 3.0
## Game seconds the dark in it takes to deepen.
const DEEPEN_TIME := 0.9
## How fast its edge comes after the dragon, and the most it lags, as a share of its reach.
const LAG_PACE := 1.6
const MOST_LAG := 0.34

## Whoever it slows is told, once for every beat of it.
signal held(who: Node3D)

var slow := 0.4
var linger := 0.5

var _clock := 0.0
## Its colour at its darkest.
var _dark := Color.BLACK
var _late := Vector3.INF


func _ready() -> void:
	_dark = ShaderParams.get_param(self, &"fill_color")
	_deepen()


func _tick(delta: float) -> void:
	_deepen()
	_lag(delta)
	_clock += delta
	if _clock < BEAT:
		return
	_clock -= BEAT
	for who: Node3D in Heroes.all(get_tree()):
		if who.get(&"is_dead") != true and not who.call(&"is_untouchable") and covers(who.global_position):
			_hold(who)


func _hold(who: Node3D) -> void:
	var status := who.get(&"status") as StatusComponent
	if status == null:
		# The stand-in of a co-op player: that player's machine slows its own commander.
		who.call(&"weigh_down", slow, 0.0, linger)
		held.emit(who)
		return
	# A hand's grip is stronger and short: slowing on top of it would draw it out.
	if status.strength(StatusComponent.SLOW) <= slow and not (who.has_method(&"resists_debuff") and who.call(&"resists_debuff")):
		status.apply(StatusComponent.SLOW, slow, linger, MOST_SECONDS)
	held.emit(who)


## The light goes little by little, not at once.
func _deepen() -> void:
	ShaderParams.set_param(self, &"fill_color", Color(_dark, _dark.a * minf(_age / DEEPEN_TIME, 1.0)))


func _lag(delta: float) -> void:
	if not _late.is_finite():
		_late = global_position
	_late = _late.lerp(global_position, minf(1.0, delta * LAG_PACE))
	var behind := (_late - global_position) / maxf(_radius, 0.1)
	ShaderParams.set_param(self, &"drag", Vector2(behind.x, behind.z).limit_length(MOST_LAG))


func covers(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= _radius
