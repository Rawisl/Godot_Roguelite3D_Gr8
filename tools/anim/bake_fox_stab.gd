extends SceneTree
## Copies Melee_1H_Attack_Stab from the KayKit Rig_Medium pack onto the fox rig and saves it in the
## fox "combo" library: the thrust, fourth hit of the commander's combo. Same retarget as
## retarget_spawn_ground.gd (world-space rotation from rest). The clip also hides every slash trail,
## as the thrust has no mark of its own.
## Run: godot --headless --path . -s res://tools/anim/bake_fox_stab.gd

const SRC_LIB := "res://contents/assets/characters/additional animations/Animations/gltf/Rig_Medium/Rig_Medium_CombatMelee.glb"
const SRC_MODEL := "res://contents/assets/characters/commander/Characters/gltf/Knight.glb"
const FOX_MODEL := "res://contents/assets/characters/fox_commander/fox_commander.glb"
const FOX_LIB := "res://contents/assets/characters/fox_commander/animations/fox_combo.res"
const CLIP := &"Melee_1H_Attack_Stab"
const TRAILS: Array[String] = [
	"VFX_SlashTrail_M1_Chop", "VFX_SlashTrail_M2_Slice", "VFX_SlashTrail_M3_Spin", "VFX_SlashTrail_M3_Finisher",
]
const FPS := 30.0
const MAP := {
	"hips": "hips", "chest": "spine", "head": "head",
	"upperarm.l": "upper_arm.L", "lowerarm.l": "forearm.L",
	"upperarm.r": "upper_arm.R", "lowerarm.r": "forearm.R", "hand.r": "hand.R",
	"upperleg.l": "thigh.L", "lowerleg.l": "shin.L", "foot.l": "foot.L",
	"upperleg.r": "thigh.R", "lowerleg.r": "shin.R", "foot.r": "foot.R",
}


func _init() -> void:
	var src_anim: Animation = (load(SRC_LIB) as AnimationLibrary).get_animation(CLIP)
	var src := _skeleton(load(SRC_MODEL))
	var fox := _skeleton(load(FOX_MODEL))
	var src_prefix := "Rig_Medium/Skeleton3D:"
	var fox_path := "Fox_Rig/Skeleton3D:"
	var out := Animation.new()
	out.length = src_anim.length
	var rot_tracks := {}
	for fox_bone in MAP.values():
		var t := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(t, NodePath(fox_path + fox_bone))
		rot_tracks[fox_bone] = t
	var hips_pos := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hips_pos, NodePath(fox_path + "hips"))

	var src_rest_g := _global_rests(src)
	var fox_rest_g := _global_rests(fox)
	var src_hips := src.find_bone("hips")
	var fox_hips := fox.find_bone("hips")
	var height_ratio := fox_rest_g[fox_hips].origin.y / maxf(src_rest_g[src_hips].origin.y, 0.001)

	var frames := int(ceil(src_anim.length * FPS))
	for f in frames + 1:
		var time := minf(f / FPS, src_anim.length)
		var src_g := _sample_globals(src, src_anim, src_prefix, time)
		var fox_g: Array[Transform3D] = []
		fox_g.resize(fox.get_bone_count())
		for b in fox.get_bone_count():
			var parent := fox.get_bone_parent(b)
			var parent_g := Transform3D.IDENTITY if parent < 0 else fox_g[parent]
			var local := fox.get_bone_rest(b)
			var src_name := _source_of(fox.get_bone_name(b))
			if src_name != "":
				var s := src.find_bone(src_name)
				var delta := src_g[s].basis.get_rotation_quaternion() * src_rest_g[s].basis.get_rotation_quaternion().inverse()
				var want := delta * fox_rest_g[b].basis.get_rotation_quaternion()
				local.basis = Basis(parent_g.basis.get_rotation_quaternion().inverse() * want)
				out.rotation_track_insert_key(rot_tracks[fox.get_bone_name(b)], time, local.basis.get_rotation_quaternion())
			if b == fox_hips:
				var moved := (src_g[s_hips(src)].origin - src_rest_g[src_hips].origin) * height_ratio
				var world := fox_rest_g[b].origin + moved
				local.origin = parent_g.affine_inverse() * world
				out.position_track_insert_key(hips_pos, time, local.origin)
			fox_g[b] = parent_g * local
	for trail in TRAILS:
		var v := out.add_track(Animation.TYPE_VALUE)
		out.track_set_path(v, NodePath("../FoxSlashTrails/%s:visible" % trail))
		out.value_track_set_update_mode(v, Animation.UPDATE_DISCRETE)
		out.track_insert_key(v, 0.0, false)
	var lib: AnimationLibrary = load(FOX_LIB) if ResourceLoader.exists(FOX_LIB) else AnimationLibrary.new()
	if lib.has_animation(CLIP):
		lib.remove_animation(CLIP)
	lib.add_animation(CLIP, out)
	print("saved ", CLIP, " ", out.length, "s: ", ResourceSaver.save(lib, FOX_LIB))
	quit()


func s_hips(skel: Skeleton3D) -> int:
	return skel.find_bone("hips")


func _source_of(fox_bone: String) -> String:
	for key in MAP:
		if MAP[key] == fox_bone:
			return key
	return ""


func _skeleton(scene: PackedScene) -> Skeleton3D:
	return scene.instantiate().find_children("*", "Skeleton3D", true, false)[0]


func _global_rests(skel: Skeleton3D) -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	g.resize(skel.get_bone_count())
	for b in skel.get_bone_count():
		var parent := skel.get_bone_parent(b)
		g[b] = skel.get_bone_rest(b) if parent < 0 else g[parent] * skel.get_bone_rest(b)
	return g


func _sample_globals(skel: Skeleton3D, anim: Animation, prefix: String, time: float) -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	g.resize(skel.get_bone_count())
	for b in skel.get_bone_count():
		var local := skel.get_bone_rest(b)
		var path := NodePath(prefix + skel.get_bone_name(b))
		var rt := anim.find_track(path, Animation.TYPE_ROTATION_3D)
		if rt >= 0:
			local.basis = Basis(anim.rotation_track_interpolate(rt, time)).scaled(local.basis.get_scale())
		var pt := anim.find_track(path, Animation.TYPE_POSITION_3D)
		if pt >= 0:
			local.origin = anim.position_track_interpolate(pt, time)
		var parent := skel.get_bone_parent(b)
		g[b] = local if parent < 0 else g[parent] * local
	return g
