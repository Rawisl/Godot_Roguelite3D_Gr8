class_name ShaderWarmup
extends Node3D
## Draws every mesh and material from a ShaderWarmupList once in front of the current camera,
## then frees itself. WebGL compiles a shader the first time something drawn with it reaches the
## screen, so effects, enemies and towers each froze the page the first time they showed in a run.
## Added to the run's own world behind the white screen, so the arena's lights, shadows and
## environment pick the same shader versions the run will use. Each mesh is drawn twice: once lit
## only by the sun and once inside an omni light, since effects add omni lights during a run.
## Sprites and labels are drawn the same way, and canvas shaders on a small rect under the fade.
## GPU particles run a few copies of themselves, which compiles their process shader too. With a
## live_root it also walks the run's own tree: weather and other effects built in code wait there
## hidden or not emitting, and a node with get_warmup_nodes() hands over samples of effects it only
## builds later. The list's UI scenes are built and drawn under the fade too, and a UI part in the
## run's tree that joins UI_GROUP shows what it only shows later (warm_up() at the start,
## end_warm_up() once drawn), so a wave's cards or a guide page are not built cold.
## A scene copy with get_warmup_nodes() hands over samples too, scripts that build their meshes in
## code are built once out of the tree, and every scene mesh is drawn once more half faded, since
## the see-through fade and fading effects draw meshes in the transparent pass.

signal finished
## A batch was drawn: done of total items (a mesh, material, sprite or particle node each).
signal progress(done: int, total: int)

## Frames drawn before freeing: the first compiles, the second makes sure it reached the screen.
const FRAMES := 2
## Distance in front of the camera and size of each drawn mesh, in metres.
const DISTANCE := 4.0
const MESH_SIZE := 0.5
## Distance between the plain group and the one inside the omni light. The light reaches
## OMNI_RANGE from its group, so the plain group stays out of it and keeps the shader version
## most of the run uses, the one without omni lights.
const GROUP_GAP := 3.0
## Instance transparency of the faded copy of each scene mesh.
const FADE := 0.5
const OMNI_RANGE := 1.0
## With background compiles, how many times more items a batch holds (submitting is cheap) and the
## share of the progress that submitting them is, the rest being the wait for the compiler.
const BACKGROUND_BATCH := 4
## Desktop boot: most samples per draw, the seconds within which a batch counts as quick, and how many
## shader files are read between two frames (a scene or a script always gets a frame of its own).
const BOOT_MAX_BATCH := 2
const BOOT_QUICK_BATCH := 0.035
const BOOT_SHADERS_PER_FRAME := 8
## A batch drawn within this many seconds had little to compile: the next one may hold twice as many items, up to
## MOST_ITEMS. A slower one brings the batches back to items_per_frame. See grows.
const QUICK_BATCH := 0.08
const MOST_ITEMS := 32
const SUBMIT_SHARE := 0.3
## A gentle warm-up gives a frame longer than this, in seconds, at most MOST_BREATHS short ones to recover: the boot
## screen's fox is drawn 24 times a second.
const LONG_FRAME := 1.0 / 24.0
const MOST_BREATHS := 2
## Folders read_folders reads in a frame. A gentle warm-up's reading takes its files as the desktop boot does, by
## BOOT_SHADERS_PER_FRAME.
const FOLDERS_PER_FRAME := 4
## Below the screen fade, so the canvas shaders draw without showing.
const CANVAS_LAYER := -100
## Group of run UI parts with warm_up() and end_warm_up().
const UI_GROUP := &"warmup_ui"
## A sample with this meta is also drawn as it stands, children and skeleton kept: a skinned mesh
## draws from its skeleton's vertex buffer, which WebGL (ANGLE) compiles apart from the bare mesh.
const WHOLE_META := &"warmup_whole"

## Most particles one warm copy emits.
const PARTICLE_AMOUNT := 8

## What holds the shader of every material the warm-ups drew, for the whole launch: Godot drops the shader of a
## material built in code once nothing uses it, so the same material made again mid-run (the glowing
## Rampage blade, a pillar's beam) compiled again. Not the materials themselves: they hold their pictures, and those of
## every map opened then stayed on the graphics card. See keep_shader(). Shader or Material -> true.
static var kept := {}
## The settings that make up the shader of a BaseMaterial3D -> the copy in kept that holds it.
static var _kept_looks := {}
## The names of those settings, by class.
static var _switches: Dictionary[String, PackedStringArray] = {}

## What is in the folders read so far: folder -> its names, as ResourceLoader.list_directory() gives them. The lists are
## asked for many times, and reading the folders anew held the web's boot screen for over three seconds each time.
static var _listings: Dictionary[String, PackedStringArray] = {}

## True while what moves on screen must not stutter at all (the boot screen's fox runs in): gentle warm-ups wait.
static var resting := false

var list: ShaderWarmupList
## False for a warm-up behind which the player sees and uses the game (the menu's): it must not
## let the engine skip anything.
var covered := true
## True for such a warm-up drawn in a hidden view of its own (WarmupView.HIDDEN_SIZE): the patched
## template then compiles in the background for that view alone, so the game in use never stops for
## these shaders.
var hidden_view := false
## Items drawn in each batch of FRAMES frames; 0 draws them all in one batch. The web boot draws a
## few at a time: WebGL compiles every new shader in the frame that first draws it, so one batch
## of everything froze the page for over a minute with the bar standing still.
var items_per_frame := 0
## Lets the batches grow while they draw quickly: shaders the driver has kept from an earlier launch cost next to nothing,
## and a few items a frame would only make that launch wait for frames.
var grows := false
## Something moves on screen meanwhile (the web boot screen's fox): the files are read over several frames and no batch
## holds more than items_per_frame.
var gentle := false
## Desktop boot only. Leave run, menu and Web scheduling unchanged.
var slice_boot_work := false
## The run's scene, walked for effects that are not on screen yet; null to draw the list only.
var live_root: Node

var _layer: CanvasLayer
var _scanner: Thread


func _exit_tree() -> void:
	if _scanner != null and _scanner.is_started():
		_scanner.wait_to_finish()


func _ready() -> void:
	# The run it draws in may be held (TimeManager.REASON_OPENING), and particles need to run to be drawn.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		global_transform = camera.global_transform.translated_local(Vector3(0, 0, -DISTANCE))
	var found: Dictionary
	if slice_boot_work:
		found = await _collect_boot()
	elif gentle:
		found = await _collect_in_steps(_sources(list))
	else:
		found = collect(list, live_root)
	keep(found)
	var jobs: Array[Callable] = []
	for entry: Array in found["meshes"]:
		jobs.append(func(plain: Node3D, lit: Node3D) -> void:
			_add_mesh(plain, entry[0], entry[1], entry[2])
			_add_mesh(lit, entry[0], entry[1], entry[2])
			_add_mesh(plain, entry[0], entry[1], entry[2], FADE))
	for material: Material in found["materials"]:
		jobs.append(func(plain: Node3D, lit: Node3D) -> void:
			for group: Node3D in [plain, lit]:
				_add_mesh(group, QuadMesh.new(), [material], null)
				if _reads_instance_color(material):
					# GPU particles draw these instanced, which is another shader version.
					_add_mesh(group, QuadMesh.new(), [material], [true, true]))
	for node: Node3D in found["sprites"]:
		jobs.append(func(plain: Node3D, lit: Node3D) -> void:
			_add_sprite(lit, node.duplicate())
			_add_sprite(plain, node))
	for node: GPUParticles3D in found["particles"]:
		jobs.append(func(plain: Node3D, lit: Node3D) -> void:
			_add_particles(lit, node.duplicate(0) as GPUParticles3D)
			_add_particles(plain, node))
	# Canvas shaders and the guide book otherwise compile on the first mesh draw.
	if slice_boot_work:
		var canvas: Array = found["canvas"]
		for index in range(0, canvas.size(), BOOT_MAX_BATCH):
			_add_canvas(canvas.slice(index, index + BOOT_MAX_BATCH))
			await WarmupView.frame_drawn(get_tree())
	elif gentle and WarmupView.shaders_pending() < 0:
		# This browser compiles each in the frame that first draws it.
		for material: Material in found["canvas"]:
			await rested(get_tree())
			_add_canvas([material])
			await WarmupView.frame_drawn(get_tree())
	else:
		_add_canvas(found["canvas"])
	_add_ui_scenes()
	if slice_boot_work:
		await WarmupView.frame_drawn(get_tree())
	var ui_parts := _warm_ui_parts()
	var per_batch := jobs.size() if items_per_frame <= 0 else items_per_frame
	# Compiling in the background, a sample must stay drawn until its program is ready.
	var behind := hidden_view and not covered and WarmupView.compiles_hidden_views()
	if covered:
		WarmupView.allow_background(self)
	elif behind:
		WarmupView.allow_background_hidden(self)
	var background := (covered or behind) and WarmupView.shaders_pending() >= 0
	if background and not gentle:
		per_batch *= BACKGROUND_BATCH
	if slice_boot_work:
		per_batch = 1
	var least := per_batch
	var share := SUBMIT_SHARE if background else 1.0
	var done := 0
	while true:
		if gentle:
			await rested(get_tree())
		# A batch at a time, each in groups of its own that go once drawn, so no frame compiles
		# much and a page waiting on the warm-up can still move its bar between batches.
		var plain := _add_group(Vector3(-GROUP_GAP * 0.5, 0, 0))
		var lit := _add_group(Vector3(GROUP_GAP * 0.5, 0, 0))
		var omni := OmniLight3D.new()
		omni.omni_range = OMNI_RANGE
		lit.add_child(omni)
		var batch_end := mini(done + per_batch, jobs.size())
		for i in range(done, batch_end):
			jobs[i].call(plain, lit)
		done = batch_end
		var began := TimeManager.real_time
		for i in FRAMES:
			await WarmupView.frame_drawn(get_tree())
		if gentle:
			for i in MOST_BREATHS:
				await get_tree().process_frame
				if get_process_delta_time() < LONG_FRAME:
					break
		if slice_boot_work:
			per_batch = mini(per_batch * 2, BOOT_MAX_BATCH) if TimeManager.real_time - began < BOOT_QUICK_BATCH else 1
		elif grows and not background:
			per_batch = clampi(per_batch * 2, least, maxi(least, MOST_ITEMS)) if TimeManager.real_time - began < QUICK_BATCH else least
		progress.emit(int(done * share), jobs.size())
		if done >= jobs.size():
			break
		if not background:
			plain.queue_free()
			lit.queue_free()
	if background:
		await WarmupView.shaders_compiled(get_tree(), func(ratio: float) -> void:
			progress.emit(int(jobs.size() * lerpf(SUBMIT_SHARE, 1.0, ratio)), jobs.size()))
		progress.emit(jobs.size(), jobs.size())
	for part in ui_parts:
		if is_instance_valid(part):
			part.end_warm_up()
	finished.emit()
	queue_free()


## Adds the materials of a collect() result to kept, once each.
static func keep(found: Dictionary) -> void:
	var materials: Array = []
	for entry: Array in found["meshes"]:
		materials.append_array(entry[1])
		if entry[0] is Mesh:
			for i in (entry[0] as Mesh).get_surface_count():
				materials.append((entry[0] as Mesh).surface_get_material(i))
	materials.append_array(found["materials"])
	materials.append_array(found["canvas"])
	for node: GPUParticles3D in found["particles"]:
		materials.append(node.process_material)
		materials.append(node.material_override)
		if node.draw_pass_1 != null and node.draw_pass_1.get_surface_count() > 0:
			materials.append(node.draw_pass_1.surface_get_material(0))
	for material in materials:
		if material is Material:
			keep_shader(material)


## Holds the shader this material is drawn with, and those of its next passes.
static func keep_shader(material: Material) -> void:
	while material != null:
		if material is ShaderMaterial:
			if (material as ShaderMaterial).shader != null:
				kept[(material as ShaderMaterial).shader] = true
		elif material is BaseMaterial3D:
			var look := _look_of(material)
			if not _kept_looks.has(look):
				var bare := material.duplicate() as BaseMaterial3D
				bare.next_pass = null
				for i in BaseMaterial3D.TEXTURE_MAX:
					bare.set_texture(i, null)
				_kept_looks[look] = bare
				kept[bare] = true
		else:
			# The particles' and the canvas's own, whose few pictures are small curves and are part of what shader they take.
			kept[material] = true
		material = material.next_pass


static func holds_shader(material: Material) -> bool:
	if material is ShaderMaterial:
		return kept.has((material as ShaderMaterial).shader)
	return _kept_looks.has(_look_of(material)) if material is BaseMaterial3D else kept.has(material)


## The engine picks the shader of a BaseMaterial3D by its switches and modes alone, never by a colour, number or picture.
static func _look_of(material: Material) -> String:
	var kind := material.get_class()
	if not _switches.has(kind):
		_switches[kind] = PackedStringArray(ClassDB.class_get_property_list(kind).filter(func(property: Dictionary) -> bool:
			return property["type"] in [TYPE_BOOL, TYPE_INT] and property["usage"] & PROPERTY_USAGE_STORAGE != 0).map(
			func(property: Dictionary) -> String: return property["name"]))
	var look := PackedStringArray([kind])
	for name in _switches[kind]:
		look.append(str(int(material.get(name))))
	return ",".join(look)


class SampleSource:
	var path: String
	var collect_resource: Callable

	func _init(file: String, collect_fn: Callable) -> void:
		path = file
		collect_resource = collect_fn


func _collect_boot() -> Dictionary:
	# Only scan paths and match the read-only list off-thread. Node work stays here.
	_scanner = Thread.new()
	var sources: Array[SampleSource]
	if _scanner.start(_sources.bind(list)) == OK:
		while _scanner.is_alive():
			await get_tree().process_frame
		sources = _scanner.wait_to_finish()
	else:
		sources = _sources(list)
	var found := await _collect_in_steps(sources)
	await get_tree().process_frame
	return found


## collect() of these sources, a few files in each frame.
func _collect_in_steps(sources: Array[SampleSource]) -> Dictionary:
	var found := _empty_samples()
	var seen := {}
	var shaders := 0
	for source in sources:
		var resource: Resource = await _load_threaded(source.path) if slice_boot_work else load(source.path)
		source.collect_resource.call(resource, found, seen)
		shaders = shaders + 1 if source.collect_resource == _collect_shader else BOOT_SHADERS_PER_FRAME
		if shaders >= BOOT_SHADERS_PER_FRAME or resting:
			shaders = 0
			await get_tree().process_frame
			await rested(get_tree())
	return found


func _load_threaded(path: String) -> Resource:
	if ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_request(path) != OK:
		return load(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	return ResourceLoader.load_threaded_get(path)


## Everything the list points at: "meshes" holds [Mesh, Array[Material], instancing] where
## instancing is null for a plain mesh or [use_colors, use_custom_data] for multimesh and CPU
## particle meshes; "materials" holds the loose spatial materials, "canvas" the canvas item ones
## "sprites" copies of the nodes drawn as they stand (Sprite3D and Label3D, which build their
## material inside the engine, and samples marked WHOLE_META), and "particles" copies of their GPUParticles3D nodes. live_root, when set, is
## walked as described at the top. The caller frees the copies it does not add to the tree.
static func collect(warm_list: ShaderWarmupList, live_root: Node = null) -> Dictionary:
	var found := _empty_samples()
	var seen := {}
	if live_root != null:
		_collect_live(live_root, found, seen)
	for source in _sources(warm_list):
		source.collect_resource.call(load(source.path), found, seen)
	return found


static func _empty_samples() -> Dictionary:
	return {"meshes": [], "materials": [], "canvas": [], "sprites": [], "particles": []}


static func _sources(warm_list: ShaderWarmupList) -> Array[SampleSource]:
	var tasks: Array[SampleSource] = []
	if warm_list == null:
		return tasks
	var scene_paths := Array(warm_list.scenes)
	for folder in warm_list.scene_folders:
		scene_paths.append_array(_files_in(folder, ["tscn", "scn"]))
	for path: String in scene_paths:
		if warm_list.defers(path) or not ResourceLoader.exists(path):
			continue
		tasks.append(SampleSource.new(path, _collect_scene))
	for path: String in warm_list.code_built_scripts:
		if warm_list.skips(path) or warm_list.defers(path) or not ResourceLoader.exists(path):
			continue
		tasks.append(SampleSource.new(path, _collect_script))
	var shader_paths := Array(warm_list.shader_files)
	for folder in warm_list.shader_folders:
		shader_paths.append_array(_files_in(folder, ["gdshader", "tres", "material"]))
	for path: String in shader_paths:
		if warm_list.skips(path) or warm_list.defers(path) or not ResourceLoader.exists(path):
			continue
		tasks.append(SampleSource.new(path, _collect_shader))
	return tasks


static func _collect_scene(resource: Resource, found: Dictionary, seen: Dictionary) -> void:
	var packed := resource as PackedScene
	if packed == null:
		return
	var root := packed.instantiate()
	_collect_node(root, found, seen)
	root.free()


static func _collect_script(resource: Resource, found: Dictionary, seen: Dictionary) -> void:
	var script := resource as Script
	if script == null or not script.can_instantiate():
		return
	var built: Variant = script.new()
	if not built is Node:
		return
	# Out of the tree, so it builds its meshes and materials and nothing else runs.
	built._ready()
	_collect_node(built, found, seen)
	built.free()


static func _collect_shader(resource: Resource, found: Dictionary, seen: Dictionary) -> void:
	var material := _material_from(resource, Shader.MODE_SPATIAL)
	var key := "materials"
	if material == null:
		material = _material_from(resource, Shader.MODE_CANVAS_ITEM)
		key = "canvas"
	if material != null and not seen.has(material):
		seen[material] = true
		found[key].append(material)


## The run's tree: a hidden branch and a particle node are taken as they are; what is on screen
## already compiles behind the fade and is skipped.
static func _collect_live(node: Node, found: Dictionary, seen: Dictionary) -> void:
	if node is ShaderWarmup:
		return
	if node.has_method(&"get_warmup_nodes"):
		for sample: Node in node.get_warmup_nodes():
			_collect_node(sample, found, seen)
			sample.free()
	var hidden := (node is Node3D and not (node as Node3D).visible) \
			or (node is CanvasItem and not (node as CanvasItem).visible)
	if hidden or node is GPUParticles3D or node is CPUParticles3D:
		_collect_node(node, found, seen)
		return
	for child in node.get_children():
		_collect_live(child, found, seen)


static func _collect_node(node: Node, found: Dictionary, seen: Dictionary) -> void:
	# A live node hands its samples over in _collect_live.
	if not node.is_inside_tree() and node.has_method(&"get_warmup_nodes"):
		for sample: Node in node.get_warmup_nodes():
			_collect_node(sample, found, seen)
			sample.free()
	if node is SpriteBase3D or node is Label3D or node.has_meta(WHOLE_META):
		# Without scripts, so the copy does nothing but draw.
		found["sprites"].append(node.duplicate(0))
	if node is GPUParticles3D:
		var particles := node as GPUParticles3D
		var key := [particles.process_material, particles.draw_pass_1, particles.material_override]
		if particles.process_material != null and not seen.has(key):
			seen[key] = true
			found["particles"].append(particles.duplicate(0))
	if node is CanvasItem:
		_collect_canvas(node as CanvasItem, found, seen)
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


## A canvas item's own canvas shader.
static func _collect_canvas(item: CanvasItem, found: Dictionary, seen: Dictionary) -> void:
	var material := _material_from(item.material, Shader.MODE_CANVAS_ITEM) if item.material != null else null
	if material != null and not seen.has(material):
		seen[material] = true
		found["canvas"].append(material)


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


## A material that colours from the vertex or instance colour, which particle materials do.
static func _reads_instance_color(material: Material) -> bool:
	if material is BaseMaterial3D:
		var base := material as BaseMaterial3D
		return base.vertex_color_use_as_albedo or base.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES
	if material is ShaderMaterial:
		var code := (material as ShaderMaterial).shader.code
		return code.contains("COLOR") or code.contains("INSTANCE_CUSTOM")
	return false


## A drawable material of the given shader mode (spatial or canvas item) from a shader or material
## file; null for anything else, including particle shaders, which draw another way.
static func _material_from(resource: Resource, mode: Shader.Mode) -> Material:
	if resource is Shader:
		if (resource as Shader).get_mode() != mode:
			return null
		var material := ShaderMaterial.new()
		material.shader = resource
		return material
	if resource is ShaderMaterial and (resource as ShaderMaterial).shader != null:
		return resource if (resource as ShaderMaterial).shader.get_mode() == mode else null
	if resource is BaseMaterial3D and mode == Shader.MODE_SPATIAL:
		return resource
	return null


## Reads folders and all in them ahead of _files_in, a few in each frame.
static func read_folders(tree: SceneTree, folders: Array) -> void:
	var left := folders.duplicate()
	var read := 0
	while not left.is_empty():
		var folder: String = left.pop_back()
		for name in _names_in(folder):
			if name.ends_with("/"):
				left.append(folder.path_join(name).trim_suffix("/"))
		read += 1
		if read >= FOLDERS_PER_FRAME or resting:
			read = 0
			await tree.process_frame
			await rested(tree)


## Returns once nothing rests any more.
static func rested(tree: SceneTree) -> void:
	while resting:
		await tree.process_frame


## New files came in (LevelPacks): the folders are read again.
static func forget_folders() -> void:
	_listings.clear()


static func _names_in(folder: String) -> PackedStringArray:
	if not _listings.has(folder):
		_listings[folder] = ResourceLoader.list_directory(folder)
	return _listings[folder]


## Resource paths with one of the extensions under folder and its subfolders. Goes through
## ResourceLoader so exported (remapped) files are found too.
static func _files_in(folder: String, extensions: Array) -> Array:
	var paths := []
	for name in _names_in(folder):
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
func _add_mesh(group: Node3D, mesh: Mesh, materials: Array, instancing: Variant, fade := 0.0) -> void:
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
		# Written out so the one instance has real data and bounds to draw with.
		multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		if multimesh.use_colors:
			multimesh.set_instance_color(0, Color.WHITE)
		if multimesh.use_custom_data:
			multimesh.set_instance_custom_data(0, Color(0.5, 0.5, 0.5, 0.5))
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
	instance.transparency = fade
	group.add_child(instance)


## A sprite, label or whole sample at the middle of its group, shown even if its scene hides it at first.
func _add_sprite(group: Node3D, node: Node3D) -> void:
	node.transform = Transform3D.IDENTITY
	node.visible = true
	if node is Label3D and (node as Label3D).text.is_empty():
		# With no text it draws nothing.
		(node as Label3D).text = "0123456789"
	group.add_child(node)


## A copy of a particle node emitting a few particles at the middle of its group.
func _add_particles(group: Node3D, node: GPUParticles3D) -> void:
	node.transform = Transform3D.IDENTITY
	node.visible = true
	node.amount = mini(node.amount, PARTICLE_AMOUNT)
	node.amount_ratio = 1.0
	node.one_shot = false
	node.local_coords = true
	node.visibility_aabb = AABB(Vector3.ONE * -MESH_SIZE, Vector3.ONE * MESH_SIZE * 2.0)
	node.emitting = true
	group.add_child(node)


## One small rect per canvas item material, on a layer under the screen fade.
func _add_canvas(materials: Array) -> void:
	if materials.is_empty():
		return
	var layer := _canvas_layer()
	for material: Material in materials:
		var rect := ColorRect.new()
		rect.size = Vector2(8, 8)
		rect.material = material
		layer.add_child(rect)


## Builds each of the list's UI scenes on the layer under the fade; they go with the warm-up.
func _add_ui_scenes() -> void:
	if list == null:
		return
	for path in list.ui_scenes:
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var root := packed.instantiate()
		_canvas_layer().add_child(root)
		if root.has_method(&"warm_up"):
			root.warm_up()


## Asks the run's UI parts in UI_GROUP to show what they only show later; returns them.
func _warm_ui_parts() -> Array[Node]:
	var parts: Array[Node] = []
	if live_root == null:
		return parts
	for part in get_tree().get_nodes_in_group(UI_GROUP):
		if live_root.is_ancestor_of(part):
			part.warm_up()
			parts.append(part)
	return parts


func _canvas_layer() -> CanvasLayer:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = CANVAS_LAYER
		add_child(_layer)
	return _layer
