class_name OuterDefences
extends Node3D
## The fieldworks at the foot of the wall: a timber palisade, and spiked frames beyond it, on both
## flanks of the gate, close in so the enemy's paths to the wall pass them by (the runner checks
## this against the navmeshes). Drawn only: nothing collides, carves the navmesh or has HP; they are
## smashed and charred as the fortress loses HP and stand again after a repair (FortressDamageFx).
## Points are in the fortress model's space, +X toward the enemy.

const WOOD := preload("res://art/materials/struct_wood.tres")
const TIP_COLOR := Color(0.76, 0.66, 0.5)
const CHAR_COLOR := Color(0.16, 0.13, 0.11)

## Lines of the palisade and of the spikes, out from the wall.
const PALISADE_X := 2.4
const SPIKES_X := 4.2
## Middle of each panel and frame on one flank; the other mirrors it. Nothing stands nearer the middle
## of the field than the units fighting at the gate.
const PALISADE_Z: Array[float] = [9.9, 11.75, 13.6, 15.45, 17.3, 19.15]
const SPIKES_Z: Array[float] = [11.0, 13.6, 16.2, 18.8]
const FALL_SECONDS := 0.45
## Degrees a panel that still stands leans once the siege has begun.
const LEAN := 11.0

var stage := 0

## Each: {node, whole, broken, breaks_at, chars_at, leans, line, flank, tween}. A node at rest is
## hidden and drawn by its flank's mesh; it shows itself only while it falls.
var _pieces: Array[Dictionary] = []
## Flank (-1 or 1) -> the one mesh that draws its pieces, a surface per material.
var _drawn: Dictionary = {}
## Line -> the dust thrown up when something of it goes down.
var _dust: Dictionary = {}
var _wood: ShaderMaterial
var _tip: ShaderMaterial
var _charred: ShaderMaterial


func build() -> void:
	_wood = WOOD.duplicate()
	_tip = _tinted(TIP_COLOR)
	_charred = _tinted(CHAR_COLOR)
	var random := RandomNumberGenerator.new()
	random.seed = 8128
	# Apart from the pieces, so a flank off the screen is culled as a whole.
	var holder := Node3D.new()
	holder.name = "Drawn"
	add_child(holder)
	for side: float in [-1.0, 1.0]:
		var drawn := MeshInstance3D.new()
		holder.add_child(drawn)
		_drawn[int(side)] = drawn
		for i in PALISADE_Z.size():
			var at := Vector3(PALISADE_X + (0.2 if i % 2 == 0 else -0.2), 0.0, side * PALISADE_Z[i])
			var breaks := 3 if i % 3 == 0 else 2
			_add_piece(at, random.randf_range(-0.12, 0.12), _palisade_mesh(random, false), _palisade_mesh(random, true),
					breaks, breaks, i % 4 == 1, "palisade%d" % int(side))
		for i in SPIKES_Z.size():
			var at := Vector3(SPIKES_X + (0.3 if i % 2 == 0 else -0.3), 0.0, side * SPIKES_Z[i])
			_add_piece(at, random.randf_range(-0.2, 0.2), _spikes_mesh(random, false), _spikes_mesh(random, true),
					2 if i % 3 == 0 else 1, 2 if i % 2 == 0 else 3, false, "spikes%d" % int(side))
	_redraw()


func set_damage(next: int) -> void:
	var worse := next > stage
	stage = next
	var moving: bool = worse and is_inside_tree() and GameState.get_setting(&"reduced_motion", false) != true
	var fallen: Dictionary = {}
	for piece in _pieces:
		var node := piece["node"] as MeshInstance3D
		var broken := stage >= int(piece["breaks_at"])
		var was_broken: bool = node.mesh == piece["broken"]
		var tween := piece["tween"] as Tween
		if tween != null:
			tween.kill()
			piece["tween"] = null
		node.rotation.z = 0.0
		node.material_override = _charred if stage >= int(piece["chars_at"]) else null
		if not broken:
			node.mesh = piece["whole"]
			if stage >= 1 and bool(piece["leans"]):
				node.rotation.z = deg_to_rad(LEAN)
			continue
		if was_broken or not moving:
			node.mesh = piece["broken"]
			continue
		# Over toward the wall, then it is wreckage.
		fallen[piece["line"]] = true
		var falling := create_tween().set_ignore_time_scale(true)
		falling.tween_property(node, "rotation:z", deg_to_rad(75.0), FALL_SECONDS).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_IN)
		falling.tween_callback(_smash.bind(piece))
		piece["tween"] = falling
	_redraw()
	for line: String in fallen:
		(_dust[line] as CPUParticles3D).restart()
	if not fallen.is_empty():
		EventBus.sfx_requested.emit(&"table_collapse", Vector3.ZERO, -1)


## How many panels and frames are wreckage.
func broken_count() -> int:
	return _pieces.filter(func(piece: Dictionary) -> bool: return stage >= int(piece["breaks_at"])).size()


func active_particles() -> int:
	var total := 0
	for burst: CPUParticles3D in _dust.values():
		if burst.emitting:
			total += burst.amount
	return total


func _smash(piece: Dictionary) -> void:
	var node := piece["node"] as MeshInstance3D
	node.rotation.z = 0.0
	node.mesh = piece["broken"]
	piece["tween"] = null
	_redraw()


## Some ten pieces in two or three surfaces instead of a draw call each, in every pass.
func _redraw() -> void:
	for flank: int in _drawn:
		var tools: Dictionary = {}  # Material -> SurfaceTool
		for piece in _pieces:
			if int(piece["flank"]) != flank:
				continue
			var node := piece["node"] as MeshInstance3D
			node.visible = piece["tween"] != null
			if node.visible:
				continue
			for surface in node.mesh.get_surface_count():
				var material := node.material_override if node.material_override != null \
						else node.mesh.surface_get_material(surface)
				if not tools.has(material):
					tools[material] = SurfaceTool.new()
				(tools[material] as SurfaceTool).append_from(node.mesh, surface, node.transform)
		var whole := ArrayMesh.new()
		for material: Material in tools:
			var tool := tools[material] as SurfaceTool
			tool.set_material(material)
			tool.commit(whole)
		(_drawn[flank] as MeshInstance3D).mesh = whole


func _add_piece(at: Vector3, yaw: float, whole: Mesh, broken: Mesh, breaks_at: int, chars_at: int,
		leans: bool, line: String) -> void:
	var node := MeshInstance3D.new()
	node.mesh = whole
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	_pieces.append({"node": node, "whole": whole, "broken": broken, "breaks_at": breaks_at,
			"chars_at": chars_at, "leans": leans, "line": line, "flank": int(signf(at.z)), "tween": null})
	if not _dust.has(line):
		_dust[line] = _dust_burst(Vector3(at.x, 0.4, at.z + signf(at.z) * 3.5))


## Sharpened logs side by side with two rails behind them, or what is left of that.
func _palisade_mesh(random: RandomNumberGenerator, broken: bool) -> Mesh:
	var wood := SurfaceTool.new()
	var tips := SurfaceTool.new()
	for i in 5:
		var z := -0.7 + i * 0.35
		var height := random.randf_range(1.25, 1.65)
		var place := Transform3D(Basis.from_euler(Vector3(random.randf_range(-0.04, 0.04), random.randf_range(0.0, TAU),
				random.randf_range(-0.04, 0.04))), Vector3(0.0, 0.0, z))
		if not broken:
			_log(wood, place * Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.5, 0.0)), 0.16, height)
			_point(tips, place * Transform3D(Basis.IDENTITY, Vector3(0.0, height + 0.17, 0.0)), 0.14, 0.34)
		elif i % 2 == 0 or random.randf() < 0.3:
			var stump := random.randf_range(0.2, 0.65)
			_log(wood, place * Transform3D(Basis.IDENTITY, Vector3(0.0, stump * 0.5, 0.0)), 0.16, stump)
			_point(tips, place * Transform3D(Basis(Vector3.BACK, random.randf_range(-0.5, 0.5)),
					Vector3(0.0, stump + 0.07, 0.0)), 0.13, 0.16)
		else:
			_lying(wood, random, Vector3(-random.randf_range(0.3, 0.8), 0.13, z), 0.14, height * 0.75)
	if broken:
		_lying(wood, random, Vector3(-0.5, 0.06, 0.0), 0.07, 1.6)
	else:
		for y: float in [0.45, 1.05]:
			var rail := BoxMesh.new()
			rail.size = Vector3(0.09, 0.14, 1.8)
			wood.append_from(rail, 0, Transform3D(Basis.IDENTITY, Vector3(-0.19, y, 0.0)))
	return _committed(wood, tips)


## A beam with stakes crossed through it, sharp at both ends, or its pieces.
func _spikes_mesh(random: RandomNumberGenerator, broken: bool) -> Mesh:
	var wood := SurfaceTool.new()
	var tips := SurfaceTool.new()
	var along := Basis(Vector3.RIGHT, PI * 0.5)
	if broken:
		_log(wood, Transform3D(Basis(Vector3.UP, random.randf_range(-0.6, 0.6)) * along, Vector3(-0.2, 0.13, 0.0)),
				0.13, 1.7)
		for i in 6:
			var at := Vector3(random.randf_range(-0.9, 0.7), 0.07, random.randf_range(-1.1, 1.1))
			_lying(wood, random, at, 0.07, random.randf_range(0.6, 1.1))
	else:
		_log(wood, Transform3D(along, Vector3(0.0, 0.58, 0.0)), 0.13, 2.3)
		for i in 5:
			var z := -0.9 + i * 0.45
			for lean: float in [-0.8, 0.8]:
				var basis := Basis(Vector3.BACK, lean)
				var middle := Vector3(0.0, 0.58, z + lean * 0.05)
				_log(wood, Transform3D(basis, middle), 0.065, 1.35)
				for end: float in [-1.0, 1.0]:
					var turned := basis if end > 0.0 else basis * Basis(Vector3.BACK, PI)
					_point(tips, Transform3D(turned, middle + basis.y * end * 0.82), 0.065, 0.3)
	return _committed(wood, tips)


func _lying(wood: SurfaceTool, random: RandomNumberGenerator, at: Vector3, radius: float, length: float) -> void:
	var basis := Basis(Vector3.UP, random.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, PI * 0.5)
	_log(wood, Transform3D(basis, at), radius, length)


func _log(tool: SurfaceTool, place: Transform3D, radius: float, length: float) -> void:
	_cylinder(tool, place, radius * 0.85, radius, length)


func _point(tool: SurfaceTool, place: Transform3D, radius: float, length: float) -> void:
	_cylinder(tool, place, 0.0, radius, length)


func _cylinder(tool: SurfaceTool, place: Transform3D, top: float, bottom: float, length: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 0
	tool.append_from(mesh, 0, place)


func _committed(wood: SurfaceTool, tips: SurfaceTool) -> Mesh:
	wood.set_material(_wood)
	var mesh := wood.commit()
	tips.set_material(_tip)
	return tips.commit(mesh)


func _tinted(color: Color) -> ShaderMaterial:
	var material := WOOD.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"albedo_color", color)
	return material


func _dust_burst(at: Vector3) -> CPUParticles3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.64, 0.53, 0.38, 0.45)
	var puff := SphereMesh.new()
	puff.radius = 0.32
	puff.height = 0.64
	puff.radial_segments = 6
	puff.rings = 3
	puff.material = material
	var dust := CPUParticles3D.new()
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 0.85
	dust.amount = 14
	dust.lifetime = 1.0
	dust.mesh = puff
	dust.position = at
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.6, 0.2, 4.5)
	dust.direction = Vector3.UP
	dust.spread = 60.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 2.0
	dust.gravity = Vector3(0.0, -0.8, 0.0)
	dust.scale_amount_min = 0.7
	dust.scale_amount_max = 1.7
	add_child(dust)
	return dust
