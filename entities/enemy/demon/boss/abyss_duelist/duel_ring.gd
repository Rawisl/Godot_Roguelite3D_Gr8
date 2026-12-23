class_name DuelRing
extends MeshInstance3D
## The ground of the Abyss Duelist's challenge. It opens during the wind-up, then slows a commander who is outside
## of it for as long as it stands.

## Game seconds from one slow to the next.
const BEAT := 0.25

## Rounds a second the light on it makes.
@export var runner_speed: float = 0.35

var _radius := 0.0
var _opening := 0.0
var _open_time := 0.01
var _left := 0.0
var _clock := 0.0
var _turn := 0.0


func open(radius: float, opening: float, seconds: float) -> void:
	position.y = 0.04
	_radius = radius
	_open_time = maxf(opening, 0.01)
	_opening = _open_time
	_left = seconds
	_grow(0.0)


## Whether it slows whoever is outside by now.
func is_binding() -> bool:
	return _radius > 0.0 and _opening <= 0.0


func _physics_process(delta: float) -> void:
	if _radius <= 0.0:
		return
	delta *= TimeManager.arena_scale_for(self)
	_turn = fmod(_turn + delta * runner_speed, 1.0)
	ShaderParams.set_param(self, &"turn", _turn)
	if _opening > 0.0:
		_opening -= delta
		_grow(1.0 - _opening / _open_time)
		return
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_clock += delta
	if _clock < BEAT:
		return
	_clock -= BEAT
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if hero != null and not DemonArea.circle(global_position, _radius).touches(hero.global_position, 0.0):
		hero.call(&"apply_slow_status")


func _grow(share: float) -> void:
	var width := _radius * 2.0 * clampf(share, 0.05, 1.0)
	scale = Vector3(width, 1.0, width)
