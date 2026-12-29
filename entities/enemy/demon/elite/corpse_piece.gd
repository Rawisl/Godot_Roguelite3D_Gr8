class_name CorpsePiece
extends DemonEnemy
## A piece of a Corpse Pile that was cut down. Thrown off, it crawls back to where the pile fell and joins it again. It
## does nothing else.

const FLIGHT := 0.5
const ARC := 2.0
const JOIN := 0.7
## Metres a second it crawls when there is time enough.
const CRAWL := 1.6

var pile: CorpsePile
var _home := Vector3.ZERO
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _air := -1.0
var _speed := CRAWL


## Off to a point, and back from there within that many game seconds, the flight among them.
func fly_out(owner_pile: CorpsePile, to: Vector3, most: float) -> void:
	pile = owner_pile
	_home = owner_pile.global_position
	_from = global_position
	_to = to
	_air = 0.0
	var way := ((_to - _home) * Vector3(1.0, 0.0, 1.0)).length()
	_speed = maxf(CRAWL, way / maxf(most - FLIGHT - 0.3, 0.1))


func _update_state(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _air >= 0.0:
		_air += delta
		var share := minf(_air / FLIGHT, 1.0)
		global_position = _from.lerp(_to, share) + Vector3.UP * sin(share * PI) * ARC
		if share >= 1.0:
			_air = -1.0
			DemonDust.puff_at(get_parent(), global_position + Vector3.UP * 0.1, look_of_fx())
		return
	if current_state == Enums.EnemyState.STAGGER:
		super(delta)
		return
	if not is_instance_valid(pile) or pile.is_dead:
		cull(&"OWNER_GONE")
		return
	var way := (_home - global_position) * Vector3(1.0, 0.0, 1.0)
	if way.length() <= JOIN:
		pile.take_back(self)
		return
	rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), 0.3)
	velocity.x = way.normalized().x * _speed
	velocity.z = way.normalized().z * _speed


func leaves_spot() -> bool:
	return false


func _is_stuck_tracked() -> bool:
	return false


func _on_died() -> void:
	super()
	if is_dead and is_instance_valid(pile):
		pile.lose_piece(self)


func cull(reason: StringName) -> bool:
	var gone := super(reason)
	if gone and is_instance_valid(pile):
		pile.lose_piece(self)
	return gone
