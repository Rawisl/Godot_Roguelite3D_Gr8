class_name ShaderWarmup
extends Node3D
## Draws every mesh and material from a ShaderWarmupList once in front of the current camera,
## then frees itself. WebGL compiles a shader the first time something drawn with it reaches the
## screen, so effects, enemies and towers each froze the page the first time they showed in a run.
## Added to the run's own world behind the white screen, so the arena's lights, shadows and
## environment pick the same shader versions the run will use. Each mesh is drawn twice: once lit
## only by the sun and once inside an omni light, since effects add omni lights during a run.

signal finished

## Frames drawn before freeing: the first compiles, the second makes sure it reached the screen.
const FRAMES := 2
## Distance in front of the camera and size of each drawn mesh, in metres.
const DISTANCE := 4.0
const MESH_SIZE := 0.5

var list: ShaderWarmupList


func _ready() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		global_transform = camera.global_transform.translated_local(Vector3(0, 0, -DISTANCE))
	var found := collect(list)
	var plain := _add_group(Vector3(-0.6, 0, 0))
	var lit := _add_group(Vector3(0.6, 0, 0))
	var omni := OmniLight3D.new()
	omni.omni_range = 1.0
	lit.add_child(omni)
	for group in [plain, lit]:
		for entry: Array in found["meshes"]:
			_add_mesh(group, entry[0], entry[1], entry[2])
		for material: Material in found["materials"]:
			_add_mesh(group, QuadMesh.new(), [material], null)
	for i in FRAMES:
		if DisplayServer.get_name() == "headless":
			await get_tree().process_frame
		else:
			await RenderingServer.frame_post_draw
	finished.emit()
	queue_free()


## Everything the list points at: "meshes" holds [Mesh, Array[Material], instancing] where
## instancing is null for a plain mesh or [use_colors, use_custom_data] for multimesh and CPU
## particle meshes; "materials" holds the loose materials.
static func collect(warm_list: ShaderWarmupList) -> Dictionary:
	var found := {"meshes": [], "materials": []}
	if warm_list == null:
		return found
	var seen := {}
	var scene_paths := Array(warm_list.scenes)
	for folder in warm_list.scene_folders:
		scene_paths.append_array(_files_in(folder, ["tscn", "scn"]))
	for path: String in scene_paths:
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var root := packed.instantiate()
		_collect_node(root, found, seen)
		root.free()
	for folder in warm_list.shader_folders:
		for path: String in _files_in(folder, ["gdshader", "tres", "material"]):
			var material := _material_from(load(path))
			if material != null and not seen.has(material):
				seen[material] = true
				found["materials"].append(material)
	return found


static func _collect_node(node: Node, found: Dictionary, seen: Dictionary) -> void:
	var mesh: Mesh = null
	var instancing: Variant = null
	if node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		var multimesh := (node as MultiMeshInstance3D).multimesh
		mesh = multimesh.mesh
		instancing = [multimesh.use_colors, multimesh.use_custom_data]
	elif node is CPUParticles3D:
		mesh = (node as CPUParticles3D).mesh
		# CPU particles draw through a multimesh with a colour and custom value per particle.
		instancing = [true, true]
	if mesh != null:
		var key := [mesh, _materials_of(node as GeometryInstance3D, mesh), instancing]
		if not seen.has(key):
			seen[key] = true
			found["meshes"].append(key)
	for child in node.get_children():
		_collect_node(child, found, seen)


## The material each surface is drawn with: the override, then the surface's own one.
static func _materials_of(geometry: GeometryInstance3D, mesh: Mesh) -> Array:
	var materials := []
	for i in mesh.get_surface_count():
		var material: Material = geometry.material_override
		if material == null and geometry is MeshInstance3D:
			material = (geometry as MeshInstance3D).get_surface_override_material(i)
		if material == null:
			material = mesh.surface_get_material(i)
		materials.append(material)
	return materials


## A drawable material from a shader or material file; null for anything else, including shaders
## that are not spatial (particles and canvas shaders draw another way).
static func _material_from(resource: Resource) -> Material:
	if resource is Shader:
		if (resource as Shader).get_mode() != Shader.MODE_SPATIAL:
			return null
		var material := ShaderMaterial.new()
		material.shader = resource
		return material
	if resource is ShaderMaterial and (resource as ShaderMaterial).shader != null:
		return resource if (resource as ShaderMaterial).shader.get_mode() == Shader.MODE_SPATIAL else null
	if resource is BaseMaterial3D:
		return resource
	return null


## Resource paths with one of the extensions under folder and its subfolders. Goes through
## ResourceLoader so exported (remapped) files are found too.
static func _files_in(folder: String, extensions: Array) -> Array:
	var paths := []
	for name in ResourceLoader.list_directory(folder):
		var path := folder.path_join(name)
		if name.ends_with("/"):
			paths.append_array(_files_in(path.trim_suffix("/"), extensions))
		elif name.get_extension() in extensions:
			paths.append(path)
	return paths


func _add_group(offset: Vector3) -> Node3D:
	var group := Node3D.new()
	group.position = offset
	add_child(group)
	return group


## Every mesh sits at the middle of its group, scaled to MESH_SIZE, so none is culled.
func _add_mesh(group: Node3D, mesh: Mesh, materials: Array, instancing: Variant) -> void:
	var instance: GeometryInstance3D
	if instancing == null:
		var plain := MeshInstance3D.new()
		plain.mesh = mesh
		for i in mini(materials.size(), mesh.get_surface_count()):
			if materials[i] != null:
				plain.set_surface_override_material(i, materials[i])
		instance = plain
	else:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = instancing[0]
		multimesh.use_custom_data = instancing[1]
		multimesh.mesh = mesh
		multimesh.instance_count = 1
		var multi := MultiMeshInstance3D.new()
		multi.multimesh = multimesh
		# Materials of a multimesh come from the mesh; an override stands in for the first one.
		if not materials.is_empty() and materials[0] != null:
			multi.material_override = materials[0]
		instance = multi
	var box := mesh.get_aabb()
	var longest := maxf(box.get_longest_axis_size(), 0.001)
	instance.scale = Vector3.ONE * (MESH_SIZE / longest)
	instance.position = -box.get_center() * instance.scale
	group.add_child(instance)
