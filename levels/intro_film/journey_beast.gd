extends HomecomingActor
## One of the stage of the journey that has no clips: a monster baked into one mesh whose blend shapes
## are its steps and its fall (art/journey_film/), or a demon built of loose parts that swing. It comes
## on, leaps, hovers, is thrown down. All of it is worked out from the moment asked for.

const BAKED := "res://art/journey_film/"
## The steps of a baked one, after the first, which is the mesh itself.
const STEPS: Array[StringName] = [&"blend_shapes/gait_1", &"blend_shapes/gait_2", &"blend_shapes/gait_3"]
const DOWN := &"blend_shapes/down"
## Seconds the fall takes.
const FALL := 0.45

var _shape: MeshInstance3D
var _pace := 1.0
var _phase := 0.0
var _falls := INF
var _fall_seconds := FALL
## Radians one built of parts goes over as it falls, on its back below 0, and metres it goes down.
var _tips := -1.35
var _sinks := -0.35
var _hover := 0.0
var _leaps: Array[Vector3] = []
var _swings: Array[Dictionary] = []


## A monster of art/journey_film/, facing +Z; size 1 is as tall as it was baked.
static func baked(id: String, size: float, material: Material) -> HomecomingActor:
	var beast := new()
	var shape := MeshInstance3D.new()
	shape.mesh = load(BAKED + id + ".res")
	beast._shape = shape
	beast._take(shape, size, material)
	return beast


## A demon of the dark point.
static func built(model: String, size: float, material: Material) -> HomecomingActor:
	var beast := new()
	beast._take((load(model) as PackedScene).instantiate() as Node3D, size, material)
	return beast


func _take(body: Node3D, size: float, material: Material) -> void:
	_body = body
	_material = material
	body.scale *= size
	add_child(body)
	var parts := body.find_children("*", "MeshInstance3D", true, false)
	if body is MeshInstance3D:
		parts.append(body)
	for part: MeshInstance3D in parts:
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Steps a second, and where in its step it starts.
func walk(pace: float, phase := 0.0) -> void:
	_pace = pace
	_phase = phase


## A part, a node or a bone, that swings round an axis: degrees at rest, degrees to each side, swings a second.
func swing(part: String, axis: Vector3, rest: float, degrees: float, pace: float, phase := 0.0) -> void:
	var node := _body.find_child(part, true, false) as Node3D
	var found := {"axis": axis, "rest": rest, "degrees": degrees, "pace": pace, "phase": phase}
	if node != null:
		found["node"] = node
		found["turn"] = node.quaternion
	else:
		var rig := _body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		found["rig"] = rig
		found["bone"] = rig.find_bone(part)
	_swings.append(found)


## In the air between two moments, this many metres up at the highest.
func leap(from: float, to: float, height: float) -> void:
	_leaps.append(Vector3(from, to, height))


## Metres it stays above the ground until it falls.
func hover(height: float) -> void:
	_hover = height


func fall(from: float) -> void:
	_falls = from
	down_from = from + 0.2


## Too big to be thrown: it goes down on its knees, slowly.
func sink(from: float, seconds: float, metres: float) -> void:
	fall(from)
	_fall_seconds = seconds
	_tips = 0.38
	_sinks = metres


func show_at(moment: float) -> void:
	super(moment)
	var fallen := clampf((moment - _falls) / _fall_seconds, 0.0, 1.0)
	var high := _hover * (1.0 - fallen * fallen)
	if _hover > 0.0:
		high += sin(moment * 2.1 + _phase * TAU) * 0.18 * (1.0 - fallen)
	for leap_cue in _leaps:
		var share := clampf((moment - leap_cue.x) / (leap_cue.y - leap_cue.x), 0.0, 1.0)
		high = maxf(high, sin(share * PI) * leap_cue.z)
	position.y += high
	if _shape == null:
		# Built of parts it has no fall of its own.
		_body.rotation.x = _tips * fallen * fallen
		_body.position.y = -_sinks * fallen * fallen


## Where it stands in its step, instead of a clip.
func _pose(moment: float) -> void:
	var until := minf(moment, _falls)
	if _shape != null:
		var fallen := smoothstep(_falls, _falls + FALL, moment)
		var step := fposmod(until * _pace + _phase, 1.0) * 4.0
		for index in range(STEPS.size()):
			var near := absf(step - (index + 1))
			_shape.set(STEPS[index], maxf(0.0, 1.0 - near) * (1.0 - fallen))
		_shape.set(DOWN, fallen)
	for swinging in _swings:
		var turn: float = swinging["rest"] + float(swinging["degrees"]) * sin((until * float(swinging["pace"]) + float(swinging["phase"])) * TAU)
		var turned := Quaternion(swinging["axis"], deg_to_rad(turn))
		if swinging.has("node"):
			(swinging["node"] as Node3D).quaternion = (swinging["turn"] as Quaternion) * turned
		else:
			(swinging["rig"] as Skeleton3D).set_bone_pose_rotation(swinging["bone"], turned)
