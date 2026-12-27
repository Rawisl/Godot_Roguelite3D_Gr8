extends Node
## What keeps the maps cheap without changing how they look: the floor cut into tiles (GroundTiles), the pictures the
## ground shaders look things up in, joined surfaces and dressing (StaticMeshMerger), and shaders that can discard only
## where something can fade.
##   godot --headless --path . res://tests/test_light_maps_runner.tscn

const GroundScatter := preload("res://levels/arena_blockout/ground_scatter.gd")
const LANES := preload("res://levels/arena_blockout/textures/arena_lanes.png")
const NOISE := preload("res://art/textures/cell_noise.png")
const GROUND_SHADER := "res://levels/arena_blockout/arena_ground.gdshader"
const FADING_MASONRY := "res://contents/assets/fortress/texture/arena_fortress_masonry_fading.gdshader"

var passes := 0
var fails := 0


func _ready() -> void:
	_test_tiles()
	_test_lanes()
	_test_noise()
	_test_join_surfaces()
	_test_dressing()
	_test_solid_shaders()
	print("\n[test] done: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _check(ok: bool, text: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("  %s %s" % ["OK" if ok else "FAIL", text])


func _floor(tiled: Rect2) -> GroundTiles:
	var plane := PlaneMesh.new()
	plane.size = Vector2(460, 290)
	var ground := GroundTiles.new()
	ground.mesh = plane
	ground.material_override = StandardMaterial3D.new()
	ground.tiled = tiled
	add_child(ground)
	return ground


func _test_tiles() -> void:
	var ground := _floor(Rect2(-64, -42, 140, 84))
	var area := 0.0
	var apart := true
	var plain := true
	var laid: Array[Rect2] = []
	for tile: MeshInstance3D in ground.get_children():
		var size: Vector2 = (tile.mesh as PlaneMesh).size
		var rect := Rect2(Vector2(tile.position.x, tile.position.z) - size * 0.5, size)
		area += size.x * size.y
		apart = apart and laid.all(func(other: Rect2) -> bool: return not other.grow(-0.01).intersects(rect.grow(-0.01)))
		plain = plain and tile.material_override == ground.material_override \
				and tile.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laid.append(rect)
	_check(is_equal_approx(area, 460.0 * 290.0) and apart, "the tiles cover the floor once, none over another")
	_check(plain, "each tile has the floor's material and casts no shadow of its own")
	_check(laid.size() == 35, "15 tiles where the fights are and strips round them (%d)" % laid.size())
	_check(ground.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the whole plane only casts the shadow")
	ground.free()
	var whole := _floor(Rect2())
	_check(whole.get_child_count() == 160, "without an area the whole floor is cut (%d)" % whole.get_child_count())
	whole.free()


func _test_lanes() -> void:
	var baked := LANES.get_image()
	var wanted: Image = GroundScatter.lane_image()
	var off := 0
	if baked.get_size() == wanted.get_size():
		for y in range(0, baked.get_height(), 3):
			for x in range(0, baked.get_width(), 3):
				off += int(absf(baked.get_pixel(x, y).r - wanted.get_pixel(x, y).r) > 0.006)
	_check(baked.get_size() == wanted.get_size() and off == 0,
			"the baked lanes are those of ground_scatter.gd (run tools/ground/bake_ground_maps.tscn after a change)")
	var code := FileAccess.get_file_as_string(GROUND_SHADER)
	var rect: Rect2 = GroundScatter.LANE_RECT
	_check(code.contains("LANE_RECT = vec4(%.1f, %.1f, %.1f, %.1f)" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y])
			and code.contains("LANE_REACH = %.1f" % GroundScatter.LANE_REACH), "the floor shader has the same numbers for them")
	_check(Rect2(rect).has_point(Vector2(46.4, 0.0)) and wanted.get_pixel(0, 0).r == 1.0
			and wanted.get_pixel(wanted.get_width() - 1, wanted.get_height() - 1).r == 1.0, "the picture ends on open grass")


func _test_noise() -> void:
	var image := NOISE.get_image()
	_check(image.get_size() == Vector2i(256, 256) and not image.has_mipmaps() and not image.is_compressed(),
			"the noise is kept to the pixel: 256 cells a side, no smaller copies, not compressed")
	var sum := Vector2.ZERO
	for i in 4096:
		var color := image.get_pixel((i * 37) % 256, (i * 101) % 256)
		sum += Vector2(color.r, color.g)
	sum /= 4096.0
	_check(absf(sum.x - 0.5) < 0.03 and absf(sum.y - 0.5) < 0.03, "its numbers are spread evenly (%.2f, %.2f)" % [sum.x, sum.y])


func _surface(mesh: ArrayMesh, at: Vector3, material: Material) -> void:
	var arrays := BoxMesh.new().get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] += at
	arrays[Mesh.ARRAY_VERTEX] = points
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func _test_join_surfaces() -> void:
	var bark := StandardMaterial3D.new()
	bark.resource_name = "Bark"
	var needles := StandardMaterial3D.new()
	needles.resource_name = "Needles"
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	var tree := ArrayMesh.new()
	_surface(tree, Vector3.ZERO, bark)
	_surface(tree, Vector3.UP * 2.0, needles)
	_surface(tree, Vector3.UP * 4.0, glow)
	var joined := StaticMeshMerger.join_surfaces(tree)
	_check(joined.get_surface_count() == 2, "two materials that only differ in name become one surface, another look stays")
	_check(joined.get_aabb().is_equal_approx(tree.get_aabb()) and joined.get_faces().size() == tree.get_faces().size(), "no triangle is lost")
	_check(StaticMeshMerger.join_surfaces(tree, glow).get_surface_count() == 1, "with one material over it all it is one surface")
	var alone := ArrayMesh.new()
	_surface(alone, Vector3.ZERO, bark)
	_surface(alone, Vector3.UP, glow)
	_check(StaticMeshMerger.join_surfaces(alone) == alone, "a mesh with nothing to join stays itself")


func _test_dressing() -> void:
	var section := Node3D.new()
	section.name = "Dressing"
	add_child(section)
	var stone := StandardMaterial3D.new()
	var parts: Array[MeshInstance3D] = []
	for i in 4:
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		part.material_override = stone
		part.position.x = i * 1.5
		section.add_child(part)
		parts.append(part)
	parts[3].add_to_group(&"occluder")
	var removed := StaticMeshMerger.merge_section(section, [], 30.0)
	_check(removed == 3 and is_instance_valid(parts[3]) and parts[3].is_inside_tree(),
			"stones near each other are joined, one that something looks for by its group is not")
	section.free()


func _discards(path: String) -> bool:
	return (load(path) as Shader).get_shader_uniform_list().any(func(uniform: Dictionary) -> bool: return uniform.name == "dither_alpha")


func _test_solid_shaders() -> void:
	_check(not _discards("res://art/shaders/toon.gdshader") and not _discards("res://art/shaders/toon_cloth_tint.gdshader"),
			"toon and its cloth version cannot fade, so the graphics card skips what they hide")
	_check(_discards("res://art/shaders/toon_dither.gdshader") and _discards("res://art/shaders/toon_stealth.gdshader")
			and _discards(FADING_MASONRY), "the versions that fade still can")
	for path: String in ["res://contents/assets/towers/texture/tower_material.tres", "res://contents/assets/characters/fox_commander/fox_material.tres",
			"res://contents/assets/fortress/texture/arena_fortress_masonry.tres"]:
		var material := load(path) as ShaderMaterial
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.material_override = material
		add_child(mesh)
		var solid := not _discards(material.shader.resource_path)
		DitherFade.set_alpha(mesh, 0.4)
		var copy := mesh.material_override as ShaderMaterial
		var fades := copy != material and _discards(copy.shader.resource_path) and is_equal_approx(DitherFade.get_alpha(mesh), 0.4)
		var kept: bool = material.get_shader_parameter(&"albedo_texture") == copy.get_shader_parameter(&"albedo_texture") \
				and material.get_shader_parameter(&"shows_wear") == copy.get_shader_parameter(&"shows_wear")
		DitherFade.set_alpha(mesh, 1.0)
		_check(solid and fades and kept and mesh.material_override == material,
				"%s is solid at rest, fades with its look kept, and is solid again" % path.get_file())
		mesh.free()
