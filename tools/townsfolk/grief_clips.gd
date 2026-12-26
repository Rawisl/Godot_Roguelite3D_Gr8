extends RefCounted
## The crying of the townsfolk, for the defeat outro: the KayKit packs have no such clip, so it is
## posed here. Each kind has a drop to the knees ("Grieve_<kind>_Down") and a sobbing loop
## ("Grieve_<kind>"). Hands are placed by where they have to be on the body, so they follow a bowed
## head. Baked into the town's clip library by bake.gd.

const PATH := "Rig_Medium/Skeleton3D:"
const FPS := 24.0
const DOWN_SECONDS := 1.0
## How big a child's head is drawn, which its hands have to reach round.
const CHILD_HEAD := 1.14
const NECK := Vector3(0, 1.241, 0)
## From the wrist to the middle of the hand.
const PALM := 0.14

## Legs standing, sinking and kneeling: thigh, shin, foot, toes, and how far the hips come down.
const STAND := {"drop": 0.0, "thigh": Vector3(0.0, -1.0, 0.03), "shin": Vector3(0.0, -1.0, -0.12),
		"foot": Vector3(0.0, -0.72, 0.69), "toes": Vector3(0.0, 0.0, 1.0)}
const SINK := {"drop": 0.07, "thigh": Vector3(0.05, -0.6, 0.8), "shin": Vector3(0.0, -0.8, -0.6),
		"foot": Vector3(0.0, -0.72, 0.69), "toes": Vector3(0.0, -0.7, 0.7)}
const KNEEL := {"drop": 0.2, "thigh": Vector3(0.12, -1.0, 0.12), "shin": Vector3(0.0, -0.05, -1.0),
		"foot": Vector3(0.0, -0.08, -1.0), "toes": Vector3(0.0, -0.05, -1.0)}

## Each kind: the lean of the back, the bow of the head (degrees), where the hands end up (on which
## bone, at a point of the standing model), where the elbows point, how long a sob takes and how
## the head shakes.
const KINDS: Dictionary = {
	# Face in both hands.
	"Face": {"spine": 10.0, "chest": 10.0, "head": 16.0, "on": "head", "hand": Vector3(0.17, 1.56, 0.55),
			"elbow": Vector3(0.7, -0.7, 0.2), "seconds": 2.0, "shake": 5.0},
	# Holding the head, thrown forward in despair.
	"Head": {"spine": 14.0, "chest": 12.0, "head": 14.0, "on": "head", "hand": Vector3(0.52, 1.72, 0.14),
			"elbow": Vector3(1.0, -0.4, 0.3), "seconds": 2.4, "shake": 9.0},
	# Hands clasped under the chin, begging the sky for it to stop.
	"Pray": {"spine": 4.0, "chest": 2.0, "head": -10.0, "on": "chest", "hand": Vector3(0.07, 1.13, 0.5),
			"elbow": Vector3(0.9, -0.6, -0.1), "seconds": 2.2, "shake": 3.0},
	# A child rubbing its eyes, one fist and then the other.
	"Child": {"spine": 3.0, "chest": 3.0, "head": 6.0, "on": "head", "hand": Vector3(0.19, 1.58, 0.54),
			"elbow": Vector3(0.8, -0.6, 0.1), "seconds": 1.4, "shake": 8.0, "rub": 0.06, "size": CHILD_HEAD},
}

var _names: PackedStringArray
var _parents: PackedInt32Array
var _rests: Array[Transform3D] = []
var _rest_g: Array[Transform3D] = []


func add(library: AnimationLibrary, skeleton: Skeleton3D) -> void:
	_names = PackedStringArray()
	_parents = PackedInt32Array()
	_rests.clear()
	_rest_g.clear()
	for i in skeleton.get_bone_count():
		_names.append(skeleton.get_bone_name(i))
		_parents.append(skeleton.get_bone_parent(i))
		_rests.append(skeleton.get_bone_rest(i))
		_rest_g.append(_rests[i] if _parents[i] < 0 else _rest_g[_parents[i]] * _rests[i])
	for kind: String in KINDS:
		var data: Dictionary = KINDS[kind]
		library.add_animation("Grieve_%s_Down" % kind, _clip(data, DOWN_SECONDS, false))
		library.add_animation("Grieve_%s" % kind, _clip(data, data.seconds, true))


func _clip(data: Dictionary, length: float, loops: bool) -> Animation:
	var out := Animation.new()
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	for i in range(1, _names.size()):
		var track := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(track, NodePath(PATH + _names[i]))
	out.track_set_path(out.add_track(Animation.TYPE_POSITION_3D), NodePath(PATH + "hips"))
	var frames := int(round(length * FPS))
	for f in frames + 1:
		var time := length * f / frames
		_key(out, time, data, _sobbing(data, time) if loops else _dropping(time))
	return out


## How far down the knees and how far in the hands are, on the way to the loop's first frame.
func _dropping(time: float) -> Dictionary:
	var down := time / DOWN_SECONDS
	var legs := _mix(STAND, SINK, smoothstep(0.0, 0.45, down)) if down < 0.45 \
			else _mix(SINK, KNEEL, smoothstep(0.45, 0.75, down))
	return {"legs": legs, "bend": smoothstep(0.1, 0.9, down), "reach": smoothstep(0.35, 1.0, down),
			"heave": 0.0, "turn": 0.0, "rub": 0.0}


## Three catches of breath, each weaker, then a long one out.
func _sobbing(data: Dictionary, time: float) -> Dictionary:
	var along := time / float(data.seconds)
	var heave := 0.0
	for catch: Vector2 in [Vector2(0.14, 1.0), Vector2(0.3, 0.8), Vector2(0.45, 0.55)]:
		var near := (along - catch.x) / 0.055
		heave += catch.y * exp(-near * near)
	return {"legs": KNEEL, "bend": 1.0, "reach": 1.0, "heave": heave, "turn": sin(along * TAU),
			"rub": sin(along * TAU * 2.0)}


func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for key: String in a:
		if a[key] is Vector3:
			out[key] = (a[key] as Vector3).normalized().slerp((b[key] as Vector3).normalized(), w)
		else:
			out[key] = lerpf(a[key], b[key], w)
	return out


## Writes one frame.
func _key(out: Animation, time: float, data: Dictionary, now: Dictionary) -> void:
	var legs: Dictionary = now.legs
	var bend: float = now.bend
	var heave: float = now.heave
	var posed: Array[Transform3D] = []
	posed.resize(_names.size())
	posed[0] = _rests[0]

	# The back and head first: the hands are placed on them.
	var lean := {
		"hips": Vector3(2.0 * bend, 0.0, 0.0),
		"spine": Vector3(float(data.spine) * bend - 2.0 * heave, 0.0, 0.0),
		"chest": Vector3(float(data.chest) * bend - 5.0 * heave, 0.0, 0.0),
		"head": Vector3(float(data.head) * bend + 6.0 * heave, float(data.shake) * now.turn,
				float(data.shake) * 0.5 * now.turn),
	}
	for bone: String in lean:
		var i := _names.find(bone)
		var degrees: Vector3 = lean[bone]
		var turn := Quaternion.from_euler(degrees * PI / 180.0)
		var local := _rests[i]
		if bone == "hips":
			local.origin.y += -float(legs.drop) + 0.015 * heave
		# Each lean adds to the one below it.
		local.basis = Basis(turn) * local.basis
		posed[i] = posed[_parents[i]] * local
		_write(out, time, i, local)

	for side: String in ["l", "r"]:
		var mirror := 1.0 if side == "l" else -1.0
		for limb: Array in [["upperleg", "thigh"], ["lowerleg", "shin"], ["foot", "foot"],
				["toes", "toes"]]:
			var want: Vector3 = legs[limb[1]]
			_point(out, time, posed, _names.find(limb[0] + "." + side), Vector3(want.x * mirror, want.y, want.z))
		_reach_arm(out, time, posed, side, mirror, data, now)


## Two bones from the shoulder to where the hand has to be.
func _reach_arm(out: Animation, time: float, posed: Array[Transform3D], side: String, mirror: float,
		data: Dictionary, now: Dictionary) -> void:
	var upper := _names.find("upperarm." + side)
	var fore := _names.find("lowerarm." + side)
	var wrist := _names.find("wrist." + side)
	var shoulder := posed[_parents[upper]] * _rests[upper].origin
	var at: Vector3 = data.hand
	if data.has("size"):
		at = NECK + (at - NECK) * float(data.size)
	at.x *= mirror
	at.y += float(data.get("rub", 0.0)) * now.rub * mirror
	var on := _names.find(data.on)
	var held: Vector3 = posed[on] * (_rest_g[on].affine_inverse() * at)
	# Hanging by the sides until the hands come up.
	var hanging := posed[_names.find("chest")] * (_rest_g[_names.find("chest")].affine_inverse()
			* Vector3(0.38 * mirror, 0.56, 0.1))
	var target := hanging.lerp(held, now.reach)
	# Hands come up in front, not through the chin.
	target.z += 0.2 * sin(float(now.reach) * PI)

	var first := _rest_g[upper].origin.distance_to(_rest_g[fore].origin)
	var second := _rest_g[fore].origin.distance_to(_rest_g[wrist].origin) + PALM
	var reach := target - shoulder
	var length := clampf(reach.length(), absf(first - second) + 0.001, first + second - 0.001)
	var toward := reach.normalized()
	var along := (first * first - second * second + length * length) / (2.0 * length)
	var out_far := sqrt(maxf(first * first - along * along, 0.0))
	var pole: Vector3 = data.elbow
	pole.x *= mirror
	var elbow := shoulder + toward * along + pole.slide(toward).normalized() * out_far
	_point(out, time, posed, upper, elbow - shoulder)
	_point(out, time, posed, fore, shoulder + toward * length - elbow)
	_rest_bone(out, time, posed, wrist)
	_rest_bone(out, time, posed, _names.find("hand." + side))


## Turns a bone the shortest way from its rest onto a direction of the model.
func _point(out: Animation, time: float, posed: Array[Transform3D], i: int, direction: Vector3) -> void:
	var parent := posed[_parents[i]]
	var turn := Quaternion(_rest_g[i].basis.y.normalized(), direction.normalized())
	var want := turn * _rest_g[i].basis.get_rotation_quaternion()
	var local := _rests[i]
	local.basis = Basis(parent.basis.get_rotation_quaternion().inverse() * want)
	posed[i] = parent * local
	_write(out, time, i, local)


func _rest_bone(out: Animation, time: float, posed: Array[Transform3D], i: int) -> void:
	posed[i] = posed[_parents[i]] * _rests[i]
	_write(out, time, i, _rests[i])


func _write(out: Animation, time: float, i: int, local: Transform3D) -> void:
	out.rotation_track_insert_key(out.find_track(NodePath(PATH + _names[i]), Animation.TYPE_ROTATION_3D),
			time, local.basis.get_rotation_quaternion())
	if _names[i] == "hips":
		out.position_track_insert_key(out.find_track(NodePath(PATH + "hips"), Animation.TYPE_POSITION_3D),
				time, local.origin)
