extends Node
## Bakes the underground level's two navigation meshes from the floor it builds at run time:
##   godot --headless --path . res://levels/cave/bake_cave_nav.tscn
## Run it again after changing the rock's outline or the Fortress.

## The level to bake; another level on the same layout sets its own.
@export_file("*.tscn") var level_path := "res://levels/cave/cave_level.tscn"

const REGIONS: Array[NodePath] = [^"NavigationRegion3D", ^"NavigationRegionLarge"]


func _ready() -> void:
	var level := (load(level_path) as PackedScene).instantiate()
	add_child(level)
	for i in 3:
		await get_tree().physics_frame
	for path in REGIONS:
		var region := level.get_node(path) as NavigationRegion3D
		var target := region.navigation_mesh.resource_path
		region.bake_navigation_mesh(false)
		while region.is_baking():
			await get_tree().process_frame
		var result := ResourceSaver.save(region.navigation_mesh, target)
		print("[bake] %s: %d polygons, saved %s" % [target, region.navigation_mesh.get_polygon_count(), error_string(result)])
	get_tree().quit(0)
