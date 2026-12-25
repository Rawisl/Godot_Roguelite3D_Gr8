class_name AbyssPortal
extends Node3D
## A tear in space: an upright slit that opens out of a line, with splinters turning round it in two rings, one against
## the other. It lights up for a moment as something comes through, and shut() draws its sides together until it breaks.
## Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/abyss_portal.tres")
const SPLINTER := preload("res://art/materials/abyss_crystal.tres")
const SHUT_TIME := 0.32
const PULSE_TIME := 0.35
const SPLINTERS := 11
## Radians a second the outer ring of splinters turns.
const TURN_SPEED := 0.8

var _look: DemonFxLook
var _size := Vector2(3.0, 4.0)
var _seconds := 1.0
var _age := 0.0
var _pulse := 0.0
## Counts down once it shuts, below 0 before.
var _shutting := -1.0
var _faces_camera := false
var _face: MeshInstance3D
var _splinters: MultiMeshInstance3D


## size is its width and height in metres, `at` its middle; it is wide open after `seconds`.
static func tear(parent: Node, at: Vector3, yaw: float, size: Vector2, look: DemonFxLook, seconds: float) -> AbyssPortal:
	var portal := AbyssPortal.new()
	portal.name = "Portal"
	portal._look = look
	portal._size = size
	portal._seconds = maxf(seconds, 0.05)
	parent.add_child(portal)
	portal.global_position = at
	portal.rotation.y = yaw
	portal._build()
	return portal


## Turns to whoever looks, for one that hangs in the sky.
func facing_camera() -> AbyssPortal:
	_faces_camera = true
	_show()
	return self


## Something comes through.
func pulse() -> void:
	_pulse = 1.0


func shut() -> void:
	if _shutting < 0.0:
		_shutting = SHUT_TIME


## As shut(): see DemonLord.keep().
func put_out() -> void:
	shut()


func _build() -> void:
	_face = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = _size
	_face.mesh = quad
	_face.material_override = LOOK
	_splinters = MultiMeshInstance3D.new()
	_splinters.multimesh = MultiMesh.new()
	_splinters.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_splinters.multimesh.mesh = AbyssShapes.shard()
	_splinters.multimesh.instance_count = SPLINTERS * 2
	_splinters.material_override = SPLINTER
	for part: GeometryInstance3D in [_face, _splinters]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		_look.paint(part)
	_show()


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_pulse = move_toward(_pulse, 0.0, delta / PULSE_TIME)
	if _shutting >= 0.0:
		_shutting -= delta
		if _shutting <= 0.0:
			_break()
			return
	_show()


func _break() -> void:
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 8:
		var up := lerpf(-0.45, 0.45, i / 7.0)
		points.append(global_position + global_basis.y * _size.y * up)
		ways.append((global_basis.x * (1.0 if i % 2 == 0 else -1.0) + Vector3.UP * 0.3).normalized())
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.CHIP, points, ways, 14, _look, 6.0, 40.0)
	queue_free()


func _show() -> void:
	if _faces_camera:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			rotation.y = atan2(camera.global_basis.z.x, camera.global_basis.z.z)
	var open := smoothstep(0.0, 1.0, _age / _seconds)
	if _shutting >= 0.0:
		open *= clampf(_shutting / SHUT_TIME, 0.0, 1.0)
	ShaderParams.set_param(_face, &"open", open)
	ShaderParams.set_param(_face, &"lit", _pulse)
	ShaderParams.set_param(_face, &"clock", _age)
	ShaderParams.set_param(_splinters, &"heat", 0.5 + 0.5 * _pulse)
	for i in SPLINTERS * 2:
		var outer := i < SPLINTERS
		var turn := TAU * (i % SPLINTERS) / SPLINTERS + _age * TURN_SPEED * (1.0 if outer else -1.5)
		var out := Vector3(sin(turn), cos(turn), 0.0)
		var ring := Vector3(_size.x * lerpf(0.12, 0.44, open), _size.y * lerpf(0.3, 0.5, open), 1.0) * (1.12 if outer else 0.92)
		var long := _size.y * (0.12 if outer else 0.08) * (0.7 + 0.5 * fposmod(i * 0.618, 1.0)) * minf(open * 2.0, 1.0)
		var along := Vector3(cos(turn) * ring.x, -sin(turn) * ring.y, 0.0).normalized()
		var stance := Basis(along.cross(Vector3.BACK), along, Vector3.BACK).scaled_local(Vector3(long * 0.6, maxf(long, 0.001), long * 0.6))
		_splinters.multimesh.set_instance_transform(i, Transform3D(stance, Vector3(out.x * ring.x, out.y * ring.y, 0.12 if outer else -0.12)))
