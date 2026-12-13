extends SceneTree
## Run with Godot --headless --script res://tools/bake_combo7.gd after editing the clips.

const MODEL := preload("res://contents/assets/characters/fox_commander/animations/fox_combo7.glb")
const LIBRARY := preload("res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res")
const OUTPUT := "res://art/vfx/fox_commander/combo7_paths.tres"
const MIN_SPEED := 3.0
const FROM := 0.15
const FINISHER_SWEEP_START := 0.17
var _paths := {}
var _floor_time := INF
var _floor_point := Vector3.ZERO


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	_record_paths()
	if _paths.size() != 7 or not is_finite(_floor_time):
		push_error("Incomplete combo sweep data")
		quit(1)
		return
	var data := Resource.new()
	data.set_meta(&"paths", _paths)
	data.set_meta(&"floor_time", _floor_time)
	data.set_meta(&"floor_point", _floor_point)
	data.set_meta(&"sweep_start", FINISHER_SWEEP_START)
	quit(ResourceSaver.save(data, OUTPUT))


func _record_paths() -> void:
	var ghost := MODEL.instantiate() as Node3D
	ghost.visible = false
	root.add_child(ghost)
	var ap := ghost.find_child("AnimationPlayer", true, false) as AnimationPlayer
	# Sample the same clips that the visible fox plays.
	ap.remove_animation_library(&"")
	ap.add_animation_library(&"", LIBRARY)
	var sw := ghost.find_child("FoxSword", true, false) as MeshInstance3D
	var box := sw.mesh.get_aabb()
	var axis := 0
	for i in 3:
		if box.size[i] > box.size[axis]:
			axis = i
	var tip_l := box.get_center()
	var base_l := box.get_center()
	tip_l[axis] = box.end[axis]
	base_l[axis] = box.position[axis]
	# The sword hangs off a bone attachment, which only follows the skeleton on its next update,
	# so the blade is placed from the hand bone's pose straight away instead.
	var skel := ghost.find_child("Skeleton3D", true, false) as Skeleton3D
	var bone := skel.find_bone("hand.R")
	var attach := sw.get_parent() as Node3D
	var rel := attach.global_transform.affine_inverse() * sw.global_transform
	var bone_rest := skel.global_transform.affine_inverse() * attach.global_transform
	var offset := skel.get_bone_global_pose(bone).affine_inverse() * bone_rest
	var step := 1.0 / 120.0
	for clip in ap.get_animation_list():
		if not String(clip).begins_with("Combo7_") or String(clip).ends_with("_src"):
			continue
		ap.play(clip)
		var length := ap.get_animation(clip).length
		var times: Array = []
		var bases: Array = []
		var tips: Array = []
		var t := 0.0
		while t <= length:
			ap.seek(t, true)
			var xf := ghost.global_transform.affine_inverse() * skel.global_transform \
				* skel.get_bone_global_pose(bone) * offset * rel
			times.append(t)
			bases.append(xf * base_l)
			tips.append(xf * tip_l)
			t += step
		# The sweep is the longest stretch near the clip's top blade speed (the wind-up and the
		# recovery move too, but much slower).
		var speeds: Array = [0.0]
		var top := 0.0
		for i in range(1, tips.size()):
			var v: float = (tips[i] as Vector3).distance_to(tips[i - 1]) / step
			speeds.append(v)
			top = maxf(top, v)
		var gate := maxf(MIN_SPEED, top * 0.4)
		var best := Vector2i(-1, -1)
		var run_start := -1
		for i in range(1, tips.size()):
			var fast: bool = float(speeds[i]) >= gate
			if fast and run_start < 0:
				run_start = i - 1
			if (not fast or i == tips.size() - 1) and run_start >= 0:
				var end := i if fast else i - 1
				if end - run_start > best.y - best.x:
					best = Vector2i(run_start, end)
				run_start = -1
		if clip == &"Combo7_7":
			var crossing := _floor_crossing(tips)
			if crossing >= 0:
				var first := mini(times.bsearch(FINISHER_SWEEP_START), crossing - 1)
				best = _floor_sweep(tips, crossing, first)
				var above: Vector3 = tips[crossing - 1]
				var below: Vector3 = tips[crossing]
				var weight := above.y / (above.y - below.y)
				_floor_time = lerpf(times[crossing - 1], times[crossing], weight)
				_floor_point = above.lerp(below, weight)
		if best.x < 0:
			continue
		var b := PackedVector3Array()
		var p := PackedVector3Array()
		for i in range(best.x, best.y + 1):
			b.append((bases[i] as Vector3).lerp(tips[i], FROM))
			p.append(tips[i])
		_paths[clip] = {"t0": times[best.x], "t1": times[best.y], "base": b, "tip": p}
	ghost.queue_free()


func _floor_crossing(tips: Array) -> int:
	for i in range(1, tips.size()):
		if (tips[i - 1] as Vector3).y > 0.0 and (tips[i] as Vector3).y <= 0.0:
			return i
	return -1


func _floor_sweep(tips: Array, crossing: int, first: int) -> Vector2i:
	# Continue the trail until the sword emerges or the clip ends below the floor.
	for i in range(crossing + 1, tips.size()):
		if (tips[i] as Vector3).y > 0.0:
			return Vector2i(first, i)
	return Vector2i(first, tips.size() - 1)
