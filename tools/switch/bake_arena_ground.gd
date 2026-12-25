extends SceneTree
## Paints the arena's ground shader into two pictures for the Switch, whose graphics chip cannot work the shader out for
## every pixel of every frame. Run it again after arena_ground.gdshader or its textures change, with a window:
##   godot --path . --script res://tools/switch/bake_arena_ground.gd
## near: the part the top-down camera sees, far: all of it, coarser. SwitchLightMap puts them on.

const ARENA := "res://levels/arena_blockout/arena_blockout.tscn"
const OUT := "res://levels/switch/arena_ground_%s.webp"
const TILE := 1024
## Metres: x, z, width, depth.
const NEAR := Rect2(-80.0, -37.0, 148.0, 74.0)


func _initialize() -> void:
	run()


func run() -> void:
	var arena := (load(ARENA) as PackedScene).instantiate()
	var source := arena.get_node("Terrain/Ground") as MeshInstance3D
	var material := source.get_active_material(0).duplicate() as ShaderMaterial
	var shader := Shader.new()
	shader.code = material.shader.code.replace("render_mode specular_disabled;", "render_mode unshaded, cull_disabled;")
	material.shader = shader
	material.set_shader_parameter(&"parallax_depth", 0.0)
	var ground := MeshInstance3D.new()
	ground.mesh = source.mesh
	ground.material_override = material
	var place := source.transform
	var up := source.get_parent() as Node3D
	while up != null and up != arena:
		place = up.transform * place
		up = up.get_parent() as Node3D
	var box := place * source.get_aabb()
	print("BAKE ground %s" % box)
	arena.free()
	await _paint(ground, place, NEAR, Vector2i(4096, 2048), "near")
	await _paint(ground, place, Rect2(box.position.x, box.position.z, box.size.x, box.size.z), Vector2i(1024, 1024), "far")
	ground.free()
	quit()


func _paint(ground: MeshInstance3D, place: Transform3D, area: Rect2, size: Vector2i, id: String) -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(TILE, TILE)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(ground)
	ground.global_transform = place
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = 0.1
	camera.far = 200.0
	view.add_child(camera)
	camera.current = true
	var picture := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	var metres := area.size / Vector2(size)
	# Square tiles in pixels; the camera covers the taller side and the picture is squeezed back after.
	for x in range(0, size.x, TILE):
		for y in range(0, size.y, TILE):
			var span := Vector2(TILE, TILE) * metres
			var middle := area.position + (Vector2(x, y) + Vector2(TILE, TILE) * 0.5) * metres
			view.size = Vector2i(TILE, roundi(TILE * span.y / span.x))
			camera.size = span.y
			camera.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(middle.x, 60.0, middle.y))
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var tile := view.get_texture().get_image()
			tile.convert(Image.FORMAT_RGB8)
			if tile.get_size() != Vector2i(TILE, TILE):
				tile.resize(TILE, TILE, Image.INTERPOLATE_LANCZOS)
			picture.blit_rect(tile, Rect2i(0, 0, TILE, TILE), Vector2i(x, y))
	view.remove_child(ground)
	view.queue_free()
	var error := picture.save_webp(ProjectSettings.globalize_path(OUT % id), true, 0.9)
	print("BAKE %s %s %s error %d" % [id, size, area, error])
