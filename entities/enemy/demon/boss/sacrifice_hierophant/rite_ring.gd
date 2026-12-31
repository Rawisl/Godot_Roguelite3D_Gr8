extends MeshInstance3D
## A circle of the Sacrifice Hierophant's magic on the ground: it opens, or is written with running blood, its light runs
## inward and knocks with a heart; after its time it closes on its middle and is gone. Only a picture.

const CLOSE_TIME := 0.45
const SHATTER_TIME := 0.45
const KNOCK_TIME := 0.4
## How much wider than its circle the plane is while the pieces fly.
const SHATTER_SPAN := 1.6

@export var flow_speed: float = 0.7
## Its signs light one after another over this many game seconds.
@export var lit_time: float = 0.6

var _metres := 1.0
var _left := 0.0
var _grow := 0.25
var _draw_time := 0.0
var _age := 0.0
var _knock := 0.0
var _shattering := false


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)


## Opens over grow game seconds and stays for seconds, INF for as long as what it hangs on.
func open(metres: float, seconds: float, grow: float = 0.25) -> void:
	CoopMode.repeat(self, &"open", [metres, seconds, grow])
	_open_out(metres, seconds, grow)


func _open_out(metres: float, seconds: float, grow: float) -> void:
	_metres = metres
	_left = seconds
	_grow = maxf(grow, 0.01)
	_show()


## Written at its full width instead: blood runs once round it in draw_time, and the signs come behind it.
func write(metres: float, draw_time: float, seconds: float = INF) -> void:
	CoopMode.repeat(self, &"write", [metres, draw_time, seconds])
	_draw_time = maxf(draw_time, 0.05)
	lit_time = _draw_time
	_open_out(metres, seconds, 0.01)


## One beat of the heart it belongs to.
func knock() -> void:
	CoopMode.repeat(self, &"knock", [])
	_knock = 1.0


func close() -> void:
	CoopMode.repeat(self, &"close", [])
	_left = minf(_left, 0.0)


## Breaks into pieces that fly apart and go out.
func shatter(metres: float) -> void:
	CoopMode.repeat(self, &"shatter", [metres])
	_metres = metres * SHATTER_SPAN
	_shattering = true
	ShaderParams.set_param(self, &"span", SHATTER_SPAN)
	ShaderParams.set_param(self, &"lit", 1.0)
	_show()


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_knock = maxf(0.0, _knock - delta / KNOCK_TIME)
	if _shattering:
		if _age >= SHATTER_TIME:
			queue_free()
			return
		_show()
		return
	_left -= delta
	if _left <= -CLOSE_TIME:
		queue_free()
		return
	_show()


func _show() -> void:
	if _shattering:
		scale = Vector3(_metres * 2.0, 1.0, _metres * 2.0)
		ShaderParams.set_param(self, &"broken", clampf(_age / SHATTER_TIME, 0.01, 1.0))
		return
	# From the outside in, and its signs go out as it does.
	var closing := clampf(-_left / CLOSE_TIME, 0.0, 1.0)
	var share := clampf(_age / _grow, 0.05, 1.0) * (1.0 - closing * closing * 0.95)
	scale = Vector3(_metres * 2.0 * share, 1.0, _metres * 2.0 * share)
	ShaderParams.set_param(self, &"flow", _age * flow_speed)
	ShaderParams.set_param(self, &"lit", clampf(_age / maxf(lit_time, 0.01), 0.0, 1.0) * (1.0 - closing))
	ShaderParams.set_param(self, &"beat", _knock * _knock)
	ShaderParams.set_param(self, &"shown", 1.0 - closing * closing)
	if _draw_time > 0.0:
		ShaderParams.set_param(self, &"drawn", clampf(_age / _draw_time, 0.0, 1.0))
