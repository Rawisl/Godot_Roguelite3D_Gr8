class_name BloodMover
extends Node3D
## Something of the Sacrifice Hierophant that moves from one point to another and is gone: a drop of blood on its way
## down, a hand of shadow coming up. Only a picture; what it does on the ground is a beat of the priest's move.

## It hangs at its start and swells while it waits, and is drawn out as it goes: a drop.
@export var swells: bool = false
## How wide it is as it sets out, of its own width: a hand comes up closed, spreads and then grips.
@export_range(0.1, 1.0) var closed_width: float = 1.0
## How much wider than its own width it is spread as it gets there.
@export var spread: float = 0.0
## Game seconds it takes to grip once it is there, and to go back where it came from after it lingered; 0 stays.
@export var grip_time: float = 0.12
@export var sink_time: float = 0.0

## Game seconds it stays where it got to.
var linger := 0.0

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _wait := 0.0
var _seconds := 0.0
var _age := 0.0


## It waits at from, then is on its way for seconds.
func go(from: Vector3, to: Vector3, wait: float, seconds: float) -> void:
	CoopMode.repeat(self, &"go", [from, to, wait, seconds])
	_from = from
	_to = to
	_wait = maxf(wait, 0.0)
	_seconds = maxf(seconds, 0.05)
	global_position = from
	_show(-_wait / _seconds)


func _physics_process(delta: float) -> void:
	if _seconds <= 0.0:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	var share := (_age - _wait) / _seconds
	var there := _age - _wait - _seconds
	if there >= linger + sink_time:
		queue_free()
		return
	if there > linger:
		global_position = _to.lerp(_from, (there - linger) / sink_time)
		return
	global_position = _from.lerp(_to, clampf(share, 0.0, 1.0))
	_show(share)


## share: below 0 while it waits, 1 when it is there.
func _show(share: float) -> void:
	visible = swells or share >= 0.0
	if swells:
		var size := clampf(_age / _wait, 0.1, 1.0) if _wait > 0.0 else 1.0
		scale = Vector3(size, size * lerpf(1.0, 1.7, clampf(share, 0.0, 1.0)), size)
		return
	var width := lerpf(closed_width, 1.0 + spread, clampf(share, 0.0, 1.0))
	if share > 1.0:
		width = lerpf(1.0 + spread, 1.0, minf((share - 1.0) * _seconds / maxf(grip_time, 0.01), 1.0))
	scale = Vector3(width, 1.0, width)
