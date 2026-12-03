extends Node3D

## CentipedeFx on the real centipede model: the slash clips resolve every track, the bone
## attachments follow the skeleton, the roll and spit switches work, particle physics follow the
## model scale, and BossFxManager reads a boss's own anchors while the Bulwark keeps its own.

const MODEL_SCENE: PackedScene = preload("res://contents/assets/characters/enemy and boss/skeletal_centipede/skeletal_centipede_model.tscn")
const FX_SCENE: PackedScene = preload("res://art/vfx/centipede_fx.tscn")
const LIBRARY: AnimationLibrary = preload("res://art/vfx/centipede_fx_library.tres")
const BULWARK_MODEL: PackedScene = preload("res://contents/assets/characters/enemy and boss/boss_bulwark_model.tscn")
const SLASH_CLIPS: Array[StringName] = [&"la1_vfx", &"la2_vfx", &"la3_vfx", &"combo_vfx"]

var passes: int = 0
var fails: int = 0


## Boss stand-in that supplies its own anchors, like the real centipede does.
class FakeCentipede extends Node3D:
	func get_fx_anchors() -> Dictionary:
		return {
			"core_bone": &"Torso_Upper", "core_offset": Vector3(0.0, 0.1, 0.3),
			"core_fallback": Vector3(0.0, 0.6, 0.7),
			"vent_bones": [&"Shoulder.L", &"Shoulder.R"], "vent_offset": Vector3(0.0, 0.15, -0.1),
			"vent_fallback": Vector3(0.0, 1.0, 0.3),
		}


## Boss stand-in whose anchors ask for no core sphere.
class FakeCorelessBoss extends FakeCentipede:
	func get_fx_anchors() -> Dictionary:
		var anchors := super()
		anchors["show_core"] = false
		return anchors


func _ready() -> void:
	print("\n=======================================================")
	print("              CENTIPEDE FX VERIFICATION                ")
	print("=======================================================")

	await test_library_tracks_resolve()
	await test_la1_trail_progresses()
	await test_blade_white_shell_rests_dark()
	await test_blade_white_shell_follows_glow()
	await test_head_follows_bone()
	await test_spit_switch()
	await test_roll_switches()
	await test_stop_all_clears()
	await test_bone_attachments_match_skeleton()
	await test_eye_halo()
	await test_hold_resume_slash()
	await test_detach_slash()
	await test_particles_follow_scale()
	await test_spit_speed_scale()
	await test_pool_mesh_disc()
	await test_fx_manager_reads_anchors()
	await test_fx_manager_keeps_bulwark()
	await test_fx_manager_hides_core()
	await test_core_scene_replaces_sphere()
	await test_core_armored_state()
	await test_core_exposed_state()
	await test_core_front_limit()
	await test_core_enrage()
	await test_core_pulse()
	await test_core_defeated()
	await test_core_hidden_without_show_core()
	await test_core_data_defaults()
	await test_core_placement_at_scale_3()
	await test_core_follows_bone_in_attack()
	await test_real_spawn_order_single_core()
	await test_real_spawn_core_placement()
	await test_real_spawn_core_size()
	await test_two_bosses_each_have_a_core()
	await test_two_bosses_armor_break_is_per_boss()
	await test_two_bosses_enrage_lights_both()
	await test_two_bosses_one_defeated()
	await test_rig_dropped_when_boss_leaves()
	await test_two_bosses_real_death_stays_dark()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		push_error("  [FAIL] %s" % test_name)


## A model with the effects bound, wrapped in a node scaled like the boss's Model node.
func _make_rig(model_scale: float = 1.0) -> Dictionary:
	var holder := Node3D.new()
	holder.scale = Vector3.ONE * model_scale
	add_child(holder)
	var model := MODEL_SCENE.instantiate()
	holder.add_child(model)
	var fx := FX_SCENE.instantiate() as CentipedeFx
	holder.add_child(fx)
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mesh := skeleton.get_node("SkeletalCentipede_Mesh") as MeshInstance3D
	fx.bind(skeleton, mesh)
	return {"holder": holder, "model": model, "fx": fx, "skeleton": skeleton, "mesh": mesh}


func _free_rig(rig: Dictionary) -> void:
	(rig.holder as Node).free()


func _uniform(node: Node, uniform: StringName) -> float:
	return ShaderParams.get_param(node as GeometryInstance3D, uniform) as float


func test_no_instance_uniforms_and_per_mesh_values() -> void:
	for shader_path in ["boss_blade_glow", "boss_roll_eye_glow", "boss_roll_eye_halo", "boss_roll_speed_lines", "boss_slash_crescent"]:
		var code := FileAccess.get_file_as_string("res://art/shaders/%s.gdshader" % shader_path)
		assert_true(not code.is_empty() and not code.contains("instance uniform"),
			"%s declares no instance uniforms (Web build)" % shader_path)
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	var eye_l := fx.get_node("Head/EyeL") as MeshInstance3D
	var eye_r := fx.get_node("Head/EyeR") as MeshInstance3D
	ShaderParams.set_param(eye_l, &"glow", 0.25)
	ShaderParams.set_param(eye_r, &"glow", 0.75)
	assert_true(is_equal_approx(_uniform(eye_l, &"glow"), 0.25) and is_equal_approx(_uniform(eye_r, &"glow"), 0.75)
		and eye_l.material_override != eye_r.material_override,
		"two eyes hold different glow at once (per-mesh material copy)")
	var trail_a := fx.get_node("SlashCombo/VFX_SlashCombo_01") as MeshInstance3D
	var trail_b := fx.get_node("SlashCombo/VFX_SlashCombo_02") as MeshInstance3D
	assert_true(trail_a.material_override != trail_b.material_override,
		"slash trails each own a material copy so the clips animate them separately")
	_free_rig(rig)
	await get_tree().process_frame


func test_library_tracks_resolve() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	var player := fx.get_node("VfxPlayer") as AnimationPlayer
	var missing := 0
	var preview_only := 0
	for clip in SLASH_CLIPS:
		var anim := player.get_animation(clip)
		for i in anim.get_track_count():
			var path := anim.track_get_path(i)
			if fx.get_node_or_null(NodePath(path.get_concatenated_names())) == null:
				missing += 1
				push_error("unresolved track %s in %s" % [path, clip])
			var text := str(path)
			if text.begins_with("Boss") or text.begins_with("Camera3D") or anim.track_get_type(i) == Animation.TYPE_ANIMATION:
				preview_only += 1
	assert_true(LIBRARY.has_animation(&"la1_vfx") and LIBRARY.has_animation(&"combo_vfx") and player.has_animation(&"la3_vfx"), "tc1 the player carries the four slash clips")
	assert_true(missing == 0, "tc1 every track of every slash clip resolves a node (%d missing)" % missing)
	assert_true(preview_only == 0, "tc1 no preview-only tracks are left in the library")
	_free_rig(rig)
	await get_tree().process_frame


func test_la1_trail_progresses() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	var player := fx.get_node("VfxPlayer") as AnimationPlayer
	fx.play_slash(&"la1_vfx", 1.0)
	player.advance(0.7)
	var progress := _uniform(fx.get_node("SlashLA1/VFX_SlashLA1"), &"progress")
	assert_true(progress > 0.0 and progress < 1.0, "tc2 la1 trail is mid-sweep at 0.7 s (progress %.2f)" % progress)
	assert_true(is_zero_approx(_uniform(fx.get_node("SlashLA2/VFX_SlashLA2"), &"progress")), "tc2 the other trails stay idle")
	_free_rig(rig)
	await get_tree().process_frame


func test_head_follows_bone() -> void:
	var rig := _make_rig()
	await get_tree().process_frame
	await get_tree().process_frame
	var fx := rig.fx as CentipedeFx
	var head := fx.get_node("Head") as BoneAttachment3D
	assert_true(head.use_external_skeleton and not head.external_skeleton.is_empty(), "tc3 the head attachment is bound to the external skeleton")
	var d := head.global_position.distance_to(Vector3(0.0, 0.83, 0.61))
	assert_true(d < 0.05, "tc3 the head attachment sits on the Head bone at rest (off by %.3f)" % d)
	var scythe := fx.get_node("ScytheR") as BoneAttachment3D
	assert_true(scythe.global_position.x < -0.3, "tc3 ScytheR sits on the right (negative x) scythe")
	assert_true((rig.mesh as MeshInstance3D).material_overlay != null, "tc3 bind puts the glow overlay on the body mesh")
	_free_rig(rig)
	await get_tree().process_frame


func test_spit_switch() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	await get_tree().process_frame
	var parts: Array[CPUParticles3D] = []
	for nm in ["Core", "Drops", "Smoke"]:
		parts.append(fx.get_node("Head/SpitEmitter/" + nm) as CPUParticles3D)
	fx.set_spit_emitting(true)
	assert_true(parts.all(func(p: CPUParticles3D) -> bool: return p.emitting), "tc4 set_spit_emitting(true) turns on all three spit particles")
	var origin := fx.get_spit_origin()
	assert_true(origin.distance_to((fx.get_node("Head/SpitEmitter") as Node3D).global_position) < 0.001 and origin.z > 0.4, "tc4 the spit origin is the mouth, in front of the body")
	fx.set_spit_emitting(false)
	assert_true(parts.all(func(p: CPUParticles3D) -> bool: return not p.emitting), "tc4 set_spit_emitting(false) turns them off")
	_free_rig(rig)
	await get_tree().process_frame


func test_roll_switches() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	fx.set_eye_glow(0.7)
	assert_true(is_equal_approx(_uniform(fx.get_node("Head/EyeL"), &"glow"), 0.7) and is_equal_approx(_uniform(fx.get_node("Head/EyeR"), &"glow"), 0.7), "tc5 eye glow reaches both eyes")
	fx.set_eye_sparks(true)
	assert_true((fx.get_node("Head/EyeL/SparksL") as CPUParticles3D).emitting and (fx.get_node("Head/EyeR/SparksR") as CPUParticles3D).emitting, "tc5 eye sparks switch on")
	fx.set_speed_lines(0.5)
	assert_true(is_equal_approx(_uniform(fx.get_node("RollSpeedLines"), &"intensity"), 0.5), "tc5 speed line intensity is set")
	fx.set_body_glow(0.4)
	assert_true(is_equal_approx(float((rig.mesh as MeshInstance3D).material_overlay.get_shader_parameter(&"glow")), 0.4), "tc5 body glow is set on the body mesh")
	_free_rig(rig)
	await get_tree().process_frame


func test_stop_all_clears() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	fx.play_slash(&"la3_vfx", 1.0)
	(fx.get_node("VfxPlayer") as AnimationPlayer).advance(0.7)
	fx.set_eye_glow(1.0)
	fx.set_eye_sparks(true)
	fx.set_speed_lines(1.0)
	fx.set_body_glow(1.0)
	fx.set_spit_emitting(true)
	fx.stop_all()
	var player := fx.get_node("VfxPlayer") as AnimationPlayer
	assert_true(not player.is_playing() and is_zero_approx(_uniform(fx.get_node("SlashLA3/VFX_SlashLA3_L"), &"opacity")), "tc6 stop_all stops the trail clip and hides the trail")
	var quiet := not (fx.get_node("Head/EyeL/SparksL") as CPUParticles3D).emitting \
			and not (fx.get_node("Head/SpitEmitter/Core") as CPUParticles3D).emitting \
			and not (fx.get_node("ScytheR/StarParticlesR") as CPUParticles3D).emitting
	assert_true(quiet, "tc6 stop_all silences sparks, spit and stars")
	assert_true(is_zero_approx(float((rig.mesh as MeshInstance3D).material_overlay.get_shader_parameter(&"glow"))) and is_zero_approx(_uniform(fx.get_node("Head/EyeL"), &"glow")), "tc6 stop_all clears the glows")
	_free_rig(rig)
	await get_tree().process_frame


func test_bone_attachments_match_skeleton() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	var skeleton := rig.skeleton as Skeleton3D
	var bad := 0
	var count := 0
	for node in fx.find_children("*", "BoneAttachment3D", true, false):
		var attachment := node as BoneAttachment3D
		count += 1
		var idx := skeleton.find_bone(attachment.bone_name)
		if idx < 0 or attachment.bone_idx != idx or attachment.get_skeleton() != skeleton:
			bad += 1
			push_error("attachment %s: bone_idx %d, skeleton bone %d" % [attachment.name, attachment.bone_idx, idx])
	assert_true(count >= 3 and bad == 0, "tc7 every bone attachment is on the bone of its name (%d of %d off)" % [bad, count])
	_free_rig(rig)
	await get_tree().process_frame


func test_eye_halo() -> void:
	var rig := _make_rig(3.0)
	var fx := rig.fx as CentipedeFx
	await get_tree().process_frame
	var halo_l := fx.get_node("Head/EyeL/HaloL") as MeshInstance3D
	var halo_r := fx.get_node("Head/EyeR/HaloR") as MeshInstance3D
	var world_size := (halo_l.mesh as QuadMesh).size.x * halo_l.global_transform.basis.x.length()
	assert_true(world_size >= 0.3, "tc7 the halo is at least 0.3 m wide at scale 3 (%.2f m)" % world_size)
	fx.set_eye_glow(0.8)
	assert_true(is_equal_approx(_uniform(halo_l, &"glow"), 0.8) and is_equal_approx(_uniform(halo_r, &"glow"), 0.8), "tc7 eye glow reaches both halos")
	fx.stop_all()
	assert_true(is_zero_approx(_uniform(halo_l, &"glow")) and is_zero_approx(_uniform(halo_r, &"glow")), "tc7 stop_all darkens both halos")
	_free_rig(rig)
	await get_tree().process_frame


func test_hold_resume_slash() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	var player := fx.get_node("VfxPlayer") as AnimationPlayer
	fx.play_slash(&"combo_vfx", 1.0)
	player.advance(0.3)
	var held_at := player.current_animation_position
	fx.hold_slash()
	assert_true(not player.is_playing() and player.assigned_animation == &"combo_vfx" and is_equal_approx(player.current_animation_position, held_at),
			"tc7 hold_slash freezes the trail clip where it is")
	fx.resume_slash(1.2, 2.0)
	assert_true(player.is_playing() and absf(player.current_animation_position - 1.2) < 0.01 and is_equal_approx(player.get_playing_speed(), 2.0),
			"tc7 resume_slash carries the clip on from the given time at the given speed")
	_free_rig(rig)
	await get_tree().process_frame


func test_detach_slash() -> void:
	var rig := _make_rig(2.0)
	var fx := rig.fx as CentipedeFx
	var player := fx.get_node("VfxPlayer") as AnimationPlayer
	var first := fx.get_node("SlashCombo/VFX_SlashCombo_01") as MeshInstance3D
	assert_true(fx.detach_slash() == null, "tc13 detach_slash with no trail showing creates no ghost")
	fx.play_slash(&"combo_vfx", 1.0)
	player.advance(0.5)
	var at := player.current_animation_position
	var before := first.global_transform
	var shatter_before := _uniform(first, &"shatter")
	var ghost := fx.detach_slash()
	assert_true(ghost != null and ghost.get_parent() == get_tree().current_scene, "tc13 detach_slash leaves a ghost in the current scene")
	if ghost == null:
		_free_rig(rig)
		await get_tree().process_frame
		return
	var copy := ghost.get_node("VFX_SlashCombo_01") as MeshInstance3D
	assert_true(copy.global_transform.is_equal_approx(before), "tc13 the ghost trail keeps the position and scale of the trail it took over")
	assert_true(not first.visible and not player.is_playing(), "tc13 the trail on the model is hidden and the clip is held")
	(rig.holder as Node3D).global_position += Vector3(30.0, 0.0, 0.0)
	assert_true(copy.global_transform.is_equal_approx(before), "tc13 the ghost stays put when the boss moves away")
	var ghost_player := ghost.get_child(ghost.get_child_count() - 1) as AnimationPlayer
	assert_true(ghost_player.is_playing() and absf(ghost_player.current_animation_position - at) < 0.01, "tc13 the ghost plays on from the time of the detach")
	ghost_player.advance(0.2)
	assert_true(_uniform(copy, &"shatter") > shatter_before, "tc13 the ghost trail keeps shattering over time")
	ghost_player.advance(10.0)
	await get_tree().process_frame
	assert_true(not is_instance_valid(ghost) or ghost.is_queued_for_deletion(), "tc13 the ghost frees itself after its last key")
	fx.play_slash(&"combo_vfx", 1.0)
	assert_true(first.visible, "tc13 play_slash shows the trail on the model again")
	_free_rig(rig)
	await get_tree().process_frame


## Spit particles at model scale 1 and 2: the cloud is twice as big in the world, and the
## authored gravity is kept instead of compounded by repeated calls.
func test_particles_follow_scale() -> void:
	var rigs: Array[Dictionary] = []
	var cores: Array[CPUParticles3D] = []
	var scales: Array[float] = [1.0, 2.0]
	for i in 2:
		var rig := _make_rig(scales[i])
		(rig.holder as Node3D).position = Vector3(20.0 * i, 0.0, 0.0)
		var fx := rig.fx as CentipedeFx
		fx.apply_scale(scales[i])
		fx.apply_scale(scales[i])
		var core := fx.get_node("Head/SpitEmitter/Core") as CPUParticles3D
		core.use_fixed_seed = true
		core.seed = 7
		core.emitting = true
		rigs.append(rig)
		cores.append(core)
	await get_tree().create_timer(0.5).timeout
	var extent: Array[float] = []
	for i in 2:
		var size := cores[i].capture_aabb().size
		# Along the spit axis (local z); the sideways box carries a fixed margin from the quad size.
		extent.append(size.z * scales[i])
	var ratio := extent[1] / maxf(extent[0], 0.0001)
	if extent[0] > 0.0:
		assert_true(absf(ratio - 2.0) < 0.3, "tc7 the spit cloud is twice as big in the world at scale 2 (ratio %.2f, %.2f m)" % [ratio, extent[0]])
	else:
		# The headless renderer reports an empty particle box, so only the physics values are checked here.
		print("  [SKIP] tc7 cloud size needs a renderer (headless gives an empty box)")
	var authored: Vector3 = cores[1].get_meta(&"authored_gravity")
	assert_true(cores[1].gravity.is_equal_approx(authored * 2.0), "tc7 gravity is twice the authored value at scale 2")
	assert_true(authored.is_equal_approx(cores[0].gravity), "tc7 calling apply_scale twice does not compound")
	(rigs[1].fx as CentipedeFx).apply_scale(1.0)
	assert_true(cores[1].gravity.is_equal_approx(authored), "tc7 apply_scale(1) restores the authored gravity")
	for rig in rigs:
		_free_rig(rig)
	await get_tree().process_frame


func test_spit_speed_scale() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	var parts: Array[CPUParticles3D] = []
	for nm in ["Core", "Drops", "Smoke"]:
		parts.append(fx.get_node("Head/SpitEmitter/" + nm) as CPUParticles3D)
	var authored: Array[Vector2] = []
	for p in parts:
		authored.append(Vector2(p.initial_velocity_min, p.initial_velocity_max))
	fx.set_spit_speed_scale(0.6)
	fx.set_spit_speed_scale(0.6)
	var scaled := true
	for i in parts.size():
		scaled = scaled and is_equal_approx(parts[i].initial_velocity_min, authored[i].x * 0.6) \
				and is_equal_approx(parts[i].initial_velocity_max, authored[i].y * 0.6)
	assert_true(scaled, "tc11 set_spit_speed_scale(0.6) gives min and max speed of all three spit particles 0.6 of the authored value, also when called twice")
	fx.apply_scale(3.0)
	var kept := true
	for i in parts.size():
		kept = kept and is_equal_approx(parts[i].initial_velocity_min, authored[i].x * 0.6) \
				and is_equal_approx(parts[i].initial_velocity_max, authored[i].y * 0.6)
	assert_true(kept, "tc11 apply_scale afterwards leaves the speeds alone")
	fx.set_spit_speed_scale(1.0)
	assert_true(is_equal_approx(parts[0].initial_velocity_max, authored[0].y), "tc11 scale 1 restores the authored speed")
	_free_rig(rig)
	await get_tree().process_frame


func test_pool_mesh_disc() -> void:
	var pool := PoisonPoolMesh.new()
	pool.disc = true
	pool.length = 3.0
	var mesh := pool.build_mesh()
	var arrays := mesh.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var uvs := arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var inside := true
	var rim := false
	var centre := false
	var flat_v := true
	for i in verts.size():
		var r := Vector2(verts[i].x, verts[i].z).length()
		inside = inside and r <= 3.0 + 1e-4
		rim = rim or absf(r - 3.0) < 1e-4
		centre = centre or r < 1e-4
		flat_v = flat_v and is_equal_approx(uvs[i].y, 0.5)
		flat_v = flat_v and absf(uvs[i].x - (0.5 + 0.5 * r / 3.0)) < 1e-4
	assert_true(inside and rim and centre, "tc12 the disc mesh stays within radius length, reaches it and has a centre vertex")
	assert_true(flat_v, "tc12 disc UV.y is 0.5 and UV.x grows with the radius")
	pool.free()
	await get_tree().process_frame


func _attached_bone(holder: Node) -> String:
	return ((holder.get_parent()) as BoneAttachment3D).bone_name


func test_fx_manager_reads_anchors() -> void:
	var boss := FakeCentipede.new()
	boss.add_to_group(&"boss")
	boss.add_child(MODEL_SCENE.instantiate())
	add_child(boss)
	var mgr := BossFxManager.new()
	add_child(mgr)
	EventBus.boss_spawned.emit()
	var rig := mgr.get_rig()
	assert_true(not rig.is_empty(), "tc8 the manager builds a rig on a boss with its own anchors")
	assert_true(_attached_bone((rig.core as Node3D).get_parent()) == "Torso_Upper", "tc8 the core rides the bone the boss named")
	var vent_bones: Array[String] = []
	for vent: CPUParticles3D in rig.vents:
		vent_bones.append(_attached_bone(vent.get_parent()))
	assert_true(vent_bones == ["Shoulder.L", "Shoulder.R"], "tc8 the vents ride the shoulder bones the boss named (%s)" % [vent_bones])
	mgr.free()
	boss.free()
	await get_tree().process_frame


func test_fx_manager_keeps_bulwark() -> void:
	var boss := Node3D.new()
	boss.add_to_group(&"boss")
	boss.add_child(BULWARK_MODEL.instantiate())
	add_child(boss)
	var mgr := BossFxManager.new()
	add_child(mgr)
	EventBus.boss_spawned.emit()
	var rig := mgr.get_rig()
	assert_true(_attached_bone((rig.core as Node3D).get_parent()) == "chest", "tc9 a boss without anchors still gets the core on the chest")
	var vent_bones: Array[String] = []
	for vent: CPUParticles3D in rig.vents:
		vent_bones.append(_attached_bone(vent.get_parent()))
	assert_true(vent_bones == ["upperarm.l", "upperarm.r"], "tc9 and the vents on the upper arms (%s)" % [vent_bones])
	EventBus.boss_phase_changed.emit(&"EXPOSED")
	assert_true(mgr.is_core_lit() and mgr.get_core_light() > 0.0, "tc9 the Bulwark core and its light still light up when exposed")
	mgr.free()
	boss.free()
	await get_tree().process_frame


func test_fx_manager_hides_core() -> void:
	var boss := FakeCorelessBoss.new()
	boss.add_to_group(&"boss")
	boss.add_child(MODEL_SCENE.instantiate())
	add_child(boss)
	var mgr := BossFxManager.new()
	add_child(mgr)
	var alerts: Array[StringName] = []
	var on_alert := func(_tier: int, key: StringName, _args: Dictionary) -> void: alerts.append(key)
	EventBus.alert_requested.connect(on_alert)
	EventBus.boss_spawned.emit()
	var rig := mgr.get_rig()
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	assert_true(not mgr.is_core_lit(), "tc10 a boss with show_core false gets no visible core on the armour break")
	assert_true(mgr.get_core_light() == 0.0, "tc10 and no core light")
	assert_true((rig.plates as CPUParticles3D).emitting and (rig.break_steam as CPUParticles3D).emitting, "tc10 the plates and break steam still burst")
	assert_true(alerts.has(&"alert.boss_core_exposed"), "tc10 the exposed alert still fires")
	EventBus.boss_enraged.emit()
	var vents_on: bool = not rig.vents.is_empty()
	for vent: CPUParticles3D in rig.vents:
		vents_on = vents_on and vent.emitting
	assert_true(vents_on, "tc10 the vents still start on enrage")
	assert_true(not mgr.is_core_lit(), "tc10 and the core stays dark once enraged")
	EventBus.alert_requested.disconnect(on_alert)
	mgr.free()
	boss.free()
	await get_tree().process_frame


# --- crystal core ---

const CORE_SCENE: PackedScene = preload("res://art/vfx/centipede_core.tscn")


## Boss stand-in that asks for the crystal core on the front of the chest, like the real centipede.
class FakeCoreBoss extends FakeCentipede:
	var core_scene: PackedScene

	func get_fx_anchors() -> Dictionary:
		var anchors := super()
		anchors["core_bone"] = &"Torso_Upper"
		anchors["core_offset"] = Vector3(0.0, 0.10, 0.1063)
		anchors["core_scene"] = core_scene
		return anchors


## Same, but the boss asks for no core.
class FakeCoreBossNoShow extends FakeCoreBoss:
	func get_fx_anchors() -> Dictionary:
		var anchors := super()
		anchors["show_core"] = false
		return anchors


## A boss with the crystal core and a manager that has built its rig. Returns {boss, mgr, core}.
func _make_core_boss(boss_scale: float = 1.0, boss: FakeCoreBoss = null) -> Dictionary:
	if boss == null:
		boss = FakeCoreBoss.new()
	boss.core_scene = CORE_SCENE
	boss.scale = Vector3.ONE * boss_scale
	boss.add_to_group(&"boss")
	boss.add_child(MODEL_SCENE.instantiate())
	add_child(boss)
	var mgr := BossFxManager.new()
	add_child(mgr)
	EventBus.boss_spawned.emit()
	EventBus.boss_phase_changed.emit(&"ARMORED")
	return {"boss": boss, "mgr": mgr, "core": mgr.get_rig().get("custom_core")}


func _free_core_boss(setup: Dictionary) -> void:
	(setup.mgr as Node).free()
	(setup.boss as Node).free()


## Game time passes: the pulse reads TimeManager, the push reads the delta.
func _run_game_time(setup: Dictionary, seconds: float, step: float = 0.02) -> Array[float]:
	var out: Array[float] = []
	var t := 0.0
	while t < seconds:
		TimeManager.game_time += step
		(setup.core as CentipedeCore)._process(step)
		(setup.mgr as BossFxManager)._process(step)
		out.append((setup.mgr as BossFxManager).get_core_energy())
		t += step
	return out


func _core_pulses_per_second(values: Array[float], step: float) -> float:
	var lows := 0
	for i in range(1, values.size() - 1):
		if values[i] < values[i - 1] and values[i] <= values[i + 1]:
			lows += 1
	return lows / (values.size() * step)


func _core_material(core: CentipedeCore) -> ShaderMaterial:
	return (core.get_node("Crystal").get_child(0) as MeshInstance3D).material_override as ShaderMaterial


func test_core_scene_replaces_sphere() -> void:
	var setup := _make_core_boss()
	var rig: Dictionary = (setup.mgr as BossFxManager).get_rig()
	var core := setup.core as CentipedeCore
	assert_true(core != null and core == rig.core, "tc14 the manager instances the crystal core when the boss names a core scene")
	assert_true(core != null and _attached_bone(core.get_parent()) == "Torso_Upper", "tc14 the core rides the Torso_Upper bone")
	assert_true(rig.core_material == null and not (rig.core is MeshInstance3D), "tc14 no sphere core is built")
	_free_core_boss(setup)
	await get_tree().process_frame


func test_core_armored_state() -> void:
	var setup := _make_core_boss()
	var mgr := setup.mgr as BossFxManager
	var core := setup.core as CentipedeCore
	assert_true(core.visible, "tc15 armored: the core is visible from phase 1")
	assert_true(not mgr.is_core_lit() and mgr.get_core_energy() == 0.0 and mgr.get_core_light() == 0.0, "tc15 armored: not lit, no glow energy, no light")
	assert_true(not core.is_exposed() and is_equal_approx((core.get_node("Crystal") as Node3D).position.z, core.sunk_z), "tc15 armored: the crystal sits at its sunk z")
	assert_true(_core_material(core) != load("res://art/materials/boss_centipede_core.tres"), "tc15 the core runs on its own copy of the material")
	_free_core_boss(setup)
	await get_tree().process_frame


func test_core_exposed_state() -> void:
	var setup := _make_core_boss()
	var mgr := setup.mgr as BossFxManager
	var core := setup.core as CentipedeCore
	var crystal := core.get_node("Crystal") as Node3D
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	assert_true(mgr.is_core_lit(), "tc16 TRANSITION lights the core")
	var neon: Color = _core_material(core).get_shader_parameter(&"neon_color")
	var light := mgr.get_rig().light as OmniLight3D
	assert_true(light.light_color.is_equal_approx(neon) and core.get_glow_color().is_equal_approx(neon), "tc16 the light is the material's neon colour")
	_run_game_time(setup, 1.0)
	assert_true(absf(crystal.position.z - (core.sunk_z + core.push_distance)) < 0.00001, "tc16 the crystal slid forward by the push distance (%.4f)" % (crystal.position.z - core.sunk_z))
	assert_true(core.crystal_front_z() <= core.frame_front + 0.00001, "tc16 after the push the front stays within the frame (%.4f)" % core.crystal_front_z())
	EventBus.boss_phase_changed.emit(&"EXPOSED")
	assert_true(mgr.is_core_lit() and core.is_exposed(), "tc16 EXPOSED keeps it lit and pushed out")
	_free_core_boss(setup)
	await get_tree().process_frame


func test_core_front_limit() -> void:
	var setup := _make_core_boss()
	var core := setup.core as CentipedeCore
	var worst := core.crystal_front_z()
	assert_true(worst <= core.frame_front + 0.00001, "tc17 sunk: the crystal front stays behind the frame (%.4f <= %.4f)" % [worst, core.frame_front])
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	_run_game_time(setup, 0.2)
	worst = maxf(worst, core.crystal_front_z())
	_run_game_time(setup, 5.0)
	worst = maxf(worst, core.crystal_front_z())
	assert_true(worst <= core.frame_front + 0.00001, "tc17 exposed: the front never passes the frame (%.4f <= %.4f)" % [worst, core.frame_front])
	core.frame_front = core.sunk_z + 0.05
	core.show_sunk()
	core.show_exposed()
	_run_game_time(setup, 1.0)
	assert_true(core.crystal_front_z() <= core.frame_front + 0.00001, "tc17 a tighter frame clamps the push")
	_free_core_boss(setup)
	await get_tree().process_frame


func test_core_enrage() -> void:
	var setup := _make_core_boss()
	var mgr := setup.mgr as BossFxManager
	var core := setup.core as CentipedeCore
	EventBus.boss_phase_changed.emit(&"EXPOSED")
	var exposed_peak: float = _run_game_time(setup, 2.0).max()
	EventBus.boss_enraged.emit()
	var red: Color = _core_material(core).get_shader_parameter(&"enraged_color")
	assert_true(core.get_glow_color().is_equal_approx(red) and (mgr.get_rig().light as OmniLight3D).light_color.is_equal_approx(red), "tc18 enrage turns the glow red")
	assert_true(_run_game_time(setup, 2.0).max() > exposed_peak, "tc18 enrage glows brighter than exposed")
	_free_core_boss(setup)
	var armored := _make_core_boss()
	var armored_core := armored.core as CentipedeCore
	EventBus.boss_enraged.emit()
	assert_true((armored.mgr as BossFxManager).is_core_lit() and armored_core.get_glow_color().is_equal_approx(red), "tc18 enraged while armored: lit red")
	_run_game_time(armored, 1.0)
	assert_true(not armored_core.is_exposed() and is_equal_approx((armored_core.get_node("Crystal") as Node3D).position.z, armored_core.sunk_z), "tc18 enraged while armored: still sunk")
	_free_core_boss(armored)
	await get_tree().process_frame


func test_core_pulse() -> void:
	var setup := _make_core_boss()
	var mgr := setup.mgr as BossFxManager
	EventBus.boss_phase_changed.emit(&"EXPOSED")
	var step := 0.02
	var glow := _run_game_time(setup, 4.0, step)
	assert_true(glow.max() - glow.min() > 0.1, "tc19 the core pulses")
	assert_true(_core_pulses_per_second(glow, step) <= 3.0, "tc19 the pulse stays under 3 per second (%.1f)" % _core_pulses_per_second(glow, step))
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	glow = _run_game_time(setup, 1.0, step)
	assert_true(is_equal_approx(glow.max(), glow.min()), "tc19 Reduced flashing holds the glow steady")
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	mgr._process(0.016)
	var held := mgr.get_core_energy()
	mgr._process(0.016)
	mgr._process(0.016)
	assert_true(is_equal_approx(mgr.get_core_energy(), held), "tc19 the pulse holds while game time is stopped")
	_free_core_boss(setup)
	await get_tree().process_frame


func test_core_defeated() -> void:
	var setup := _make_core_boss()
	var mgr := setup.mgr as BossFxManager
	EventBus.boss_phase_changed.emit(&"EXPOSED")
	EventBus.boss_defeated.emit()
	_run_game_time(setup, 0.5)
	assert_true(not mgr.is_core_lit() and mgr.get_core_energy() == 0.0 and mgr.get_core_light() == 0.0, "tc20 boss_defeated turns the glow off")
	var core_mat := ((mgr.get_rig().custom_core as CentipedeCore).get_node(^"Crystal").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override as ShaderMaterial
	assert_true(is_zero_approx(float(core_mat.get_shader_parameter(&"glow"))), "tc20 the crystal's shader emits nothing once the boss is dead")
	_free_core_boss(setup)
	await get_tree().process_frame


func test_core_hidden_without_show_core() -> void:
	var setup := _make_core_boss(1.0, FakeCoreBossNoShow.new())
	var mgr := setup.mgr as BossFxManager
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	var core := setup.core as CentipedeCore
	assert_true(core != null and not core.visible and not mgr.is_core_lit(), "tc21 show_core false hides the custom core and keeps it dark")
	_free_core_boss(setup)
	await get_tree().process_frame


func test_core_data_defaults() -> void:
	var data := CentipedeBossData.new()
	assert_true(data.fx_show_core == true and data.fx_core_bone == &"Torso_Upper", "tc22 the data defaults show the core on Torso_Upper")
	var boss_data := load("res://data/bosses/skeletal_centipede_boss.tres") as CentipedeBossData
	assert_true(boss_data.fx_core_scene == CORE_SCENE, "tc22 the centipede data names the core scene")
	await get_tree().process_frame


func test_core_placement_at_scale_3() -> void:
	var setup := _make_core_boss(3.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var boss := setup.boss as Node3D
	var core := setup.core as CentipedeCore
	var skeleton := boss.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var lower := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"Torso_Upper")).origin
	var upper := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"Neck")).origin
	var pos := core.global_position
	assert_true(pos.y > lower.y and pos.y < upper.y, "tc23 the core sits between the Torso_Upper and Neck heights (%.2f in %.2f..%.2f)" % [pos.y, lower.y, upper.y])
	assert_true(pos.z > lower.z, "tc23 the core is in front of the Torso_Upper bone (%.2f > %.2f)" % [pos.z, lower.z])
	_free_core_boss(setup)
	await get_tree().process_frame


func test_core_follows_bone_in_attack() -> void:
	var setup := _make_core_boss(3.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var boss := setup.boss as Node3D
	var core := setup.core as CentipedeCore
	var skeleton := boss.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := boss.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var bone := skeleton.find_bone(&"Torso_Upper")
	# Offset in the bone's own rest frame, the same way the manager places the core.
	var local := skeleton.get_bone_global_pose(bone).basis.inverse() * Vector3(0.0, 0.10, 0.1063)
	player.play(&"light_attack_combo")
	player.pause()
	player.seek(0.0, true)
	await get_tree().process_frame
	await get_tree().process_frame
	var start := core.global_position
	player.seek(1.5, true)
	await get_tree().process_frame
	await get_tree().process_frame
	var expected := skeleton.global_transform * (skeleton.get_bone_global_pose(bone) * local)
	assert_true(core.global_position.distance_to(expected) < 0.001, "tc24 mid-attack the core still sits on the bone-relative point (off by %.5f)" % core.global_position.distance_to(expected))
	assert_true(core.global_position.distance_to(start) > 0.01, "tc24 the core moved with the bone during the attack (%.3f m)" % core.global_position.distance_to(start))
	_free_core_boss(setup)
	await get_tree().process_frame


const REAL_BOSS_SCENE: PackedScene = preload("res://entities/enemy/skeletal_centipede.tscn")
const CORE_OFFSET := Vector3(0.0, 0.10, 0.1063)
## Front of the sternum at the core height (skeleton axes, from the Torso_Upper head), measured on the
## skinned mesh in the idle, rest and walk poses.
const STERNUM_SURFACE := 0.1159


## The real spawn order: the manager exists, the boss enters the tree (its _ready announces the
## armored phase), then the wave manager announces the spawn. Returns {boss, mgr, skeleton}.
func _spawn_real_boss() -> Dictionary:
	var mgr := BossFxManager.new()
	add_child(mgr)
	var boss := REAL_BOSS_SCENE.instantiate() as Node3D
	add_child(boss)
	EventBus.boss_spawned.emit()
	var skeleton := boss.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return {"boss": boss, "mgr": mgr, "skeleton": skeleton}


func _free_real_boss(setup: Dictionary) -> void:
	(setup.mgr as Node).free()
	(setup.boss as Node).free()


func _cores_under(boss: Node) -> int:
	return boss.find_children("*", "CentipedeCore", true, false).size()


func test_real_spawn_order_single_core() -> void:
	var setup := _spawn_real_boss()
	var boss := setup.boss as Node3D
	assert_true(_cores_under(boss) == 1, "tc25 exactly one crystal core after the boss spawns (%d)" % _cores_under(boss))
	EventBus.boss_phase_changed.emit(&"ARMORED")
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	assert_true(_cores_under(boss) == 1, "tc25 exactly one crystal core after the armor break (%d)" % _cores_under(boss))
	EventBus.boss_phase_changed.emit(&"EXPOSED")
	assert_true(_cores_under(boss) == 1, "tc25 still one core while exposed (%d)" % _cores_under(boss))
	var attachments := (setup.skeleton as Skeleton3D).find_children("BossCoreFx", "", true, false).size()
	var vents := boss.find_children("BossVentFx_*", "", true, false).size()
	assert_true(attachments == 1 and vents == 2, "tc25 one core holder and two vent holders (%d, %d)" % [attachments, vents])
	_free_real_boss(setup)
	await get_tree().process_frame
	# Signals after the boss is freed are ignored.
	var mgr := BossFxManager.new()
	add_child(mgr)
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	EventBus.boss_spawned.emit()
	assert_true(mgr.get_rig().is_empty(), "tc25 no rig is built without a boss")
	mgr.free()
	await get_tree().process_frame


func test_real_spawn_core_placement() -> void:
	var setup := _spawn_real_boss()
	await get_tree().process_frame
	await get_tree().process_frame
	var boss := setup.boss as Node3D
	var skeleton := setup.skeleton as Skeleton3D
	var core := boss.find_children("*", "CentipedeCore", true, false)[0] as CentipedeCore
	var bone := skeleton.find_bone(&"Torso_Upper")
	var local := skeleton.get_bone_global_rest(bone).basis.inverse() * CORE_OFFSET
	var player := boss.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	player.play(&"light_attack_combo")
	player.pause()
	for time in [0.0, 1.5]:
		player.seek(time, true)
		await get_tree().process_frame
		await get_tree().process_frame
		var expected := skeleton.global_transform * (skeleton.get_bone_global_pose(bone) * local)
		assert_true(core.global_position.distance_to(expected) < 0.001, "tc26 the core sits on the bone-relative point at %.1f s (off by %.5f)" % [time, core.global_position.distance_to(expected)])
	player.seek(0.0, true)
	await get_tree().process_frame
	await get_tree().process_frame
	var mesh := core.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var armored_z := _crystal_centre_z(skeleton, bone, mesh)
	var front := armored_z + (mesh.mesh.get_aabb().end.z)
	assert_true(absf(front - (STERNUM_SURFACE + 0.002)) < 0.0012, "tc27 armored: only the front tip shows, %.4f past the sternum (front %.4f)" % [front - STERNUM_SURFACE, front])
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	core._process(1.0)
	await get_tree().process_frame
	var exposed_z := _crystal_centre_z(skeleton, bone, mesh)
	print("  crystal centre z armored %.4f, exposed %.4f, sternum %.4f" % [armored_z, exposed_z, STERNUM_SURFACE])
	assert_true(absf(exposed_z - STERNUM_SURFACE) < 0.0012, "tc27 exposed: the crystal centre is on the sternum surface (z %.4f, wanted %.4f)" % [exposed_z, STERNUM_SURFACE])
	_free_real_boss(setup)
	await get_tree().process_frame


## Crystal centre depth in skeleton axes, from the bone head.
func _crystal_centre_z(skeleton: Skeleton3D, bone: int, mesh: MeshInstance3D) -> float:
	var world_centre := mesh.global_transform * mesh.mesh.get_aabb().get_center()
	var in_bone := skeleton.get_bone_global_pose(bone).affine_inverse() * (skeleton.global_transform.affine_inverse() * world_centre)
	return (skeleton.get_bone_global_rest(bone).basis * in_bone).z


func test_real_spawn_core_size() -> void:
	var setup := _spawn_real_boss()
	await get_tree().process_frame
	var boss := setup.boss as Node3D
	var core := boss.find_children("*", "CentipedeCore", true, false)[0] as CentipedeCore
	var mesh := core.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var local_box := mesh.mesh.get_aabb()
	var world_box := mesh.global_transform * local_box
	var ratio := world_box.size.y / local_box.size.y
	print("  crystal local aabb %s, world aabb size %s" % [local_box.size, world_box.size])
	assert_true(absf(world_box.size.y - 0.196) < 0.01, "tc28 the crystal is about 0.196 m tall in the world (%.3f)" % world_box.size.y)
	assert_true(absf(ratio - 3.0) < 0.05, "tc28 the crystal is three times its model size (%.2f)" % ratio)
	_free_real_boss(setup)
	await get_tree().process_frame


## Two real bosses spawned one after the other, like a wave with two. Returns {mgr, a, b}.
func _spawn_two_bosses() -> Dictionary:
	var mgr := BossFxManager.new()
	add_child(mgr)
	var a := REAL_BOSS_SCENE.instantiate() as Node3D
	add_child(a)
	EventBus.boss_spawned.emit()
	var b := REAL_BOSS_SCENE.instantiate() as Node3D
	b.position = Vector3(6.0, 0.0, 0.0)
	add_child(b)
	EventBus.boss_spawned.emit()
	return {"mgr": mgr, "a": a, "b": b}


func _free_two_bosses(setup: Dictionary) -> void:
	(setup.mgr as Node).free()
	for key in ["a", "b"]:
		if is_instance_valid(setup[key]):
			(setup[key] as Node).free()


func test_two_bosses_each_have_a_core() -> void:
	var setup := _spawn_two_bosses()
	var mgr := setup.mgr as BossFxManager
	var a := setup.a as Node3D
	var b := setup.b as Node3D
	assert_true(_cores_under(a) == 1 and _cores_under(b) == 1, "tc29 each boss has exactly one core (%d, %d)" % [_cores_under(a), _cores_under(b)])
	var rig_a := mgr.get_rig_for(a)
	var rig_b := mgr.get_rig_for(b)
	assert_true(not rig_a.is_empty() and not rig_b.is_empty() and rig_a.core != rig_b.core, "tc29 each boss has its own rig")
	assert_true(mgr.get_rig() == rig_a, "tc29 get_rig answers for the first boss")
	assert_true(not mgr.is_core_lit_for(a) and not mgr.is_core_lit_for(b), "tc29 both cores start dark")
	_free_two_bosses(setup)
	await get_tree().process_frame


func test_two_bosses_armor_break_is_per_boss() -> void:
	var setup := _spawn_two_bosses()
	var mgr := setup.mgr as BossFxManager
	var a := setup.a as Node3D
	var b := setup.b as Node3D
	var alerts: Array[StringName] = []
	var on_alert := func(_tier: int, key: StringName, _args: Dictionary) -> void: alerts.append(key)
	EventBus.alert_requested.connect(on_alert)
	a.call(&"_start_armor_break_transition")
	var core_a := mgr.get_rig_for(a).custom_core as CentipedeCore
	var core_b := mgr.get_rig_for(b).custom_core as CentipedeCore
	assert_true(mgr.is_core_lit_for(a) and core_a.is_exposed(), "tc30 the boss that broke has its core lit and exposed")
	assert_true(not mgr.is_core_lit_for(b) and not core_b.is_exposed(), "tc30 the other boss keeps its core dark and sunk")
	assert_true(alerts.count(&"alert.boss_core_exposed") == 1, "tc30 the armor-break alert played once (%d)" % alerts.count(&"alert.boss_core_exposed"))
	assert_true((mgr.get_rig_for(a).plates as CPUParticles3D).emitting and not (mgr.get_rig_for(b).plates as CPUParticles3D).emitting, "tc30 only the boss that broke throws plates")
	EventBus.alert_requested.disconnect(on_alert)
	_free_two_bosses(setup)
	await get_tree().process_frame


func test_two_bosses_enrage_lights_both() -> void:
	var setup := _spawn_two_bosses()
	var mgr := setup.mgr as BossFxManager
	var a := setup.a as Node3D
	var b := setup.b as Node3D
	var shakes: Array[StringName] = []
	var on_shake := func(_intensity: float, source: StringName) -> void: shakes.append(source)
	EventBus.screen_shake_requested.connect(on_shake)
	EventBus.boss_enraged.emit()
	var red: Color = _core_material(mgr.get_rig_for(a).custom_core).get_shader_parameter(&"enraged_color")
	var both_red := true
	for boss in [a, b]:
		var core := mgr.get_rig_for(boss).custom_core as CentipedeCore
		both_red = both_red and mgr.is_core_lit_for(boss) and core.get_glow_color().is_equal_approx(red)
	assert_true(both_red, "tc31 enrage lights both cores red")
	assert_true(shakes.count(&"enrage") == 1, "tc31 the screen shakes once (%d)" % shakes.count(&"enrage"))
	EventBus.screen_shake_requested.disconnect(on_shake)
	_free_two_bosses(setup)
	await get_tree().process_frame


func test_two_bosses_one_defeated() -> void:
	var setup := _spawn_two_bosses()
	var mgr := setup.mgr as BossFxManager
	var a := setup.a as Node3D
	var b := setup.b as Node3D
	var rig_a := mgr.get_rig_for(a)
	var holder_a := rig_a.roots[0] as Node
	b.call(&"_start_armor_break_transition")
	a.queue_free()
	EventBus.boss_defeated.emit()
	assert_true(is_instance_valid(holder_a) and not holder_a.is_inside_tree(), "tc32 the rig of the freed boss is off the skeleton at once")
	assert_true(mgr.get_rig_for(a).is_empty(), "tc32 the manager keeps no rig for it")
	assert_true(_cores_under(b) == 1 and not mgr.get_rig_for(b).is_empty(), "tc32 the other boss keeps its core and rig")
	assert_true(mgr.is_core_lit_for(b), "tc32 the other boss's core stays lit")
	await get_tree().process_frame
	assert_true(not is_instance_valid(holder_a), "tc32 the rig of the freed boss is freed by the end of the frame")
	assert_true(mgr.get_rig().core == mgr.get_rig_for(b).core, "tc32 get_rig now answers for the remaining boss")
	_free_two_bosses(setup)
	await get_tree().process_frame


func test_rig_dropped_when_boss_leaves() -> void:
	var setup := _spawn_two_bosses()
	var mgr := setup.mgr as BossFxManager
	var a := setup.a as Node3D
	mgr.set_process(false)
	var holder_a := mgr.get_rig_for(a).roots[0] as Node
	a.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	# No query and no _process ran: the boss leaving the tree dropped its rig on its own.
	assert_true(mgr._rigs.size() == 1 and not is_instance_valid(holder_a), "tc32b the rig of a boss that leaves is dropped without polling")
	_free_two_bosses(setup)
	await get_tree().process_frame


func test_two_bosses_real_death_stays_dark() -> void:
	var setup := _spawn_two_bosses()
	var mgr := setup.mgr as BossFxManager
	var a := setup.a as Node3D
	var b := setup.b as Node3D
	for boss in [a, b]:
		boss.call(&"_start_armor_break_transition")
		boss.call(&"_on_transition_finished")
	assert_true(mgr.is_core_lit_for(a) and mgr.is_core_lit_for(b), "tc33 both bosses exposed: both cores lit")
	var health := a.get(&"health") as HealthComponent
	health.take_damage(health.hp)
	var rig_a := mgr.get_rig_for(a)
	var vents_off := true
	for vent: CPUParticles3D in rig_a.vents:
		vents_off = vents_off and not vent.emitting
	assert_true(a.get(&"is_dead") == true and is_instance_valid(a) and a.is_inside_tree(), "tc33 the dead boss's body is still in the tree")
	assert_true(not mgr.is_core_lit_for(a) and vents_off, "tc33 the dead boss's core is dark and its vents are off")
	assert_true(mgr.is_core_lit_for(b), "tc33 the other boss stays lit")
	b.set(&"current_phase", Enums.BossPhase.TRANSITION)
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	EventBus.boss_spawned.emit()
	EventBus.boss_enraged.emit()
	for vent: CPUParticles3D in rig_a.vents:
		vents_off = vents_off and not vent.emitting
	mgr._process(0.016)
	assert_true(not mgr.is_core_lit_for(a) and vents_off and mgr.get_rig_for(a).get("defeated", false) == true, "tc33 phase, spawn and enrage signals do not relight the dead boss")
	assert_true(mgr.is_core_lit_for(b), "tc33 the other boss is still lit after those signals")
	a.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(mgr.get_rig_for(a).is_empty() if is_instance_valid(a) else true, "tc33 the freed boss's rig is gone")
	assert_true(not mgr.get_rig_for(b).is_empty() and _cores_under(b) == 1 and mgr.is_core_lit_for(b), "tc33 the other boss keeps its rig and lit core")
	_free_two_bosses(setup)
	await get_tree().process_frame


## Glow of every pass of a blade's material (the ink shell and its white next_pass shell).
func _blade_pass_glows(fx: Node) -> Array[float]:
	var glows: Array[float] = []
	for name in ["ScytheR/BladeGlowR/VFX_BladeR", "ScytheL/BladeGlowL/VFX_BladeL"]:
		var material := (fx.get_node(name) as MeshInstance3D).material_override as ShaderMaterial
		while material != null:
			var value: Variant = material.get_shader_parameter(&"glow")
			glows.append(1.0 if value == null else float(value))
			material = material.next_pass as ShaderMaterial
	return glows


func test_blade_white_shell_rests_dark() -> void:
	var rig := _make_rig()
	await get_tree().process_frame
	var glows := _blade_pass_glows(rig.fx)
	assert_true(glows.size() == 4 and glows.all(func(g: float) -> bool: return is_zero_approx(g)),
			"blade_white_shell_rests_dark: ink and white shells of both blades at 0 (%s)" % [glows])
	_free_rig(rig)


func test_blade_white_shell_follows_glow() -> void:
	var rig := _make_rig()
	var fx := rig.fx as CentipedeFx
	fx.play_slash(&"combo_vfx")
	var player := fx.get_node("VfxPlayer") as AnimationPlayer
	var peak := 0.0
	var paired := true
	for i in 160:
		await get_tree().process_frame
		var glows := _blade_pass_glows(fx)
		# Right blade: ink pass then white pass.
		paired = paired and is_equal_approx(glows[0], glows[1]) and is_equal_approx(glows[2], glows[3])
		peak = maxf(peak, glows[0])
		if not player.is_playing():
			break
	assert_true(peak > 0.1 and paired, "blade_white_shell_follows_glow: the white shell glows with the ink shell (peak %.2f)" % peak)
	_free_rig(rig)
