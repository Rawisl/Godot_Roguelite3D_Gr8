class_name StoneMound
extends StaticBody3D
## A mound of rock driven up out of the ground: it stands in the way until it is rammed or its time is up.

const RISE_TIME := 0.14
const SINK_TIME := 0.3
const DEPTH := 1.4

var _life := 3.0
var _age := 0.0
var _gone := -1.0
var _look: DemonFxLook

@onready var _model := %Model as Node3D


func rise(seconds: float, look: DemonFxLook) -> void:
	CoopMode.repeat(self, &"rise", [seconds, look])
	_life = seconds
	_look = look
	add_to_group(DarkVeil.SHOWN_GROUP)
	_show()


## Burst: it is rubble and dust at once.
func shatter() -> void:
	CoopMode.repeat(self, &"shatter", [])
	DemonDust.puff_at(get_parent(), global_position + Vector3.UP * 0.5, _look, DemonDust.MOST, 1.2)
	queue_free()


## Seconds it has stood.
func age() -> float:
	return _age


## A copy made after the others takes up where the server's is (CoopThings).
func catch_up(age_there: float) -> void:
	_age = maxf(_age, age_there)
	_show()


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _gone >= 0.0:
		_gone += delta
		if _gone >= SINK_TIME:
			queue_free()
			return
	elif _age >= _life:
		_gone = 0.0
		collision_layer = 0
	_show()


func _show() -> void:
	var up := Tween.interpolate_value(0.0, 1.0, minf(_age, RISE_TIME), RISE_TIME, Tween.TRANS_BACK, Tween.EASE_OUT) as float
	_model.position.y = -DEPTH * (1.0 - up) - DEPTH * clampf(_gone / SINK_TIME, 0.0, 1.0)
