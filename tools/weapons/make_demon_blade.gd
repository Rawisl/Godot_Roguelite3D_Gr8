extends SceneTree
## Takes the commander's plain sword out of its model as a mesh of its own, for Ma Kiếm: the same sword, dyed black
## by its material (wpn_demon_blade.tres). It is laid out in the units of the hand's weapon mount.
## Run: godot --headless --path . -s res://tools/weapons/make_demon_blade.gd

const MODEL := "res://contents/assets/characters/fox_commander/fox_commander_model.tscn"
const OUTPUT := "res://contents/assets/weapons/demon_blade.res"


func _initialize() -> void:
	var fox := (load(MODEL) as PackedScene).instantiate()
	var sword := fox.find_child("FoxSword", true, false) as MeshInstance3D
	var mount := fox.find_child("WeaponMount", true, false) as Node3D
	var tool := SurfaceTool.new()
	tool.append_from(sword.mesh, 0, mount.transform.affine_inverse() * sword.transform)
	tool.index()
	var mesh := tool.commit()
	mesh.resource_name = "demon_blade"
	fox.free()
	var err := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("saved ", OUTPUT, " ", mesh.get_aabb(), " ", error_string(err))
	quit(err)
