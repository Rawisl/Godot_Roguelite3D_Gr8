class_name CameraPullBack
extends RefCounted
## A camera that steps back for a moment to show more of the world and the sky over it, on top of whatever else moves the
## camera: undo() takes it off before the others move theirs, apply() puts it on again. The view turns nowhere, so aiming and
## walking stay as they were.

## Metres an ordinary top-down view shows from top to bottom, and how much wider and higher a perspective one goes at the most.
const FLAT_HEIGHT := 11.0
const DEEP_MOST := 1.4
const DEEP_RISE := 0.3

var _height := 0.0
var _rise := 0.0
var _time := 1.0
var _share := 0.0
var _way := 0.0
var _camera: Camera3D
## What the camera had without this, and what this made of it.
var _plain_size := 0.0
var _size := 0.0
var _plain_fov := 0.0
var _fov := 0.0
var _up := 0.0


## Shows at least height metres from top to bottom, with the middle rise metres higher, within time seconds; a height of 0 goes
## back.
func request(height: float, rise: float, time: float) -> void:
	_time = maxf(time, 0.01)
	if height <= 0.0:
		_way = -1.0
		return
	_height = height
	_rise = rise
	_way = 1.0


## At once back where it was.
func drop() -> void:
	undo()
	_share = 0.0
	_way = 0.0


func is_on() -> bool:
	return _share > 0.0


func undo() -> void:
	if not is_instance_valid(_camera):
		_camera = null
		return
	# Somebody else may have set it since.
	if is_equal_approx(_camera.size, _size):
		_camera.size = _plain_size
	if is_equal_approx(_camera.fov, _fov):
		_camera.fov = _plain_fov
	_camera.v_offset -= _up
	if absf(_camera.v_offset) < 0.0001:
		_camera.v_offset = 0.0
	_camera = null


func apply(camera: Camera3D, delta: float) -> void:
	undo()
	_share = clampf(_share + _way * delta / _time, 0.0, 1.0)
	if camera == null or _share <= 0.0:
		return
	_camera = camera
	var share := smoothstep(0.0, 1.0, _share)
	_plain_size = camera.size
	_plain_fov = camera.fov
	_up = _rise * share
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		camera.size = lerpf(_plain_size, maxf(_plain_size, _height), share)
		_up *= clampf(inverse_lerp(_height * 1.4, FLAT_HEIGHT, _plain_size), 0.0, 1.0)
	else:
		var wider := lerpf(1.0, clampf(_height / FLAT_HEIGHT, 1.0, DEEP_MOST), share)
		camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_plain_fov) * 0.5) * wider))
		_up *= DEEP_RISE
	_size = camera.size
	_fov = camera.fov
	camera.v_offset += _up
