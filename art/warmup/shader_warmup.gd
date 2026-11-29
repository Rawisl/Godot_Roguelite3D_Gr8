class_name ShaderWarmup
extends SubViewport
## Draws every mesh and material from a ShaderWarmupList once, out of sight, then frees itself.
## WebGL compiles a shader the first time something drawn with it reaches the screen, which froze
## the first frame of a run for seconds; drawing everything here moves that wait to the menu. The
## page still freezes while this frame draws, so the caller shows the spinner around it.

signal finished

## Frames drawn before freeing: the first compiles, the second makes sure it reached the screen.
const FRAMES := 2

var list: ShaderWarmupList


func _ready() -> void:
	size = Vector2i(64, 64)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var found := collect(list)
	_add_stage(found.get("environment") as Environment)
	for entry: Array in found["meshes"]:
		_add_mesh(entry[0], entry[1])
	for material: Material in found["materials"]:
		_add_mesh(QuadMesh.new(), [material])
	for i in FRAMES:
		await get_tree().process_frame
	finished.emit()
	queue_free()


## Everything the list points at: "meshes" holds [Mesh, Array[Material]] pairs, "materials" the
## loose materials, "environment" the first Environment met in the scenes (or null).
static func collect(warm_list: ShaderWarmupList) -> Dictionary:
	var found := {"meshes": [], "materials": [], "environment": null}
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
	if node is WorldEnvironment and found["environment"] == null:
		found["environment"] = (node as WorldEnvironment).environment
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh
	elif node is CPUParticles3D:
		mesh = (node as CPUParticles3D).mesh
	if mesh != null:
		var materials := _materials_of(node as GeometryInstance3D, mesh)
		var key := [mesh, materials]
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


## Camera and the light kinds a run uses, so the lit and shadowed versions of each shader compile.
func _add_stage(environment: Environment) -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.0
	camera.position = Vector3(0, 0, 5)
	add_child(camera)
	if environment != null:
		var world := WorldEnvironment.new()
		world.environment = environment
		add_child(world)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation = Vector3(-0.8, 0.4, 0)
	add_child(sun)
	var omni := OmniLight3D.new()
	omni.position = Vector3(0, 1, 2)
	add_child(omni)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 0, 3)
	add_child(spot)


## Every mesh sits at the middle of the view, scaled to fit, so none is culled.
func _add_mesh(mesh: Mesh, materials: Array) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	for i in mini(materials.size(), mesh.get_surface_count()):
		if materials[i] != null:
			instance.set_surface_override_material(i, materials[i])
	var box := mesh.get_aabb()
	var longest := maxf(box.get_longest_axis_size(), 0.001)
	instance.scale = Vector3.ONE * (2.0 / longest)
	instance.position = -box.get_center() * instance.scale
	add_child(instance)
