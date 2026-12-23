extends RefCounted
## The pieces a cave boss's armour break throws about, each boss's from what it is made of: the cave's
## stones, the crystals and iron on its own body, wedges of the shield it carries, lengths of chain,
## skulls in soul fire. Every entry is one mesh with its material, centred and scaled to its size.

const Growth := preload("res://levels/cave/enemies/fx/growth.gdshader")
const ChainFx := preload("res://levels/cave/enemies/chain_fx.gd")
const TOON := preload("res://art/shaders/toon.gdshader")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const STONES := "res://contents/assets/environment/stone/Fbx/Stone_lit_%03d.fbx"
const SKULL := "res://contents/assets/environment/kaykit_cave/halloween/skull.gltf"
const BONE := "res://contents/assets/environment/kaykit_cave/halloween/bone_A.gltf"
const GROWTHS := "res://levels/cave/enemies/growths/%s.res"
## The wedges a shield breaks into.
const WEDGES := 5

static var _scenes: Dictionary = {}
static var _made: Dictionary = {}


## One piece: a node whose own scale and turn are free, over a mesh centred on it and longest metres.
static func node(entry: Dictionary) -> Node3D:
	var holder := Node3D.new()
	var shape := MeshInstance3D.new()
	var mesh := entry.mesh as Mesh
	var box: AABB = Transform3D(entry.basis as Basis, Vector3.ZERO) * mesh.get_aabb()
	var factor: float = entry.longest / maxf(box.get_longest_axis_size(), 0.001)
	var basis := (entry.basis as Basis).scaled(Vector3.ONE * factor)
	shape.mesh = mesh
	shape.material_override = entry.material
	shape.transform = Transform3D(basis, -(basis * mesh.get_aabb().get_center()))
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(shape)
	return holder


## The pieces of style's break, taking what they can from boss. A piece is picked by going round the
## list, so entries listed twice come up twice as often.
static func kit(style: StringName, boss: Node3D, color: Color) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match style:
		&"golem":
			_stones(out, [3, 5, 7, 12], _stone(Color("5d7882"), color, 0.3), 0.75)
			_stones(out, [1, 8], _stone(Color("39494f"), color, 0.55), 0.45)
		&"crystal":
			for i in 2:
				_growths(out, "crystal", color, 1.5, 0.85)
			_stones(out, [3, 7], _stone(Color("2a3c5e"), color, 0.5), 0.5)
		&"abyss":
			_growths(out, "abyss", color, 1.4, 0.8)
			_stones(out, [1, 3, 5, 7, 8, 12], _stone(Color("241d36"), color, 0.6), 0.65)
		&"jailer":
			var chain := {"mesh": _chain(), "material": _iron(color), "basis": Basis(), "longest": 0.95}
			for i in 4:
				out.append(chain)
			_growths(out, "jailer", color, 0.9, 0.75)
		&"shield":
			_wedges(out, boss, 0.9)
			_growths(out, "shield", color, 0.9, 0.6)
		&"priest":
			var skull := _scene_entry(SKULL, 0.55)
			var bone := _scene_entry(BONE, 0.55)
			if not skull.is_empty():
				skull.wisp = true
				out.append(skull)
				out.append(skull)
			if not bone.is_empty():
				out.append(bone)
	if out.is_empty():
		_stones(out, [3, 5, 7, 12], _stone(Color("5d7882"), color, 0.3), 0.7)
	if out.is_empty():
		# Nothing of the kit loaded: still something to throw, so no break indexes an empty list.
		out.append({"mesh": Fx.spike_mesh(), "basis": Basis(), "material": _stone(Color("5d7882"), color, 0.3),
				"longest": 0.7})
	return out


static func _stones(out: Array[Dictionary], ids: Array, material: Material, longest: float) -> void:
	for id: int in ids:
		var entry := _scene_entry(STONES % id, longest)
		if not entry.is_empty():
			entry.material = material
			out.append(entry)


## The first mesh of a model, with the turn and size it has there; its own material.
static func _scene_entry(path: String, longest: float) -> Dictionary:
	if not _scenes.has(path):
		var found := {}
		var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
		if packed != null:
			var scene := packed.instantiate()
			var meshes := scene.find_children("*", "MeshInstance3D", true, false)
			if scene is MeshInstance3D:
				meshes.push_front(scene)
			var shape := meshes[0] as MeshInstance3D if not meshes.is_empty() else null
			if shape != null and shape.mesh != null and shape.mesh.get_surface_count() > 0:
				var basis := Basis()
				var at: Node = shape
				while at is Node3D:
					basis = (at as Node3D).basis * basis
					at = at.get_parent()
				var material: Material = shape.material_override
				if material == null:
					material = shape.mesh.surface_get_material(0)
				found = {"mesh": shape.mesh, "material": material, "basis": basis}
			scene.free()
		_scenes[path] = found
	if (_scenes[path] as Dictionary).is_empty():
		return {}
	var entry: Dictionary = (_scenes[path] as Dictionary).duplicate()
	entry.longest = longest
	return entry


## The cast's toon stone, a little of the boss's light in it.
static func _stone(albedo: Color, glow: Color, energy: float) -> ShaderMaterial:
	var key := ["stone", albedo, glow, energy]
	if not _made.has(key):
		var material := ShaderMaterial.new()
		material.shader = TOON
		material.set_shader_parameter(&"albedo_color", albedo)
		material.set_shader_parameter(&"rim_strength", 0.35)
		material.set_shader_parameter(&"glow", glow)
		material.set_shader_parameter(&"glow_energy", energy)
		_made[key] = material
	return _made[key]


## What grows on a boss's body, lit as there but brighter: its crystals or its iron.
static func _growths(out: Array[Dictionary], variant: String, color: Color, glow: float, longest: float) -> void:
	var path := GROWTHS % variant
	if not ResourceLoader.exists(path):
		return
	var key := ["growth", glow]
	if not _made.has(key):
		var material := ShaderMaterial.new()
		material.shader = Growth
		material.set_shader_parameter(&"glow", glow)
		_made[key] = material
	var growth := load(path)
	var meshes: Variant = growth.get(&"meshes") if growth != null else null
	if not meshes is Array:
		return
	for mesh: Mesh in meshes:
		# The small studs would read as crumbs.
		if mesh.get_aabb().get_longest_axis_size() > 0.3:
			out.append({"mesh": mesh, "material": _made[key], "basis": Basis(), "longest": longest})


## Three links holding one another, the middle one turned across the two others.
static func _chain() -> ArrayMesh:
	if _made.has("chain"):
		return _made["chain"]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for link in 3:
		var across := Vector3.RIGHT if link % 2 == 0 else Vector3.UP
		var centre := Vector3(0.0, 0.0, (link - 1) * 0.34)
		var path: Array[Vector3] = []
		for i in 17:
			var a := TAU * i / 16.0
			# A ring pulled long along the chain.
			var along := sin(a) * 0.14 + 0.09 * signf(snappedf(sin(a), 0.01))
			path.append(centre + across * cos(a) * 0.13 + Vector3.BACK * along)
		ChainFx._tube(tool, path, 0.045, 0.045)
	tool.generate_normals()
	_made["chain"] = tool.commit()
	return _made["chain"]


static func _iron(glow: Color) -> StandardMaterial3D:
	var key := ["iron", glow]
	if not _made.has(key):
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color(0.46, 0.45, 0.5)
		iron.metallic = 0.7
		iron.roughness = 0.4
		iron.cull_mode = BaseMaterial3D.CULL_DISABLED
		iron.emission_enabled = true
		iron.emission = glow
		iron.emission_energy_multiplier = 0.3
		_made[key] = iron
	return _made[key]


## The shield in the boss's hand, cut into wedges from its middle.
static func _wedges(out: Array[Dictionary], boss: Node3D, longest: float) -> void:
	var found := boss.find_children("*Shield*", "MeshInstance3D", true, false)
	if found.is_empty():
		return
	var shape := found[0] as MeshInstance3D
	var material: Material = shape.material_override
	if material == null:
		material = shape.mesh.surface_get_material(0)
	var key := ["wedges", shape.mesh]
	if not _made.has(key):
		_made[key] = _cut(shape.mesh)
	for wedge: ArrayMesh in _made[key]:
		out.append({"mesh": wedge, "material": material, "basis": Basis(), "longest": longest})


## Each triangle of mesh goes to the wedge its middle lies in, seen from the front.
static func _cut(mesh: Mesh) -> Array:
	var centre := mesh.get_aabb().get_center()
	var tools: Array[SurfaceTool] = []
	var used: Array[int] = []
	for i in WEDGES:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(tool)
		used.append(0)
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var index := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			index = arrays[Mesh.ARRAY_INDEX]
		if index.is_empty():
			index = PackedInt32Array(range(points.size()))
		for t in range(0, index.size() - 2, 3):
			var middle := (points[index[t]] + points[index[t + 1]] + points[index[t + 2]]) / 3.0 - centre
			var wedge := int((atan2(middle.y, middle.x) / TAU + 0.5) * WEDGES) % WEDGES
			for k in 3:
				var v := index[t + k]
				if not normals.is_empty():
					tools[wedge].set_normal(normals[v])
				if not uvs.is_empty():
					tools[wedge].set_uv(uvs[v])
				tools[wedge].add_vertex(points[v])
			used[wedge] += 1
	var out := []
	for i in WEDGES:
		if used[i] > 0:
			out.append(tools[i].commit())
	return out
