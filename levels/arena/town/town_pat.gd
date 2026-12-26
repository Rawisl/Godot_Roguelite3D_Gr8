class_name TownPat
extends Node
## The commander patting a child on the head: the child steps up and sits down, the fox lays its
## left paw on it, the child shuts its eyes in a smile and little hearts go up, then it hops up and
## cheers. The commander is held meanwhile; a step, a dodge or the alarm bell lets go at once.

const ACTION := &"pat"
## How far in front of the commander the child sits, and how far round to the left paw's side.
const DISTANCE := 0.6
const SIDE := 0.31
## Seconds from the start: the child is in place, the paw lands, the paw leaves, all over.
const PLACED := 0.4
const TOUCH := 0.85
const LEAVE := 2.9
const DONE := 3.5
## Seconds the paw takes to get there and back.
const ARM := 0.3
## The arm can be broken off with the movement keys after this long.
const BREAK_AFTER := 0.3
## How high the top of a head is over its joint, at head size 1.
const CROWN := 0.94
const HEARTS := 4

var child: Townsperson

var _commander: Node3D
var _reach: PatReach
var _nuzzle: PatNuzzle
var _time := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _hearts: Array[Sprite3D] = []


func _ready() -> void:
	var picture := _heart_picture()
	for i in HEARTS:
		var heart := Sprite3D.new()
		heart.texture = picture
		heart.pixel_size = 0.0055
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		heart.no_depth_test = true
		heart.visible = false
		add_child(heart)
		_hearts.append(heart)


func is_running() -> bool:
	return child != null


func start(person: Townsperson, commander: Node3D) -> void:
	if is_running():
		return
	child = person
	_commander = commander
	_time = 0.0
	# The group TownChat's board uses: it holds the commander still and keeps the stalls shut.
	add_to_group(DialogueBalloon.OPEN_GROUP)

	var toward := child.global_position - commander.global_position
	toward.y = 0.0
	toward = toward.normalized() if toward.length_squared() > 0.001 else Vector3.BACK
	_from = child.global_position
	_to = commander.global_position + toward * DISTANCE
	_to.y = _from.y
	if commander.has_method(&"face_toward"):
		# Turned so the child is a little to the left, under the free paw.
		commander.call(&"face_toward", toward.rotated(Vector3.UP, -SIDE))

	child.posed = true
	var player := child.anim
	player.active = true
	player.play(&"Sit_Floor_Down", 0.2, 1.8)
	player.queue(&"Sit_Floor_Idle")

	var fox := commander.find_child("Fox_Rig", true, false)
	if fox != null:
		_reach = PatReach.new()
		_reach.influence = 0.0
		fox.get_node(^"Skeleton3D").add_child(_reach)
	_nuzzle = PatNuzzle.new()
	_nuzzle.influence = 0.0
	_skeleton().add_child(_nuzzle)

	var rig := _camera_rig()
	if rig != null:
		rig.show_wall_spot(_to + Vector3(0, 0.8, 0), 0.45, 0.6)


## Lets go of everything at once, wherever the pat had got to.
func stop() -> void:
	if not is_running():
		return
	if is_instance_valid(_reach):
		_reach.queue_free()
	if is_instance_valid(_nuzzle):
		_nuzzle.queue_free()
	for heart in _hearts:
		heart.visible = false
	remove_from_group(DialogueBalloon.OPEN_GROUP)
	if is_instance_valid(child):
		TownLooks.set_happy(child.model, false)
		# Cut short while sitting, the walk or idle clip stands it back up.
		child.posed = false
	child = null
	var rig := _camera_rig()
	if rig != null:
		rig.release_spot(0.45)


func _process(delta: float) -> void:
	if not is_running() or TimeManager.is_paused:
		return
	if not is_instance_valid(_commander) or not is_instance_valid(child) or _broken_off():
		stop()
		return
	var before := _time
	_time += delta

	var settle := clampf(_time / PLACED, 0.0, 1.0)
	child.global_position = _from.lerp(_to, smoothstep(0.0, 1.0, settle))
	var back := _commander.global_position - child.global_position
	child.rotation.y = lerp_angle(child.rotation.y, atan2(back.x, back.z), 1.0 - exp(-12.0 * delta))

	var held := clampf((_time - (TOUCH - ARM)) / ARM, 0.0, 1.0) * clampf((LEAVE + ARM - _time) / ARM, 0.0, 1.0)
	held = smoothstep(0.0, 1.0, held)
	if _reach != null:
		_reach.influence = held
		_reach.target = paw_target(_time)
	_nuzzle.influence = held

	if before < TOUCH and _time >= TOUCH:
		TownLooks.set_happy(child.model, true)
	if before < LEAVE and _time >= LEAVE:
		child.anim.play(&"Sit_Floor_StandUp", 0.2, 1.9)
		child.anim.queue(&"Cheering")
	_float_hearts()

	if _time >= DONE:
		_finish()


## Where the paw should be `at` seconds in: on the top of the child's head, bobbing as it strokes.
func paw_target(at: float) -> Vector3:
	var skeleton := _skeleton()
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"head"))
	var size: float = child.look.get("head_size", 1.0)
	var top := head.origin + head.basis.y * CROWN * size
	var stroke := maxf(sin((at - TOUCH) * TAU * 1.8), 0.0)
	var near := (_commander.global_position - child.global_position).slide(Vector3.UP).normalized()
	return top + near * (0.08 + 0.05 * sin((at - TOUCH) * TAU * 0.9)) + Vector3(0, 0.02 + 0.09 * stroke, 0)


## The cheer goes on by itself; the commander is free again.
func _finish() -> void:
	var cheering := child
	var player := cheering.anim
	stop()
	# Stays put until the cheer ends, then goes about its round again.
	cheering.posed = true
	get_tree().create_timer(1.6, false).timeout.connect(func() -> void:
		if is_instance_valid(cheering) and child != cheering and is_instance_valid(player):
			cheering.posed = false)


func _broken_off() -> bool:
	if _commander.get(&"is_dodging") == true or _commander.get(&"is_dead") == true or ScreenManager.has_dialog():
		return true
	var town: TownState = _commander.get(&"town_state")
	if town != null and not town.in_town:
		return true
	return _time > BREAK_AFTER and Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") != Vector2.ZERO


func _float_hearts() -> void:
	for i in HEARTS:
		var age := (_time - TOUCH - 0.15 - i * 0.45) / 0.9
		var heart := _hearts[i]
		heart.visible = age > 0.0 and age < 1.0
		if heart.visible:
			var side := 0.28 if i % 2 == 0 else -0.28
			heart.global_position = child.global_position + Vector3(side, 0.95 + age * 0.55, 0.05 * i)
			heart.modulate.a = 1.0 - smoothstep(0.55, 1.0, age)


func _skeleton() -> Skeleton3D:
	return child.model.get_node(^"Rig_Medium/Skeleton3D") as Skeleton3D


func _camera_rig() -> CameraRig:
	return get_tree().get_first_node_in_group(&"camera_rig") as CameraRig if is_inside_tree() else null


static func _heart_picture() -> ImageTexture:
	var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var p := Vector2((x - 15.5) / 12.5, (13.0 - y) / 12.5)
			# The heart curve: inside where this is below zero.
			var value := pow(p.x * p.x + p.y * p.y - 1.0, 3.0) - p.x * p.x * pow(p.y, 3.0)
			if value <= 0.0:
				image.set_pixel(x, y, Color("#ff7a93") if value < -0.03 else Color("#7a2236"))
	return ImageTexture.create_from_image(image)
