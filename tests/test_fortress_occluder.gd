extends Node
## The fortress wall fades when it covers the commander, and the chase camera passes through it:
## FortressOccluder gives the model dither materials and the occluder group, DitherFade accepts the
## masonry shader, OcclusionManager fades the wall to its own alpha, and CameraRig hands the fortress
## body to the chase orbit as a body to ignore. Press F6 or run headless.

const MODEL := preload("res://contents/assets/fortress/arena_fortress_model.tscn")
const TOON := preload("res://art/shaders/toon.gdshader")
const STONE := preload("res://art/materials/struct_stone.tres")

var passes := 0
var fails := 0


func _ready() -> void:
	_test_conversion()
	await _test_real_model_fades()
	await _test_shadow_zone()
	_test_chase_ignores_fortress()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _mesh(material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = material
	mesh_instance.mesh = box
	return mesh_instance


func _test_conversion() -> void:
	var holder := FortressOccluder.new()
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.2, 0.4, 0.6)
	var a := _mesh(plain)
	var b := _mesh(plain)
	var c := _mesh(STONE)
	holder.add_child(a)
	holder.add_child(b)
	holder.add_child(c)
	add_child(holder)
	assert_true(holder.is_in_group(&"occluder"), "the model joins the occluder group")
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1, 0.4, 0.1)
	var ember := _mesh(glow)
	holder.add_child(ember)
	holder._prepare(ember)
	var lit := ember.get_active_material(0) as ShaderMaterial
	assert_true(lit != null and lit.shader.resource_path.ends_with("unshaded_dither.gdshader")
		and lit.get_shader_parameter(&"albedo_color") == Color(1, 0.4, 0.1), "an unshaded glow stays unshaded and keeps its colour")
	assert_true(DitherFade.can_fade(lit), "the unshaded dither version can still fade")
	var made := a.get_active_material(0) as ShaderMaterial
	assert_true(made != null and made.shader == TOON and DitherFade.can_fade(made),
		"a plain material becomes a toon one, drawn solid, that can fade")
	assert_true(made != null and made.get_shader_parameter(&"albedo_color") == Color(0.2, 0.4, 0.6),
		"the colour of the plain material is kept")
	assert_true(a.get_active_material(0) == b.get_active_material(0), "meshes that shared a material still share the copy")
	var toon_made := c.get_active_material(0) as ShaderMaterial
	assert_true(toon_made != null and toon_made != STONE and toon_made.shader == TOON and DitherFade.can_fade(toon_made)
			and toon_made.get_shader_parameter(&"albedo_color") == STONE.get_shader_parameter(&"albedo_color"),
		"a toon material becomes a copy that can fade, with its own parameters")
	assert_true(STONE.shader == TOON, "the shared toon material itself is not touched")
	assert_true(is_equal_approx(float(a.get_meta(OcclusionManager.ALPHA_META)), holder.occluded_alpha),
		"each mesh carries the wall's own fade alpha")
	DitherFade.set_alpha(a, 0.2)
	assert_true(is_equal_approx(DitherFade.get_alpha(a), 0.2), "a converted mesh fades")
	assert_true((a.get_active_material(0) as ShaderMaterial).shader.resource_path.ends_with("toon_dither.gdshader"),
		"it takes the shader that can discard only while it fades")
	DitherFade.set_alpha(a, 1.0)
	assert_true(a.get_active_material(0) == made, "at full opacity it is drawn solid again")
	holder.queue_free()


func _test_real_model_fades() -> void:
	var world := Node3D.new()
	add_child(world)
	var model := MODEL.instantiate() as Node3D
	world.add_child(model)
	var total := 0
	var fadable := 0
	var stuck: Array[String] = []
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		total += 1
		DitherFade.set_alpha(node as GeometryInstance3D, 0.5)
		if DitherFade.get_alpha(node as GeometryInstance3D) < 1.0:
			fadable += 1
		else:
			stuck.append(str(model.get_path_to(node)))
		DitherFade.set_alpha(node as GeometryInstance3D, 1.0)
	assert_true(total > 0 and fadable == total, "every mesh, multimesh and CSG part of the real fortress model can fade (%d of %d) %s" % [fadable, total, stuck])
	var battlements := model.find_children("*", "MultiMeshInstance3D", true, false)
	assert_true(not battlements.is_empty(), "the model has battlements to test")
	var joined := model.get_node(^"CurtainWalls").find_children(String(StaticMeshMerger.MERGED_NAME) + "*", "MeshInstance3D", false, false)
	assert_true(not joined.is_empty() and model.get_node_or_null(^"CurtainWalls/NorthWing/CurtainMasonry") == null,
			"the curtain wall's blocks are joined under their section (StaticMeshMerger)")
	var doors := model.get_node(GateDoors.DOORS)
	assert_true(doors.has_node(^"NorthLeaf/DiagonalBrace") and doors.has_node(^"NorthLeaf/CenterStile")
			and doors.has_node(^"SouthLeaf/DiagonalBrace") and doors.has_node(^"SouthLeaf/HingeBand1"),
			"the gate's iron stays on its leaves, so it swings open with the planks")

	# Wall on the origin, camera on its west side looking east and down, commander just east of the wall.
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.global_position = Vector3(-12.0, 9.0, 0.0)
	camera.look_at(Vector3(6.0, 0.0, 0.0), Vector3.UP)
	camera.current = true
	var commander := Node3D.new()
	commander.add_to_group(&"commander")
	world.add_child(commander)
	commander.global_position = Vector3(6.0, 0.0, 0.0)
	var manager := OcclusionManager.new()
	manager.scan_interval = 0.0
	world.add_child(manager)
	for i in 40:
		await get_tree().process_frame
	var faded := _lowest_alpha(model)
	assert_true(faded < 0.35 and faded >= 0.19, "the wall fades toward its own alpha, lower than a tower's 0.3 (lowest %.2f)" % faded)
	assert_true(_highest_alpha(model) < 0.35,
		"a sight line across one part fades every part of the fortress, none left solid (highest %.2f)" % _highest_alpha(model))
	# The camera rises far above the wall: nothing stands in the sight line any more.
	camera.global_position = Vector3(-12.0, 60.0, 0.0)
	camera.look_at(commander.global_position, Vector3.UP)
	for i in 60:
		await get_tree().process_frame
	assert_true(_lowest_alpha(model) > 0.99, "the wall is solid again once nothing is behind it")
	world.queue_free()


## An enemy hit by the wall's shadow fades it however far the commander stands: the sight line to the
## commander never crosses the wall here, only the ground behind it is hidden.
func _test_shadow_zone() -> void:
	var world := Node3D.new()
	add_child(world)
	var model := MODEL.instantiate() as Node3D
	world.add_child(model)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.global_position = Vector3(-30.0, 14.0, 0.0)
	camera.look_at(Vector3(-12.0, 0.0, 0.0), Vector3.UP)
	camera.current = true
	var commander := Node3D.new()
	commander.add_to_group(&"commander")
	world.add_child(commander)
	commander.global_position = Vector3(60.0, 0.0, 30.0)
	# A wall slot far along the wall: its block hides nobody by itself.
	var slot := WallSlot.new()
	slot.add_to_group(&"slot")
	world.add_child(slot)
	slot.global_position = Vector3(-2.0, 4.0, 60.0)
	var tower := (load("res://contents/assets/towers/arrow_tower_model.tscn") as PackedScene).instantiate() as Node3D
	slot.add_child(tower)
	var plinths := (load("res://levels/arena_blockout/wall_slot_plinths.gd") as GDScript).new() as Node3D
	world.add_child(plinths)
	var enemy := Node3D.new()
	enemy.add_to_group(&"enemy")
	world.add_child(enemy)
	enemy.global_position = Vector3(20.0, 0.0, 0.0)
	var manager := OcclusionManager.new()
	manager.scan_interval = 0.0
	world.add_child(manager)
	for i in 40:
		await get_tree().process_frame
	assert_true(_lowest_alpha(model) > 0.99, "an enemy beyond the wall's shadow leaves the wall solid")
	enemy.global_position = Vector3(5.0, 0.0, 0.0)
	for i in 40:
		await get_tree().process_frame
	assert_true(_lowest_alpha(model) < 0.35,
		"an enemy standing in the wall's shadow fades it, with the commander far away (lowest %.2f)" % _lowest_alpha(model))
	assert_true(_highest_alpha(model) < 0.35,
		"the whole fortress fades together, battlements included, none left solid (highest %.2f)" % _highest_alpha(model))
	assert_true(is_equal_approx(_highest_alpha(tower), manager.follower_alpha),
		"the tower on the slot fades along, a little less (%.2f)" % _highest_alpha(tower))
	manager.set_hover_target(tower)
	for i in 40:
		await get_tree().process_frame
	assert_true(is_equal_approx(_highest_alpha(tower), manager.follower_alpha), "a hovered one too")
	manager.set_hover_target(null)
	assert_true(plinths.get_child_count() == 1 and _highest_alpha(plinths) < 0.35,
		"the blocks under the wall slots fade with it (%.2f)" % _highest_alpha(plinths))
	enemy.global_position = Vector3(20.0, 0.0, 0.0)
	for i in 60:
		await get_tree().process_frame
	assert_true(_lowest_alpha(model) > 0.99, "the wall is solid again when the enemy leaves the shadow")
	assert_true(_lowest_alpha(plinths) > 0.99 and _lowest_alpha(tower) > 0.99, "and so are the blocks and the tower")
	world.queue_free()


## Stands in for a build slot on the wall.
class WallSlot extends Node3D:
	var zone := Enums.SlotZone.WALL


func _highest_alpha(model: Node) -> float:
	var highest := 0.0
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		if node.has_meta(OcclusionManager.SHADOW_PROXY_META):
			continue
		highest = maxf(highest, DitherFade.get_alpha(node as GeometryInstance3D))
	return highest


func _lowest_alpha(model: Node) -> float:
	var lowest := 1.0
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		if node.has_meta(OcclusionManager.SHADOW_PROXY_META):
			continue
		lowest = minf(lowest, DitherFade.get_alpha(node as GeometryInstance3D))
	return lowest


func _test_chase_ignores_fortress() -> void:
	var body := StaticBody3D.new()
	body.add_to_group(&"fortress")
	add_child(body)
	var rig := CameraRig.new()
	add_child(rig)
	assert_true(rig._fortress_bodies().has(body.get_rid()), "the rig lists the fortress body as one the chase camera passes through")
	rig._orbit.exclude_extra(rig._fortress_bodies())
	assert_true(rig._orbit._extra_excluded.has(body.get_rid()), "and the orbit's wall check ignores it")
	body.remove_from_group(&"fortress")
	assert_true(not rig._fortress_bodies().has(body.get_rid()), "other bodies still count as walls")
	rig.queue_free()
	body.queue_free()
