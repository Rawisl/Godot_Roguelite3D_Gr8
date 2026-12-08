extends SceneTree
## Prints where a boss's striking bones travel over its attack clips, in the boss's own space
## (metres, +Z forward), so hit boxes and hit windows can be laid on the real swing.
## Run: godot --headless --path . -s res://tools/anim/measure_boss_strikes.gd -- <boss> [step]
## boss is centipede or bulwark; step is the sample step in clip seconds (default 1/30).

const CENTIPEDE_SCENE := "res://entities/enemy/skeletal_centipede.tscn"
const BULWARK_SCENE := "res://entities/enemy/bulwark.tscn"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var boss := args[0] if args.size() > 0 else "centipede"
	var step := float(args[1]) if args.size() > 1 else 1.0 / 30.0
	var scene: PackedScene = load(CENTIPEDE_SCENE if boss == "centipede" else BULWARK_SCENE)
	var unit := scene.instantiate() as Node3D
	root.add_child(unit)
	await process_frame
	unit.set_process(false)
	unit.set_physics_process(false)
	var player := unit.get(&"anim_player") as AnimationPlayer
	var skeleton := (unit.get_node(^"Model") as Node3D).find_child("Skeleton3D", true, false) as Skeleton3D
	if player == null or skeleton == null:
		push_error("no animation player or skeleton")
		quit(1)
		return
	if boss == "centipede":
		_measure_centipede(unit, player, skeleton, step)
	else:
		_measure_bulwark(unit, player, skeleton, step)
	quit(0)


func _measure_centipede(unit: Node3D, player: AnimationPlayer, skeleton: Skeleton3D, step: float) -> void:
	var cdata = unit.get(&"cdata")
	var scale: float = cdata.model_scale
	var shapes: Array = [cdata.scythe_hitbox_l, cdata.scythe_hitbox_r]
	print("hurt box: centre ", unit.get(&"_hurt_box_center") if unit.get(&"_hurt_box_center") != null else "-")
	for part in cdata.hurt_parts:
		var bone: int = skeleton.find_bone(part.bone)
		var pose := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
		var anchor := Transform3D(pose.basis.orthonormalized(), pose.origin)
		var c: Vector3 = unit.to_local(anchor * (part.center * scale))
		print("hurt part %s centre %s size %s" % [part.bone, c, part.size * scale])
	for clip in [&"light_attack_1", &"light_attack_2", &"light_attack_3", &"light_attack_combo"]:
		if not player.has_animation(clip):
			continue
		var length := player.get_animation(clip).length
		print("\n== %s (%.3fs)" % [clip, length])
		print("t      | L tip (x y z)            | R tip (x y z)")
		player.play(clip, 0.0)
		var t := 0.0
		while t <= length + 0.0001:
			player.seek(t, true)
			skeleton.force_update_all_bone_transforms()
			var tips: Array[Vector3] = []
			for shape in shapes:
				var bone: int = skeleton.find_bone(shape.bone)
				var pose := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				var anchor := Transform3D(pose.basis.orthonormalized(), pose.origin)
				var local: Transform3D = shape.local_transform(scale)
				var half: float = shape.size.y * scale * 0.5
				tips.append(unit.to_local(anchor * local * Vector3(0.0, half, 0.0)))
			print("%.3f  | %6.2f %6.2f %6.2f     | %6.2f %6.2f %6.2f" % [t, tips[0].x, tips[0].y, tips[0].z,
					tips[1].x, tips[1].y, tips[1].z])
			t += step


func _measure_bulwark(unit: Node3D, player: AnimationPlayer, skeleton: Skeleton3D, step: float) -> void:
	var names := PackedStringArray()
	for i in skeleton.get_bone_count():
		names.append(skeleton.get_bone_name(i))
	print("bones: ", ", ".join(names))
	var hand := -1
	for candidate in ["hand.r", "handslot.r", "hand.R", "Hand.R", "mixamorig_RightHand"]:
		hand = skeleton.find_bone(candidate)
		if hand >= 0:
			break
	for clip in [&"melee/Melee_1H_Slash", &"melee/Melee_1H_Stab"]:
		if not player.has_animation(clip) or hand < 0:
			continue
		var length := player.get_animation(clip).length
		print("\n== %s (%.3fs), bone %s" % [clip, length, skeleton.get_bone_name(hand)])
		player.play(clip, 0.0)
		var t := 0.0
		while t <= length + 0.0001:
			player.seek(t, true)
			skeleton.force_update_all_bone_transforms()
			var pose := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
			var p := unit.to_local(pose.origin)
			var yaw := rad_to_deg(atan2(p.x, p.z))
			print("%.3f  | %6.2f %6.2f %6.2f  yaw %7.1f" % [t, p.x, p.y, p.z, yaw])
			t += step
