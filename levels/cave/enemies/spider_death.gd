extends RefCounted
## A dead spider: it is thrown over onto its back, its legs curl in, and it breaks up into ice. In
## place of the pack's clip, which tips the head into the floor and leaves the rear in the air.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
## Height of the flipped body's middle off the floor, as a share of the spider's height.
const BACK_HEIGHT := 0.7
const FLIP_SECONDS := 0.35
const BREAK_AFTER := 1.1
const CURL := 1.1


static func play(unit: Node3D, look: Node3D) -> void:
	var player := look.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null and player.has_animation(&"Idle"):
		player.play(&"Idle", 0.0)
		player.advance(0.0)
		player.pause()
	var height: float = look.get(&"height")
	var rest := look.position.y
	var side := 1.0 if randf() < 0.5 else -1.0
	var tween := look.create_tween()
	tween.tween_property(look, "rotation:z", PI * side, FLIP_SECONDS)
	tween.parallel().tween_method(func(u: float) -> void:
		look.position.y = rest + height * BACK_HEIGHT * u + sin(PI * u) * 0.7, 0.0, 1.0, FLIP_SECONDS)
	var skeletons := look.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_curl(skeletons[0] as Skeleton3D, look)
	var holder := unit.get_parent()
	tween.tween_interval(BREAK_AFTER)
	tween.tween_callback(func() -> void:
		var at := look.global_position
		Fx.shards(holder, at + Vector3.DOWN * 0.3, 14, 1.6, 0.32)
		Fx.cloud(holder, at, 0.8, 10, 0.7, Fx.FROST)
		look.visible = false)


## Bends every leg in under the belly.
static func _curl(skeleton: Skeleton3D, look: Node3D) -> void:
	var space := Basis.IDENTITY
	var step: Node3D = skeleton
	while step != look and step != null:
		space = step.basis.orthonormalized() * space
		step = step.get_parent() as Node3D
	var down := (space.inverse() * Vector3.DOWN).normalized()
	for bone in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(bone)
		if not name.begins_with("Leg") and not name.begins_with("Tibia"):
			continue
		var pose := skeleton.get_bone_global_pose(bone)
		var along := pose.basis.y.normalized()
		var axis := along.cross(down)
		if axis.length_squared() < 0.001:
			continue
		var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
		var from := skeleton.get_bone_pose_rotation(bone)
		var bent := Basis(axis.normalized(), CURL) * pose.basis.orthonormalized()
		var to := (parent.inverse() * bent).get_rotation_quaternion()
		skeleton.create_tween().tween_method(func(u: float) -> void:
			skeleton.set_bone_pose_rotation(bone, from.slerp(to, u)), 0.0, 1.0, FLIP_SECONDS + 0.25)
