extends Node
## Bakes the arena level's two navigation meshes again from the level's own geometry plus the river
## banks the level builds when it starts (the editor's Bake button cannot see those), so a change to the floor, the rivers or the crossings can be
## baked and checked from a command line:
##
##   godot --headless --path . res://tools/arena_nav/bake_arena_nav.tscn -- [--save]
##
## Without --save it only bakes and prints the size of each mesh next to the saved one, to see that
## a bake of the unchanged level gives the mesh the project already has. With --save the baked
## meshes replace arena_navmesh.tres and arena_navmesh_large.tres.

const REGIONS: Array[NodePath] = [^"NavigationRegion3D", ^"NavigationRegionLarge"]

var _save := false


func _ready() -> void:
	_save = "--save" in OS.get_cmdline_user_args()
	var level := (load("res://levels/arena/arena_level.tscn") as PackedScene).instantiate()
	add_child(level)
	# The level builds its river banks and adds them to the navmesh source in _ready; wait for the
	# physics server to have the shapes.
	for i in 3:
		await get_tree().physics_frame
	# The banks are built at run time, so the editor never sees them: put them in the bake's source so
	# the mesh keeps clear of their walls (and of the tips of the walls beside each causeway), and a
	# path never runs along a wall a unit then presses against.
	var banks := level.find_child("RiverBanks", true, false)
	assert(banks != null, "the level has no RiverBanks node")
	banks.add_to_group(&"nav_source")
	print("[bake] banks: %d shapes, group members %d" % [banks.get_child_count(), get_tree().get_nodes_in_group(&"nav_source").size()])
	for path in REGIONS:
		var region := level.get_node(path) as NavigationRegion3D
		var mesh := region.navigation_mesh
		var before := _stats(mesh)
		region.bake_navigation_mesh(false)
		while region.is_baking():
			await get_tree().process_frame
		print("[bake] %s: saved %s, baked %s" % [path, before, _stats(region.navigation_mesh)])
		if _save:
			var result := ResourceSaver.save(region.navigation_mesh, mesh.resource_path)
			print("[bake] saved %s: %s" % [mesh.resource_path, "ok" if result == OK else "error %d" % result])
	get_tree().quit(0)


func _stats(mesh: NavigationMesh) -> String:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for v in mesh.vertices:
		low = Vector2(minf(low.x, v.x), minf(low.y, v.z))
		high = Vector2(maxf(high.x, v.x), maxf(high.y, v.z))
	return "%d vertices, %d polygons, x %.1f..%.1f, z %.1f..%.1f" % [mesh.vertices.size(), mesh.get_polygon_count(), low.x, high.x, low.y, high.y]
