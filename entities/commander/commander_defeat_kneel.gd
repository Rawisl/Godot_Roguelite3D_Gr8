class_name CommanderDefeatKneel
extends Node
## While the Fortress falls (the defeat outro over the paused battlefield), the commander turns to the
## gate wherever it stands, lets its sword fall, drops onto both knees and holds its head in both
## hands until the film is over. Nothing of the fight moves meanwhile: this node and the fox's
## animation player alone run through the pause.

const CLIP := &"general/Defeat_Kneel"
const LOOP_CLIP := &"general/Defeat_Kneel_Loop"
## Seconds to blend from whatever the fox was doing.
const BLEND := 0.2
## Seconds to turn round to the gate.
const TURN_SECONDS := 0.35
## Seconds after the start the sword leaves the hand, and how long it falls.
const DROP_AT := 0.15
const FALL_SECONDS := 0.42
## Height of the fallen blade over the ground.
const BLADE_REST := 0.04

var _hero: Node3D
var _pivot: Node3D
var _player: AnimationPlayer


## Makes the commander kneel facing point. Does nothing for a commander that is dead, in the Hazard
## room or not on the field.
static func play(tree: SceneTree, point: Vector3) -> CommanderDefeatKneel:
	var hero := tree.get_first_node_in_group(&"commander") as Node3D
	if hero == null or not hero.is_visible_in_tree() or bool(hero.get(&"is_dead")):
		return null
	if hero.has_method(&"is_in_hazard_room") and hero.call(&"is_in_hazard_room"):
		return null
	var pivot := hero.get_node_or_null(^"%AimPivot") as Node3D
	var player := hero.get(&"_anim_player") as AnimationPlayer
	if pivot == null or player == null or not player.has_animation(CLIP):
		return null
	var kneel := CommanderDefeatKneel.new()
	kneel._hero = hero
	kneel._pivot = pivot
	kneel._player = player
	hero.add_child(kneel)
	kneel._start(point)
	return kneel


func _start(point: Vector3) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	# A skill may have lifted or pushed the model off its pivot (Sky Leap): it comes back to the ground.
	var model := _pivot.get_node_or_null(^"Model") as Node3D
	if model != null:
		model.position = Vector3.ZERO
	var flat := Vector3(point.x - _hero.global_position.x, 0.0, point.z - _hero.global_position.z)
	if flat.length() > 0.05:
		var yaw := atan2(flat.x, flat.z)
		var from := _pivot.rotation.y
		var turn := create_tween().set_ignore_time_scale(true)
		turn.tween_method(func(w: float) -> void:
			_pivot.rotation.y = lerp_angle(from, yaw, w), 0.0, 1.0, TURN_SECONDS) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_player.speed_scale = 1.0
	_player.play(CLIP, BLEND)
	_player.queue(LOOP_CLIP)
	var drop := create_tween().set_ignore_time_scale(true)
	drop.tween_interval(DROP_AT)
	drop.tween_callback(_drop_weapons)


## The sword in hand, whichever it is, falls flat beside the commander and stays there.
func _drop_weapons() -> void:
	for blade in _blades():
		var world := blade.global_transform
		var ground := _hero.global_position.y + BLADE_REST
		blade.get_parent().remove_child(blade)
		_hero.get_parent().add_child(blade)
		blade.global_transform = world
		blade.process_mode = Node.PROCESS_MODE_ALWAYS
		# The blade's long side swings down flat, still pointing the way it did.
		var length := (world.basis * _long_axis(blade)).normalized()
		var flat := Vector3(length.x, 0.0, length.z)
		if flat.length() < 0.2:
			flat = _pivot.global_basis.z
		var lay := Quaternion(length, flat.normalized())
		var to := Transform3D(Basis(lay) * world.basis, Vector3(world.origin.x, ground, world.origin.z))
		var fall := create_tween().set_ignore_time_scale(true)
		fall.tween_method(func(w: float) -> void:
			if is_instance_valid(blade):
				blade.global_transform = world.interpolate_with(to, w), 0.0, 1.0, FALL_SECONDS) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		# A small bounce as it lands.
		fall.tween_method(func(lift: float) -> void:
			if is_instance_valid(blade):
				blade.global_position.y = ground + lift, 0.0, 0.05, 0.08).set_ease(Tween.EASE_OUT)
		fall.tween_method(func(lift: float) -> void:
			if is_instance_valid(blade):
				blade.global_position.y = ground + lift, 0.05, 0.0, 0.1).set_ease(Tween.EASE_IN)
		tree_exiting.connect(blade.queue_free)


## The local axis along the longest side of the meshes of a weapon model.
static func _long_axis(blade: Node3D) -> Vector3:
	var box := AABB()
	var meshes: Array = [blade] if blade is MeshInstance3D else []
	meshes.append_array(blade.find_children("*", "MeshInstance3D", true, false))
	for mesh: MeshInstance3D in meshes:
		var part := blade.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	var size := box.size
	if size.x >= size.y and size.x >= size.z:
		return Vector3.RIGHT
	return Vector3.UP if size.y >= size.z else Vector3.BACK


## What the hands hold now: the base sword, or the boss weapon on the mount and the one for the left hand.
func _blades() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for group: StringName in [&"weapon_default_model", &"weapon_mount", &"weapon_mount_left"]:
		for node in get_tree().get_nodes_in_group(group):
			if not _hero.is_ancestor_of(node) or not (node as Node3D).is_visible_in_tree():
				continue
			if group != &"weapon_default_model":
				for child in node.get_children():
					if child is Node3D and (child as Node3D).visible:
						found.append(child)
			else:
				found.append(node)
	return found
