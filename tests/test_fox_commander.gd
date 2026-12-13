extends Node3D
## Fox commander model: swaps it into commander.tscn at runtime (the way TV1 will wire it),
## checks it, then lets you drive it. commander.tscn itself still uses the knight. Not shipped.
## F6: WASD moves, attack runs the 7-hit combo, dodge rolls, the camera follows.
## Headless, it prints the checks and quits.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const FOX := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const KNIGHT := preload("res://contents/assets/characters/commander/commander_model.tscn")

## Every clip commander.gd plays (ANIM_* and COMBO_ANIM_CLIPS).
const CLIPS := [&"general/Idle_A", &"move/Running_A", &"general/Hit_A", &"general/Death_A",
	&"advance/Dodge_Forward", &"advance/Dodge_Backward", &"simulation/Cheering",
	&"melee/Melee_1H_Attack_Chop", &"melee/Melee_1H_Attack_Slice_Diagonal", &"melee/Melee_Combo_Finisher",
	&"melee/Melee_2H_Attack_Spinning"]

var _pass := 0
var _fail := 0
var _commander: Node3D
var _cam: Camera3D


func _ready() -> void:
	_make_world()
	_commander = COMMANDER.instantiate()
	_swap_in_fox(_commander)
	add_child(_commander)
	var knight: Node3D = KNIGHT.instantiate()
	knight.position = Vector3(2.5, 0, 0)
	add_child(knight)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if DisplayServer.get_name() == "headless":
		await _run_checks(knight)
		_commander.queue_free()
		for frame in 4:
			await get_tree().process_frame
		get_tree().quit(1 if _fail > 0 else 0)


func _run_checks(knight: Node3D) -> void:
	var ap: AnimationPlayer = _commander._anim_player
	_check("commander uses FoxAnimationPlayer", ap != null and ap.name == &"FoxAnimationPlayer")
	for clip in CLIPS:
		_check("has %s" % clip, ap != null and ap.has_animation(clip))
	_check("idle and run loop", ap.get_animation(&"general/Idle_A").loop_mode != Animation.LOOP_NONE
		and ap.get_animation(&"move/Running_A").loop_mode != Animation.LOOP_NONE)
	_check("commander starts in idle", ap.current_animation == &"general/Idle_A")

	var fb := _bounds(_commander.get_node("AimPivot/Model/CommanderModel"), "FoxSword")
	var kb := _bounds(knight, "sword")
	print("[fox] body size %s / knight %s" % [fb.size.snapped(Vector3.ONE * 0.01), kb.size.snapped(Vector3.ONE * 0.01)])
	_check("fox is about as tall as the knight", absf(fb.size.y - kb.size.y) < 0.15)
	_check("fox stands on the ground", absf(fb.position.y) < 0.05)

	var sword := _commander.find_child("FoxSword", true, false) as MeshInstance3D
	_check("sword uses the knight's sword material", sword != null and sword.material_override != null)
	# Facing: the sword sticks out in front at rest, like the knight's, so +Z is the front.
	var model := FOX.instantiate() as Node3D
	add_child(model)
	(model.get_node("%FoxAnimationPlayer") as AnimationPlayer).stop()
	(model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).reset_bone_poses()
	await get_tree().process_frame
	var s := model.find_child("FoxSword", true, false) as MeshInstance3D
	var tip := (s.global_transform * s.get_aabb()).end.z
	_check("fox faces +Z like the knight (sword tip z %.2f)" % tip, tip > 1.0)
	model.free()

	# Slash trails: reduced flashing hides all four through the shader's opacity, then they come back.
	# The saved settings on this machine may already have it on, so each check sets it first.
	var reduce_before: bool = GameState.get_setting(&"reduce_flash", false) == true
	var trails := _commander.find_child("FoxSlashTrails", true, false)
	var ribbons: Array[Node] = trails.find_children("*", "GeometryInstance3D", true, false) if trails != null else []
	_check("model has the 4 slash trails", ribbons.size() == 4)
	_check("slash trail shader declares no instance uniforms (Web build)",
		not FileAccess.get_file_as_string("res://art/shaders/fox_slash_trail.gdshader").contains("instance uniform"))
	var lives: Array = []
	for ribbon in ribbons:
		lives.append(float(ShaderParams.get_param(ribbon as GeometryInstance3D, &"life")))
	_check("trails keep their own life on separate materials %s" % [lives],
		ribbons.size() == 4 and is_equal_approx(float(lives[0]), 4.0) and is_equal_approx(float(lives[3]), 5.0)
		and (ribbons[0] as GeometryInstance3D).material_override != (ribbons[3] as GeometryInstance3D).material_override)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	_check("reduced flashing hides every trail", _trail_opacities(ribbons) == [0.0, 0.0, 0.0, 0.0])
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	_check("trails come back when reduced flashing is turned off", _trail_opacities(ribbons) == [1.0, 1.0, 1.0, 1.0])
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	var hidden_model := FOX.instantiate() as Node3D
	add_child(hidden_model)
	var hidden_ribbons := hidden_model.find_child("FoxSlashTrails", true, false).find_children("*", "GeometryInstance3D", true, false)
	_check("a model spawned with reduced flashing on starts hidden", _trail_opacities(hidden_ribbons) == [0.0, 0.0, 0.0, 0.0])
	hidden_model.free()
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	var shown_model := FOX.instantiate() as Node3D
	add_child(shown_model)
	var shown_ribbons := shown_model.find_child("FoxSlashTrails", true, false).find_children("*", "GeometryInstance3D", true, false)
	_check("a model spawned with reduced flashing off shows its trails", _trail_opacities(shown_ribbons) == [1.0, 1.0, 1.0, 1.0])
	shown_model.free()
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", reduce_before)

	# A mark stays full through the swing, then fades out smoothly over trail_duration once the blade has
	# passed its end; the next hit's clip hiding it lets the fade run on instead of cutting it.
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	var ribbon := ribbons[0] as GeometryInstance3D
	var ribbon_material := ribbon.material_override as ShaderMaterial
	var end_frame := float(ribbon_material.get_shader_parameter(&"frame_to"))
	ribbon.visible = true
	ribbon_material.set_shader_parameter(&"trail_time", end_frame - 1.0)
	trails._process(0.1)
	_check("mid swing the mark is full", is_equal_approx(float(ShaderParams.get_param(ribbon, &"linger")), 1.0) and ribbon.visible)
	var cut_at := ribbon.global_position
	(trails as Node3D).position += Vector3(3.0, 0.0, 0.0)
	(trails as Node3D).rotate_y(1.0)
	_check("a mark being cut stays in the world while the fox moves and turns",
		ribbon.global_position.is_equal_approx(cut_at) and ribbon.top_level)
	ribbon_material.set_shader_parameter(&"trail_time", end_frame + 0.5)
	trails._process(0.016)
	trails._process(trails.trail_duration * 0.5)
	var half := float(ShaderParams.get_param(ribbon, &"linger"))
	_check("halfway through its %.1f s fade the mark is half gone (%.2f)" % [trails.trail_duration, half], ribbon.visible and half > 0.3 and half < 0.7)
	ribbon.visible = false
	trails._process(0.016)
	_check("the next hit's clip hiding it lets the fade run on", ribbon.visible and float(ShaderParams.get_param(ribbon, &"linger")) > 0.0)
	trails._process(trails.trail_duration * 0.6)
	_check("the mark is gone once faded", not ribbon.visible and is_zero_approx(float(ShaderParams.get_param(ribbon, &"linger"))))
	_check("and is back on the fox for its next swing", not ribbon.top_level and ribbon.transform.is_equal_approx(Transform3D.IDENTITY))
	# A skill cutting into a plain swing hides the trails, but the mark already on screen is handed to
	# a copy that stays where it was cut and fades out over trail_duration instead of vanishing.
	ribbon.visible = true
	ribbon_material.set_shader_parameter(&"trail_time", end_frame - 1.0)
	trails._process(0.1)
	var left_at := ribbon.global_transform
	trails.set_skill_hidden(true)
	var leftover := trails.find_child(String(ribbon.name) + "_Leftover", false, false) as GeometryInstance3D
	_check("a skill cutting in leaves the mark on screen as a copy", trails.leftover_count() == 1 and leftover != null and leftover.visible)
	_check("the copy stays where the mark was and the original is hidden",
		leftover != null and leftover.global_transform.is_equal_approx(left_at) and not ribbon.visible)
	_check("the copy keeps its colour while the skill hides the trails",
		leftover != null and is_equal_approx(float((leftover.material_override as ShaderMaterial).get_shader_parameter(&"opacity")), 1.0))
	trails._process(trails.trail_duration * 0.5)
	var copy_half := float((leftover.material_override as ShaderMaterial).get_shader_parameter(&"linger")) if leftover != null else -1.0
	_check("the copy fades out on its own while the skill runs (%.2f)" % copy_half, copy_half > 0.3 and copy_half < 0.7)
	trails._process(trails.trail_duration * 0.6)
	_check("the copy is gone once faded", trails.leftover_count() == 0)
	trails.set_skill_hidden(false)
	(trails as Node3D).rotate_y(-1.0)
	(trails as Node3D).position -= Vector3(3.0, 0.0, 0.0)
	# The marks lie flat on the sword's hit area: arcs on the edge of the reach across each hit's arc.
	var chop := trails.get_node("VFX_SlashTrail_M1_Chop") as MeshInstance3D
	var slice := trails.get_node("VFX_SlashTrail_M2_Slice") as MeshInstance3D
	var finisher := trails.get_node("VFX_SlashTrail_M3_Finisher") as MeshInstance3D
	var spin := trails.get_node("VFX_SlashTrail_M3_Spin") as MeshInstance3D
	var reach: float = _commander.get_stat(&"sword_range", 2.2)
	for mark: MeshInstance3D in [chop, slice, finisher, spin]:
		var line := _tip_line(mark)
		var flat := true
		for p in line:
			flat = flat and is_equal_approx(p.y, line[0].y)
		_check("%s lies flat (at %.2f m)" % [mark.name, line[0].y], flat and line.size() > 20)
	# The finisher's mark lies on the third hit's longer reach.
	for pair in [[chop, _commander.stats.sword_arc_deg, reach], [slice, _commander.stats.sword_arc_deg, reach],
			[finisher, _commander.COMBO_HIT3_ARC_DEG, _commander._hit_range(7)]]:
		var arc_line := _tip_line(pair[0])
		var on_edge := true
		for p in arc_line:
			on_edge = on_edge and absf(Vector2(p.x, p.z).length() - (float(pair[2]) - trails.EDGE_INSET)) < 0.01
		var first := Vector2(arc_line[0].z, arc_line[0].x)
		var last := Vector2(arc_line[arc_line.size() - 1].z, arc_line[arc_line.size() - 1].x)
		var middle := arc_line[arc_line.size() / 2]
		_check("%s runs just inside the %.1f m reach across its %.0f degree arc, centred ahead (%.0f)" % [pair[0].name, pair[2], pair[1], absf(rad_to_deg(first.angle_to(last)))],
			on_edge and is_equal_approx(absf(rad_to_deg(first.angle_to(last))), float(pair[1])) and absf(middle.x) < 0.01 and middle.z > 0.0)
	var chop_line := _tip_line(chop)
	var slice_line := _tip_line(slice)
	_check("the chop and the slice sweep opposite ways", signf(chop_line[0].x) != signf(slice_line[0].x))
	trails.set_hit_shape(reach + 1.0, _commander.stats.sword_arc_deg, _commander.COMBO_HIT3_ARC_DEG)
	var grown := _tip_line(finisher)[0]
	_check("a longer sword reach moves the marks out with it", is_equal_approx(Vector2(grown.x, grown.z).length(), reach + 1.0 - trails.EDGE_INSET))
	trails.set_hit_shape(reach, _commander.stats.sword_arc_deg, _commander.COMBO_HIT3_ARC_DEG)
	var frames_from := float(ShaderParams.get_param(chop, &"frame_from"))
	var frames_to := float(ShaderParams.get_param(chop, &"frame_to"))
	var frost := trails.palettes[&"frost"] as SkillPalette
	EventBus.weapon_equipped.emit(&"frost")
	var painted := ShaderParams.get_param(chop, &"band_color") as Color
	_check("a mark takes the colours of the equipped sword", painted.is_equal_approx(frost.band))
	EventBus.weapon_equipped.emit(&"sword_base")
	_check("and goes back to the base sword's",
		(ShaderParams.get_param(chop, &"band_color") as Color).is_equal_approx((trails.palettes[&"sword_base"] as SkillPalette).band))
	_check("the sweep is timed by the frames the blade passed (%.1f to %.1f)" % [frames_from, frames_to], frames_to > frames_from and frames_from >= 0.0)
	_check("the trail shader keeps the Sword Wave palette",
		FileAccess.get_file_as_string("res://art/shaders/fox_slash_trail.gdshader").contains("core_color")
		and FileAccess.get_file_as_string("res://art/shaders/fox_slash_trail.gdshader").contains("band_color"))
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", reduce_before)

	# First combo hit through commander.gd.
	var hand_slot := sword.get_parent() as Node3D
	var before := hand_slot.global_position
	_commander._try_attack()
	await get_tree().create_timer(0.20).timeout
	_check("attack plays the first combo clip", String(ap.current_animation) == "Combo7_1")
	_check("sword moves with the swing (%.2f m)" % hand_slot.global_position.distance_to(before),
		hand_slot.global_position.distance_to(before) > 0.1)
	# Queue one press near the end of each swing through the gameplay input buffer.
	var queued := 0
	var landed: Array[int] = []
	for frame in 300:
		await get_tree().physics_frame
		if not _commander.is_attacking:
			break
		var hit: int = _commander.current_combo_hit
		if _commander._has_struck and not landed.has(hit):
			landed.append(hit)
			_check("hit %d plays its own clip" % hit, ap.current_animation == "Combo7_%d" % hit)
		if hit < 7 and hit != queued and _commander._attack_timer < 0.065:
			_commander._cmd_input.register_press(&"attack")
			queued = hit
	_check("buffer chains all seven swings", landed == [1,2,3,4,5,6,7])
	_check("finisher resets combo and locks attack", _commander.current_combo_hit == 1 and _commander.attack_lock_left() > 0)
	await get_tree().create_timer(1.0).timeout
	_commander.set_physics_process(false)
	var rig := ap.get_parent().get_node("Fox_Rig/Skeleton3D") as Skeleton3D
	var root_bone := rig.find_bone("root")
	for swing in _commander.COMBO_ANIM_CLIPS:
		ap.play(swing, 0.0)
		ap.seek(ap.current_animation_length * 0.7, true)
		ap.play(_commander.ANIM_RUN, 0.15)
		ap.advance(0.2)
		ap.advance(0.05)
		_check("run clears root transform after %s" % swing,
			rig.get_bone_pose(root_bone).is_equal_approx(rig.get_bone_rest(root_bone)))
	_check_trail_hit_stop(ap)
	_check_contact_reuse()
	_commander._windup_left = 0.25
	_commander._interrupt_attack()
	_check("interrupt clears finisher windup", is_zero_approx(_commander._windup_left))
	print("[fox] done: %d passed, %d failed" % [_pass, _fail])


func _check_contact_reuse() -> void:
	var fx = _commander._contact_fx
	fx._tick_effects(1.0)
	_commander._set_combo_visibility(true)
	fx.spawn_hit(Vector3.ZERO, Vector3.RIGHT)
	_check("reduce flash skips contacts", fx._effects.is_empty())
	_commander._set_combo_visibility(false)
	fx.spawn_hit(Vector3.ZERO, Vector3.RIGHT)
	fx.spawn_hit(Vector3.UP, Vector3.RIGHT)
	var count: int = fx.get_child_count()
	var first: MeshInstance3D = fx._effects[0][0]
	var second: MeshInstance3D = fx._effects[5][0]
	_check("overlapping hits share geometry but fade independently",
		first.mesh == second.mesh and first.material_override != second.material_override)
	fx._tick_effects(1.0)
	fx.spawn_hit(Vector3.UP, Vector3.RIGHT)
	_check("fresh contact reuses the idle pool", fx.get_child_count() == count and fx._effects.size() == 5)
	fx._tick_effects(1.0)


func _check_trail_hit_stop(ap: AnimationPlayer) -> void:
	_check("all seven clips have baked paths", _commander._combo_trail._paths.size() == 7)
	var weather := preload("res://art/weather/weather.tscn").instantiate() as WeatherController
	add_child(weather)
	weather.set_weather(&"sandstorm", true)
	var trail = _commander._combo_trail
	for clip in [&"Combo7_1", &"Combo7_7"]:
		ap.play(clip, 0.0)
		ap.seek(trail._paths[clip].t0 + 0.01, true)
		# A hit freezes the fox on the first frame of the swing.
		ap.speed_scale = 0.0
		trail._process(0.016)
		var effects: Array = trail._effects
		_check("%s creates one ribbon in sandstorm" % clip, effects.size() == 1)
		if not effects.is_empty():
			_check("Body flash excludes ribbon", not HitReactionManager.body_meshes(_commander).has(effects.back()[0]))
		ap.speed_scale = 1.0
		ap.play(_commander.ANIM_RUN, 0.0)
		trail._process(1.0)
		_check("%s ribbon expires after hit stop" % clip, effects.is_empty())
	weather.queue_free()


## Replaces the knight under AimPivot/Model with the fox and points _anim_player at its player.
func _swap_in_fox(commander: Node3D) -> void:
	var slot := commander.get_node("AimPivot/Model")
	var knight := slot.get_node("CommanderModel")
	var index := knight.get_index()
	slot.remove_child(knight)
	knight.free()
	var fox := FOX.instantiate()
	fox.name = "CommanderModel"
	slot.add_child(fox)
	slot.move_child(fox, index)
	commander._anim_player = fox.get_node("%FoxAnimationPlayer")


func _process(_delta: float) -> void:
	if _commander != null and _cam != null:
		_cam.global_position = _commander.global_position + Vector3(0, 9, 8)
		_cam.look_at(_commander.global_position + Vector3.UP)


## The band's points on the tip's path (UV.y 0), in order along the cut.
func _tip_line(mark: MeshInstance3D) -> PackedVector3Array:
	var arrays := mark.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var line := PackedVector3Array()
	for i in verts.size():
		if is_zero_approx(uvs[i].y):
			line.append(verts[i])
	return line


func _trail_opacities(ribbons: Array[Node]) -> Array:
	var out := []
	for r in ribbons:
		out.append(float(ShaderParams.get_param(r as GeometryInstance3D, &"opacity")))
	return out


func _bounds(root: Node, skip: String) -> AABB:
	var box := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if String(n.name).contains(skip) or String(n.name).begins_with("VFX_"):
			continue
		var m := n as MeshInstance3D
		var b := m.global_transform * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _make_world() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.5, 0)
	add_child(body)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 9, 8)
	add_child(_cam)
	_cam.look_at(Vector3.UP)
	_cam.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[fox] OK   ", label)
	else:
		_fail += 1
		print("[fox] FAIL ", label)
