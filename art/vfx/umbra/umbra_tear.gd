class_name UmbraTear
extends MeshInstance3D
## Space torn open: black inside, violet along both sides, fine cracks running through it. On the ground it opens a little as a
## warning, then all the way from one end to the other as it bursts, and closes. Standing it is a gash turned to the camera.
## Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/shadow_dragon_tear.tres")
const LIFT := 0.09
const CLOSE_TIME := 0.35

## How wide it stands as a warning, as a share of the whole.
@export_range(0.0, 1.0) var ajar: float = 0.16

var _age := 0.0
var _ran := 0.0
## Seconds it takes to run open as a warning, to burst from end to end, and stays open after.
var _crack_time := 0.4
var _burst_time := 0.0
var _burst_at := INF
var _stay := 0.25


## Along the ground from a point, no wider than width. Call burst() when it breaks open, or close().
static func lay(parent: Node, from: Vector3, way: Vector3, length: float, width: float, look: DemonFxLook, crack_time: float = 0.4) -> UmbraTear:
	CoopMode.echo(&"umbra_tear", &"lay", [parent, from, way, length, width, look, crack_time])
	var tear := UmbraTear.new()
	tear.mesh = UmbraShapes.tear(length, width)
	tear._crack_time = maxf(crack_time, 0.02)
	tear._start(parent, Vector3(from.x, LIFT, from.z), Basis(Vector3.UP, atan2(way.x, way.z)), length, look)
	CoopMode.track(tear)
	return tear


## A gash of so many metres that stands over a point for a blink.
static func stand(parent: Node, at: Vector3, height: float, width: float, look: DemonFxLook, seconds: float = 0.16) -> UmbraTear:
	CoopMode.echo(&"umbra_tear", &"stand", [parent, at, height, width, look, seconds])
	var eye := parent.get_viewport().get_camera_3d()
	var way := (eye.global_position - at) * Vector3(1.0, 0.0, 1.0) if eye != null else Vector3.BACK
	var tear := UmbraTear.new()
	tear.mesh = UmbraShapes.tear(height, width)
	tear.ajar = 1.0
	tear._crack_time = 0.05
	tear._burst_time = 0.05
	tear._burst_at = 0.0
	tear._stay = seconds
	# Its length up, its flat to the camera, tipped a little to one side.
	var facing := Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.BACK, randf_range(-0.3, 0.3)) * Basis(Vector3.RIGHT, -PI * 0.5)
	tear._start(parent, at, facing, height, look)
	return tear


func _start(parent: Node, at: Vector3, facing: Basis, length: float, look: DemonFxLook) -> void:
	name = "Tear"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	parent.add_child(self)
	global_transform = Transform3D(facing, at)
	look.paint(self)
	ShaderParams.set_param(self, &"length", length)
	ShaderParams.set_param(self, &"seed", randf() * 60.0)
	_show()


## How wide it stands as a warning, set after it is laid.
func opened_by(share: float) -> UmbraTear:
	CoopMode.refine(self, &"opened_by", [share])
	ajar = share
	return self


## Breaks open from end to end over seconds, stays open a moment and closes.
func burst(seconds: float, stay: float = 0.25) -> void:
	CoopMode.refine(self, &"burst", [seconds, stay])
	_burst_at = _age
	_burst_time = maxf(seconds, 0.02)
	_stay = stay


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _burst_at + _burst_time + _stay + CLOSE_TIME:
		queue_free()
		return
	_show()


func _show() -> void:
	var since := _age - _burst_at
	ShaderParams.set_param(self, &"cracked", minf(_age / _crack_time, 1.0))
	ShaderParams.set_param(self, &"ajar", ajar)
	ShaderParams.set_param(self, &"opened", clampf(since / _burst_time, 0.0, 1.0) if _burst_at < INF else 0.0)
	ShaderParams.set_param(self, &"closed", clampf((since - _burst_time - _stay) / CLOSE_TIME, 0.0, 1.0) if _burst_at < INF else 0.0)
	ShaderParams.set_param(self, &"clock", _age)
