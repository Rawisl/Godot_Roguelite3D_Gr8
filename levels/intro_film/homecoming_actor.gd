class_name HomecomingActor
extends Node3D
## One of the stage of Homecoming: a character in one flat material that plays clips, walks and turns
## at set moments. All of it is worked out from the moment asked for, so any moment of the film can be
## shown on its own. Give the cues of each kind in the order of their moments.

## Seconds one clip takes to give way to the next, and a turn takes.
const BLEND := 0.2
const PACKED := "res://art/intro_film/"

## When it is beaten, for one that is.
var down_from := INF
## Metres round it that no other body comes into, how readily it steps aside (0 never: its place is
## the film's), and where it has stepped to at the moment shown.
var radius := 0.42
var give := 0.0
var aside := Vector3.ZERO

var _body: Node3D
var _material: Material
var _player: AnimationPlayer
var _horse: AnimationPlayer
var _skeleton: Skeleton3D
var _start := Vector3.ZERO
var _clips: Array[Dictionary] = []
var _moves: Array[Dictionary] = []
var _faces: Array[Array] = []
var _ring: Dictionary = {}
var _topple := INF


static func create(model: String, size: float, material: Material, hidden: Array[String] = []) -> HomecomingActor:
	var actor := HomecomingActor.new()
	var body := (load(model) as PackedScene).instantiate() as Node3D
	# The models' own scripts only animate glows and gaits.
	body.set_script(null)
	body.scale *= size
	actor.add_child(body)
	actor._body = body
	actor._material = material
	for node in body.find_children("*", "GeometryInstance3D", true, false):
		var part := node as GeometryInstance3D
		if not part is MeshInstance3D:
			part.visible = false
			continue
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for name_part in hidden:
			if part.name.contains(name_part):
				part.visible = false
	for node in body.find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		# The horse of a rider brings its own.
		if player.has_animation(&"Run"):
			actor._horse = player
		else:
			actor._player = player
	if actor._player == null:
		actor._player = AnimationPlayer.new()
		body.add_child(actor._player)
		actor._player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var rig := actor._player.get_parent()
	actor._skeleton = rig.find_children("*", "Skeleton3D", true, false)[0]
	if rig.has_node(^"Rig_Medium"):
		actor._player.add_animation_library(&"deeds", load(PACKED + "deeds.res"))
	return actor


## Puts one of the packed props in a hand.
func hold(hand: StringName, prop: String) -> HomecomingActor:
	var attachment := BoneAttachment3D.new()
	_skeleton.add_child(attachment)
	attachment.bone_name = hand
	var mesh := MeshInstance3D.new()
	mesh.mesh = load(PACKED + prop + ".res")
	mesh.material_override = _material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attachment.add_child(mesh)
	return self


func stand(place: Vector3) -> HomecomingActor:
	_start = place
	position = place
	return self


## From this moment on it plays this clip, from start seconds into it.
func play(from: float, clip: String, speed := 1.0, loops := true, start := 0.0) -> HomecomingActor:
	assert(_player.has_animation(clip), "no clip %s" % clip)
	_clips.append({"from": from, "clip": clip, "speed": speed, "loops": loops, "start": start})
	return self


## The clip from its end to its start, as to get up again after a fall.
func play_back(from: float, clip: String, speed := 1.0) -> HomecomingActor:
	return play(from, clip, -speed, false, _player.get_animation(clip).length)


## Goes to a place between two moments, facing the way; not turned when it is thrown there.
func go(from: float, to: float, place: Vector3, turned := true) -> HomecomingActor:
	_moves.append({"from": from, "to": to, "place": place, "turned": turned})
	return self


## From this moment on it looks at this point.
func face(from: float, point: Vector3) -> HomecomingActor:
	_faces.append([from, point])
	return self


## Runs round a ring until a moment.
func circle(centre: Vector3, reach: Vector2, phase: float, speed: float, until: float) -> HomecomingActor:
	_ring = {"centre": centre, "reach": reach, "phase": phase, "speed": speed, "until": until}
	return self


## Falls over on its side, for one with no clip of dying.
func topple(from: float) -> HomecomingActor:
	_topple = from
	return self


func clip_at(moment: float) -> String:
	return _clips[_cue_at(moment)]["clip"]


func position_at(moment: float) -> Vector3:
	var place := _start
	if not _ring.is_empty():
		var turn: float = _ring["phase"] + minf(moment, _ring["until"]) * _ring["speed"]
		var reach: Vector2 = _ring["reach"]
		place = _ring["centre"] + Vector3(cos(turn) * reach.x, 0.0, sin(turn) * reach.y)
	for move in _moves:
		var from: float = move["from"]
		if moment <= from:
			break
		var share := clampf((moment - from) / (float(move["to"]) - from), 0.0, 1.0)
		if not move["turned"]:
			share = 1.0 - (1.0 - share) * (1.0 - share)
		place = place.lerp(move["place"], share)
	return place


func show_at(moment: float) -> void:
	position = position_at(moment) + aside
	rotation.y = _yaw_at(moment)
	if _horse != null:
		var run := _horse.get_animation(&"Run").length
		_horse.play(&"Run")
		_horse.seek(fposmod(minf(moment, _topple), run), true)
	_pose(moment)
	var fallen := smoothstep(_topple, _topple + 0.5, moment)
	_body.rotation.z = fallen * 1.4
	_body.position.y = fallen * 0.3


func _yaw_at(moment: float) -> float:
	var yaw := 0.0
	var first := true
	for cue in _faces:
		var from: float = cue[0]
		if from > moment and not first:
			break
		var look: Vector3 = (cue[1] as Vector3) - position
		var aim := atan2(look.x, look.z)
		yaw = aim if first else lerp_angle(yaw, aim, clampf((moment - from) / BLEND, 0.0, 1.0))
		first = false
	if not _ring.is_empty() and moment < float(_ring["until"]):
		var turn: float = _ring["phase"] + moment * _ring["speed"]
		var reach: Vector2 = _ring["reach"]
		yaw = atan2(-sin(turn) * reach.x, cos(turn) * reach.y)
	var start := position_at(0.0) if _moves.is_empty() else position_at(float(_moves[0]["from"]))
	for move in _moves:
		var from: float = move["from"]
		if moment <= from:
			break
		var to: float = move["to"]
		if move["turned"] and moment < to:
			var way: Vector3 = (move["place"] as Vector3) - start
			yaw = lerp_angle(yaw, atan2(way.x, way.z), clampf(minf(moment - from, to - moment) / BLEND, 0.0, 1.0))
		start = move["place"]
	return yaw


func _cue_at(moment: float) -> int:
	var found := 0
	for index in range(1, _clips.size()):
		if float(_clips[index]["from"]) <= moment:
			found = index
	return found


func _pose(moment: float) -> void:
	var index := _cue_at(moment)
	var since := moment - float(_clips[index]["from"])
	if index == 0 or since >= BLEND or since < 0.0:
		_sample(_clips[index], moment)
		return
	_sample(_clips[index - 1], moment)
	var places: Array[Vector3] = []
	var turns: Array[Quaternion] = []
	for bone in range(_skeleton.get_bone_count()):
		places.append(_skeleton.get_bone_pose_position(bone))
		turns.append(_skeleton.get_bone_pose_rotation(bone))
	_sample(_clips[index], moment)
	var share := since / BLEND
	for bone in range(_skeleton.get_bone_count()):
		_skeleton.set_bone_pose_position(bone, places[bone].lerp(_skeleton.get_bone_pose_position(bone), share))
		_skeleton.set_bone_pose_rotation(bone, turns[bone].slerp(_skeleton.get_bone_pose_rotation(bone), share))


func _sample(cue: Dictionary, moment: float) -> void:
	var clip: String = cue["clip"]
	var length := _player.get_animation(clip).length
	var local: float = cue["start"] + maxf(moment - float(cue["from"]), 0.0) * float(cue["speed"])
	if cue["loops"]:
		local = fposmod(local, length)
	else:
		local = clampf(local, 0.0, length - 0.001)
	_player.play(clip)
	_player.seek(local, true)
