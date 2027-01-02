class_name BloodThread
extends Node3D
## A living thread of blood between two bodies, clots carried along it to the one that drinks. It goes with them, is drawn
## tighter over its time when it is told to, and breaks into drops after it or with either of them.

const LOOK := preload("res://art/materials/blood_thread.tres")
## Metres above the feet of a body it is tied at, and above the middle of a circle on the ground.
const HEIGHT := 1.4
const GROUND := 0.1
const HEART_LIFT := 0.12

@export var width: float = 0.24

var _from: Node3D
var _to: Node3D
var _left := 0.0
var _whole := 1.0
var _tightens := false
var _beam: DemonBeam
var _look: DemonFxLook


func tie(from: Node3D, to: Node3D, seconds: float, look: DemonFxLook, tightens: bool = false) -> void:
	CoopMode.repeat(self, &"tie", [from, to, seconds, look, tightens])
	_from = from
	_to = to
	_left = seconds
	_whole = maxf(seconds, 0.01)
	_tightens = tightens
	_look = look
	# Beside this node, not under it: it fades after the thread is gone.
	_beam = spin(get_parent(), end_of(from), end_of(to), look, INF, width)
	_beam.set_lifts(lift_of(from), lift_of(to))


## A thread that belongs to nobody, for whoever moves it itself.
static func spin(parent: Node, from: Node3D, to: Node3D, look: DemonFxLook, seconds: float, thick: float) -> DemonBeam:
	var beam := DemonBeam.link(parent, from, to, look, seconds, thick).wind(LOOK, look, BloodShapes.thread())
	beam.flow_speed = 3.2
	return beam


func _process(delta: float) -> void:
	_left -= delta * TimeManager.arena_scale_for(self)
	if _left <= 0.0 or not _is_there(_from) or not _is_there(_to):
		queue_free()
		return
	if _tightens and is_instance_valid(_beam):
		var share := 1.0 - _left / _whole
		_beam.width = width * lerpf(0.6, 1.5, share)
		_beam.flow_speed = lerpf(2.5, 11.0, share)
		ShaderParams.set_param(_beam, &"tension", share * share)


func _exit_tree() -> void:
	if not is_instance_valid(_beam):
		return
	_beam.snap_off()


func _is_there(body: Variant) -> bool:
	return is_instance_valid(body) and (body as Node3D).is_inside_tree() and (body as Node3D).get(&"is_dead") != true


## The priest drinks with its breast.
static func end_of(body: Node3D) -> Node3D:
	return (body as SacrificeHierophant).heart() if body is SacrificeHierophant else body


static func lift_of(body: Node3D) -> Vector3:
	if body is SacrificeHierophant:
		return Vector3.UP * HEART_LIFT
	return Vector3.UP * (GROUND if body is MeshInstance3D else HEIGHT)
