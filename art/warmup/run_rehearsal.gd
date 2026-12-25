class_name RunRehearsal
extends RefCounted
## Plays, once, what the first fight shows the first time, while the first run is still behind its
## loading card: the fortress fading as it hides the commander (with its shadow stand-ins), a sword
## hit and a telegraph, both also in the light of a lamp, the white hit flash over a skinned model, the
## poise-break mark and a combo slash trail.
## The warm-up lists draw the same materials, yet on the web build each of these still compiled for
## a quarter to half a second the first time it showed in a fight (3.6 s for the fading fortress),
## so they are shown here for real, in the run's own world, where the run draws them.

## Frames each part stays up: the first compiles, the second makes sure it reached the screen.
const FRAMES := 2
## Opacity the fortress is faded to: anything below 1 takes the dither path.
const FADE_ALPHA := 0.5
## Metres in front of the camera where the hit, the mark and the flash sample are put.
const AHEAD := 6.0
## Reach of the lamp put on the commander.
const LAMP_RANGE := 12.0
## The flash HitReactionManager lays over a hit unit (its flash_material).
const HIT_FLASH := preload("res://art/materials/hit_flash.tres")


## Runs the rehearsal in root, the open run scene. Everything it changes is put back.
static func play(root: Node) -> void:
	if root == null or not root.is_inside_tree():
		return
	var tree := root.get_tree()
	var camera := root.get_viewport().get_camera_3d()
	var spot := Vector3.ZERO
	if camera != null:
		spot = camera.global_position - camera.global_basis.z * AHEAD
	var undo: Array[Callable] = []
	_fade_occluders(tree, undo)
	_light_dark_lamps(root, undo)
	_flash_commander(tree, undo)
	_show_poise_mark(root, spot, undo)
	var commander := tree.get_first_node_in_group(&"commander") as Node3D
	var ground := commander.global_position if commander != null else spot
	# Twice, first without a lamp at the commander: with one, all it shines on has a shader version of its own.
	for lit: bool in [false, true]:
		if lit:
			_light_commander(commander, undo)
		_play_hit(tree, ground + Vector3.UP)
		_lay_telegraphs(root, ground, undo)
		_spawn_trail(tree)
		for i in FRAMES:
			await _drawn(tree)
	await WarmupView.shaders_compiled(tree)
	for step in undo:
		step.call()


## Every occluder mesh at FADE_ALPHA with a shadow-only copy, as OcclusionManager fades them.
static func _fade_occluders(tree: SceneTree, undo: Array[Callable]) -> void:
	for occluder in tree.get_nodes_in_group(OcclusionManager.OCCLUDER_GROUP):
		for node in occluder.find_children("*", "GeometryInstance3D", true, false):
			var geo := node as GeometryInstance3D
			if not geo.is_visible_in_tree():
				continue
			DitherFade.set_alpha(geo, FADE_ALPHA)
			var proxy := _shadow_copy(geo)
			undo.append(func() -> void:
				if is_instance_valid(geo):
					DitherFade.set_alpha(geo, 1.0)
				if is_instance_valid(proxy):
					proxy.queue_free())


## Lamps that wait dark until the fight (the spawn circles light up as their wave comes) lit for a
## moment, so what they shine on has its shader version for them before the first wave.
static func _light_dark_lamps(root: Node, undo: Array[Callable]) -> void:
	for node in root.find_children("*", "Light3D", true, false):
		var lamp := node as Light3D
		if lamp is DirectionalLight3D or lamp.light_energy > 0.0 or not lamp.is_visible_in_tree():
			continue
		lamp.light_energy = 1.0
		undo.append(func() -> void:
			if is_instance_valid(lamp):
				lamp.light_energy = 0.0)


## A lamp at the commander, as the light of a blast or of a dragon's breath: on the ground, the walls and the commander it
## is a shader version of its own.
static func _light_commander(commander: Node3D, undo: Array[Callable]) -> void:
	if not is_instance_valid(commander):
		return
	var lamp := OmniLight3D.new()
	lamp.omni_range = LAMP_RANGE
	commander.add_child(lamp)
	lamp.position = Vector3.UP
	undo.append(func() -> void:
		if is_instance_valid(lamp):
			lamp.queue_free())


static func _shadow_copy(geo: GeometryInstance3D) -> MeshInstance3D:
	var source := geo as MeshInstance3D
	if source == null or source.mesh == null or source.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return null
	var proxy := MeshInstance3D.new()
	proxy.mesh = source.mesh
	proxy.skin = source.skin
	proxy.layers = source.layers
	proxy.material_override = source.material_override
	for i in source.get_surface_override_material_count():
		proxy.set_surface_override_material(i, source.get_surface_override_material(i))
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	source.add_child(proxy)
	if not source.skeleton.is_empty():
		proxy.skeleton = proxy.get_path_to(source.get_node(source.skeleton))
	return proxy


static func _play_hit(tree: SceneTree, spot: Vector3) -> void:
	for node in tree.get_nodes_in_group(ParticleBudget.GROUP):
		var hits := node as HitFxManager
		if hits != null:
			hits.play_sword(spot, Vector3.FORWARD, hits.slash, spot.y)
			return


static func _lay_telegraphs(root: Node, spot: Vector3, undo: Array[Callable]) -> void:
	for node in root.find_children("*", "Node", true, false):
		var telegraphs := node as TelegraphFxManager
		if telegraphs == null:
			continue
		telegraphs.show_samples(spot)
		undo.append(func() -> void:
			if is_instance_valid(telegraphs):
				telegraphs.clear())
		return


## The hit flash over the commander's skinned meshes, as HitReactionManager lays it on a unit.
static func _flash_commander(tree: SceneTree, undo: Array[Callable]) -> void:
	var commander := tree.get_first_node_in_group(&"commander")
	if commander == null:
		return
	var flash: Material = HIT_FLASH
	for node in commander.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.skin == null and mesh.skeleton.is_empty():
			continue
		var before := mesh.material_overlay
		mesh.material_overlay = flash
		undo.append(func() -> void:
			if is_instance_valid(mesh):
				mesh.material_overlay = before)


static func _show_poise_mark(root: Node, spot: Vector3, undo: Array[Callable]) -> void:
	var mark := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = UnitMarkers.POISE_MARK_RADIUS
	sphere.height = UnitMarkers.POISE_MARK_RADIUS * 2.0
	mark.mesh = sphere
	mark.material_override = UnitMarkers.POISE_BREAK_MATERIAL
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mark)
	mark.global_position = spot + Vector3.UP
	undo.append(mark.queue_free)


## One sword trail of the first combo swing, which fades out on its own.
static func _spawn_trail(tree: SceneTree) -> void:
	var commander := tree.get_first_node_in_group(&"commander")
	if commander == null or not commander.has_method(&"combo_trail"):
		return
	var trail: Node = commander.combo_trail()
	if trail != null:
		trail.spawn_sample()


static func _drawn(tree: SceneTree) -> void:
	await WarmupView.frame_drawn(tree)
