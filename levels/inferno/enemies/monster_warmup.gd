extends Node3D
## The models of the Inferno's monsters and bosses, for the shader warm-up (code_built_scripts in
## art/warmup/web_shader_warmup.tres): a unit loads its model as it is made (inferno_model.gd), so its scene shows the
## warm-up nothing, and each first monster of a kind compiled its shaders as it came. Only the meshes that bring a kind
## of material not seen yet are taken: the warm-up holds what it drew for the whole launch, textures and all.

const Model := preload("res://levels/inferno/enemies/inferno_model.gd")
const Entrance := preload("res://entities/enemy/cutscene/boss_entrance.gd")
const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const UNIT_FOLDERS: Array[String] = ["res://levels/inferno/enemies/units", "res://levels/inferno/bosses/units"]


func _ready() -> void:
	var seen := {}
	for folder in UNIT_FOLDERS:
		for path: String in ShaderWarmup._files_in(folder, ["tscn", "scn"]):
			var unit := (load(path) as PackedScene).instantiate()
			for node in unit.find_children("*", "Node3D", true, false):
				if node is Model:
					_take((load(node.pack % node.monster) as PackedScene).instantiate(), seen)
			unit.free()
	# The molten lumps of the cinder beetle's ball.
	var seam := MeshInstance3D.new()
	seam.mesh = Fx.rock_mesh()
	seam.material_override = Fx.Cave.glow_material(Color.WHITE, false)
	add_child(seam)


## Keeps the meshes of model that bring a new kind of material, on their skeleton, and drops the rest.
func _take(model: Node, seen: Dictionary) -> void:
	var fresh := false
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var brings := false
		for material: Material in ShaderWarmup._materials_of(mesh, mesh.mesh):
			var kind := "" if material == null else Entrance._shader_kind(material)
			if kind != "" and not seen.has(kind):
				seen[kind] = true
				brings = true
		if brings:
			fresh = true
		else:
			mesh.free()
	if not fresh:
		model.free()
		return
	# Skinned: without its skeleton the first monster still stalls.
	model.set_meta(ShaderWarmup.WHOLE_META, true)
	add_child(model)
