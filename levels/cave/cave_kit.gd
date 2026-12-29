@tool
## Used by path, not class_name, so the scene opens without a fresh class cache.
extends Node3D
## Shared building blocks of the underground map: low-poly meshes made in code, the KayKit props
## redrawn with the game's toon shader, and the list of glow spots the rock shader paints. The
## scenery, the camp and the rings extend this; what they build is not saved into the scene.

const TOON := preload("res://art/shaders/toon.gdshader")
const ROCK := preload("res://levels/cave/cave_rock.gdshader")
## The random numbers of cell_noise.gdshaderinc, for every shader of the cave that includes it.
const CELL_NOISE := preload("res://art/textures/cell_noise.png")
const GRAIN := preload("res://levels/arena_blockout/textures/ground_dirt_albedo_height.png")
const STONE_TEXTURE := preload("res://contents/assets/environment/stone/Textures/T_Stone.png")
const STONE_DIR := "res://contents/assets/environment/stone/Fbx/"
const SOFT_DOT := preload("res://art/materials/soft_dot.tres")
## CC0 models by Kay Lousberg, see CREDITS.md.
const KIT_DIR := "res://contents/assets/environment/kaykit_cave/"
const EXTRA_DIR := "res://contents/assets/environment/cave_quaternius/"

const VIOLET := Color(0.2, 0.544, 1.0)
const MAGENTA := Color(0.25, 0.478, 0.95)
const AMBER := Color(1.0, 0.6, 0.18)
const TIMBER := Color(0.34, 0.22, 0.16)
const ROPE := Color(0.46, 0.36, 0.22)
const IRON := Color(0.2, 0.232, 0.26)
const BONE := Color(0.56, 0.594, 0.66)

## World rectangle of the glow map.
const GLOW_RECT := Rect2(-56.0, -56.0, 112.0, 112.0)
const GLOW_PIXELS_PER_METRE := 4.0
## Visual layer of the wide rock. Its light is painted, so the lamps leave it out: one mesh only
## takes a few lights.
const GROUND_LAYER := 1 << 1

## Spots of light on the rock: {at: Vector2 (x, z), radius, color, strength}.
var glows: Array[Dictionary] = []
## Materials that paint those spots; the map gives them the glow map once everything is built.
var rock_materials: Array[ShaderMaterial] = []
var rng := RandomNumberGenerator.new()
## What the toon shader cools its shadows toward, and the colour the models are washed with.
var shadow_tint := Color(0.18, 0.29, 0.42)
var prop_tint := Color(0.86, 0.8, 0.9)
## Whether prisms get a floor too, for a level seen from below.
var closed := false

var _materials := {}
var _stone_meshes := {}


func glow(at: Vector3, radius: float, color: Color, strength: float) -> void:
	glows.append({"at": Vector2(at.x, at.z), "radius": radius, "color": color, "strength": strength})


## Bakes the parts' glow spots into one texture and hands it to their rock materials.
static func paint_glows(parts: Array) -> void:
	var size := Vector2i(GLOW_RECT.size * GLOW_PIXELS_PER_METRE)
	var pixels := PackedFloat32Array()
	pixels.resize(size.x * size.y * 3)
	for part in parts:
		for spot: Dictionary in part.glows:
			var centre: Vector2 = (spot.at - GLOW_RECT.position) * GLOW_PIXELS_PER_METRE
			var radius: float = spot.radius * GLOW_PIXELS_PER_METRE
			var color: Color = spot.color.srgb_to_linear() * float(spot.strength)
			for y in range(maxi(int(centre.y - radius), 0), mini(int(centre.y + radius) + 1, size.y)):
				for x in range(maxi(int(centre.x - radius), 0), mini(int(centre.x + radius) + 1, size.x)):
					var reach := 1.0 - Vector2(x + 0.5, y + 0.5).distance_to(centre) / radius
					if reach <= 0.0:
						continue
					var index := (y * size.x + x) * 3
					pixels[index] += color.r * reach * reach
					pixels[index + 1] += color.g * reach * reach
					pixels[index + 2] += color.b * reach * reach
	var image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBF, pixels.to_byte_array())
	image.convert(Image.FORMAT_RGBH)
	var glow_map := ImageTexture.create_from_image(image)
	for part in parts:
		for material: ShaderMaterial in part.rock_materials:
			material.set_shader_parameter(&"glow_map", glow_map)
			material.set_shader_parameter(&"glow_rect",
					Vector4(GLOW_RECT.position.x, GLOW_RECT.position.y, GLOW_RECT.size.x, GLOW_RECT.size.y))


# Materials

## Cel-shaded colour, like the rest of the game's props.
func toon(color: Color, rim := 0.0, texture: Texture2D = null) -> ShaderMaterial:
	# Shades a step apart share a material, so their meshes can be joined.
	color = Color(snappedf(color.r, 0.04), snappedf(color.g, 0.04), snappedf(color.b, 0.04), color.a)
	var key := [color, rim, texture]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = TOON
		if texture != null:
			material.set_shader_parameter(&"albedo_texture", texture)
		material.set_shader_parameter(&"albedo_color", color)
		material.set_shader_parameter(&"bands", 2)
		material.set_shader_parameter(&"shadow_tint", shadow_tint)
		material.set_shader_parameter(&"light_strength", 0.8)
		material.set_shader_parameter(&"ambient_strength", 0.7)
		material.set_shader_parameter(&"rim_strength", rim)
		material.set_shader_parameter(&"rim_width", 0.35)
		_materials[key] = material
	return _materials[key]


## A surface that shines by itself.
func shine(color: Color, energy := 1.0) -> StandardMaterial3D:
	var key := ["shine", color, energy]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color.darkened(0.35)
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = energy
		material.roughness = 0.4
		_materials[key] = material
	return _materials[key]


func rock(trail_band := Vector2.ZERO, seal_radius := 0.0) -> ShaderMaterial:
	var key := ["rock", trail_band, seal_radius]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = ROCK
		material.set_shader_parameter(&"grain_map", GRAIN)
		material.set_shader_parameter(&"cell_noise", CELL_NOISE)
		material.set_shader_parameter(&"trail_band", trail_band)
		material.set_shader_parameter(&"seal_radius", seal_radius)
		_materials[key] = material
		rock_materials.append(material)
	return _materials[key]


# Rock shapes

## One triangle wound so its front looks toward facing.
func _tri(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.0000001:
		return
	if normal.dot(facing) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	surface.set_normal(normal.normalized())
	for point: Vector3 in [a, b, c]:
		surface.set_uv(Vector2(point.x + point.z, point.y) * 0.25)
		surface.add_vertex(point)


## A cliff face hanging from the top edge a-b down to a lower, pulled-in edge.
func _cliff(surface: SurfaceTool, a: Vector3, b: Vector3, a_in: Vector3, b_in: Vector3, facing: Vector3) -> void:
	_tri(surface, a, b, b_in, facing)
	_tri(surface, a, b_in, a_in, facing)


## Irregular but repeatable wobble along an edge, in metres.
func wobble(t: float, seed_value: float) -> float:
	return 0.22 * sin(t * 1.9 + seed_value) + 0.16 * sin(t * 4.3 + seed_value * 2.7) + 0.09 * sin(t * 9.1 + seed_value * 5.1)


## A flat-topped rock over an outline (x, z), its sides hanging depth metres and drawing in toward
## the middle as they go down.
func slab(outline: PackedVector2Array, depth: float, taper: float, material: Material, at := Vector3.ZERO,
		parent: Node3D = self) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := Vector2.ZERO
	for point in outline:
		middle += point / outline.size()
	var indices := Geometry2D.triangulate_polygon(outline)
	for i in range(0, indices.size(), 3):
		var p := outline[indices[i]]
		var q := outline[indices[i + 1]]
		var r := outline[indices[i + 2]]
		_tri(surface, Vector3(p.x, 0.0, p.y), Vector3(q.x, 0.0, q.y), Vector3(r.x, 0.0, r.y), Vector3.UP)
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		var out := ((p + q) * 0.5 - middle).normalized()
		var facing := Vector3(out.x, 0.0, out.y)
		var mid_p := middle.lerp(p, 1.0 - taper * 0.3)
		var mid_q := middle.lerp(q, 1.0 - taper * 0.3)
		var low_p := middle.lerp(p, 1.0 - taper)
		var low_q := middle.lerp(q, 1.0 - taper)
		var top_p := Vector3(p.x, 0.0, p.y)
		var top_q := Vector3(q.x, 0.0, q.y)
		var half_p := Vector3(mid_p.x, -depth * (0.4 + 0.12 * sin(i * 2.3)), mid_p.y)
		var half_q := Vector3(mid_q.x, -depth * (0.4 + 0.12 * sin((i + 1) % outline.size() * 2.3)), mid_q.y)
		_cliff(surface, top_p, top_q, half_p, half_q, facing)
		_cliff(surface, half_p, half_q, Vector3(low_p.x, -depth * (1.0 + 0.2 * sin(i * 3.7)), low_p.y),
				Vector3(low_q.x, -depth * (1.0 + 0.2 * sin((i + 1) % outline.size() * 3.7)), low_q.y), facing)
	return add(surface.commit(), material, Transform3D(Basis(), at), parent)


## A rough disc outline, for pillars and the camp's rock.
func round_outline(radius: float, sides: int, roughness: float, seed_value: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		var angle := TAU * i / sides
		points.append(Vector2.from_angle(angle) * (radius + wobble(angle * radius * 0.5, seed_value) * roughness))
	return points


# Props

func add(mesh: Mesh, material: Material, transform_in: Transform3D, parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = transform_in
	parent.add_child(node)
	return node


func box(size: Vector3, at: Vector3, material: Material, yaw := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(mesh, material, Transform3D(Basis(Vector3.UP, yaw), at), parent)


## A ring of sides standing on at: radius bottom to radius top over height, then a point tip above
## it (0 leaves a flat cap).
func post(sides: int, bottom: float, top: float, height: float, at: Vector3, material: Material,
		tip := 0.0, parent: Node3D = self) -> MeshInstance3D:
	return add(prism(sides, bottom, top, height, tip), material, Transform3D(Basis(), at), parent)


func prism(sides: int, bottom: float, top: float, height: float, tip := 0.0) -> ArrayMesh:
	var key := ["prism", sides, bottom, top, height, tip]
	if _materials.has(key):
		return _materials[key]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex := Vector3(0.0, height + tip, 0.0)
	for i in sides:
		var a := Vector2.from_angle(TAU * i / sides)
		var b := Vector2.from_angle(TAU * (i + 1) / sides)
		var low_a := Vector3(a.x * bottom, 0.0, a.y * bottom)
		var low_b := Vector3(b.x * bottom, 0.0, b.y * bottom)
		var high_a := Vector3(a.x * top, height, a.y * top)
		var high_b := Vector3(b.x * top, height, b.y * top)
		var facing := Vector3(a.x + b.x, 0.0, a.y + b.y)
		_tri(surface, low_a, low_b, high_b, facing)
		_tri(surface, low_a, high_b, high_a, facing)
		_tri(surface, high_a, high_b, apex, facing + Vector3.UP)
		if closed:
			_tri(surface, low_a, low_b, Vector3.ZERO, Vector3.DOWN)
	var mesh := surface.commit()
	_materials[key] = mesh
	return mesh


## A tapering six-sided rod from one point to another: logs, ropes, beams, ribs.
func rod(from: Vector3, to: Vector3, start: float, end: float, material: Material, parent: Node3D = self, sides := 6) -> void:
	var length := from.distance_to(to)
	if length < 0.01:
		return
	var up := (to - from) / length
	var side := up.cross(Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
	var turn := Basis(side, up, side.cross(up))
	add(prism(sides, start, end, length), material, Transform3D(turn, from), parent)


## A KayKit prop ("dungeon/barrel_large"), drawn with the toon shader over its own atlas.
func kit(id: String, at: Vector3, size := 1.0, yaw := 0.0, parent: Node3D = self,
		tint := Color.TRANSPARENT) -> Node3D:
	var path := KIT_DIR + id + ".gltf.glb"
	for ending: String in [".gltf", ".glb"]:
		if not ResourceLoader.exists(path):
			path = KIT_DIR + id + ending
	return _prop(path, at, size, yaw, parent, prop_tint if tint.a == 0.0 else tint)


## One of Quaternius's models ("egg", "tentacle"), drawn like the kit's. lit, when given, is worn by
## every mesh of it in place of its own colours.
func extra(id: String, at: Vector3, size := 1.0, yaw := 0.0, parent: Node3D = self,
		lit: Material = null) -> Node3D:
	var holder := _prop(EXTRA_DIR + id + ".glb", at, size, yaw, parent, prop_tint)
	if lit != null:
		for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(surface, lit)
	return holder


func _prop(path: String, at: Vector3, size: float, yaw: float, parent: Node3D, tint: Color) -> Node3D:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for mesh: MeshInstance3D in meshes:
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if source != null:
				var own := source.albedo_color
				# A pink stone among the models: the cave is blue.
				if own.h >= 0.665 and own.h <= 0.95 and own.s > 0.12:
					own = Color.from_hsv(clampf(0.6 + (own.h - 0.76) * 0.25, 0.565, 0.64), own.s, own.v, own.a)
				mesh.set_surface_override_material(surface, toon(tint * own, 0.08, source.albedo_texture))
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	holder.add_child(model)
	parent.add_child(holder)
	return holder


## One of the pack's stones, resized to width by height metres and sunk a little.
func stone(id: String, at: Vector3, width: float, height: float, material: Material, yaw := 0.0,
		parent: Node3D = self) -> void:
	if not _stone_meshes.has(id):
		var scene := (load(STONE_DIR + id + ".fbx") as PackedScene).instantiate()
		var found := scene.find_children("*", "MeshInstance3D", true, false)
		var instance: MeshInstance3D = scene if scene is MeshInstance3D else found[0]
		var local := Transform3D()
		var node: Node = instance
		while node != null:
			if node is Node3D:
				local = (node as Node3D).transform * local
			node = node.get_parent()
		_stone_meshes[id] = {"mesh": instance.mesh, "local": local, "bounds": local * instance.mesh.get_aabb()}
		scene.free()
	var entry: Dictionary = _stone_meshes[id]
	var bounds: AABB = entry.bounds
	var factor := Vector3(width / maxf(bounds.size.x, 0.01), height / maxf(bounds.size.y, 0.01),
			width / maxf(bounds.size.z, 0.01))
	var place := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(factor), at + Vector3.DOWN * height * 0.08)
	add(entry.mesh, material, place * (entry.local as Transform3D), parent)


## Joins the still meshes under `root` into one per material and `cell` metres of ground: fewer draw
## calls, and each mesh stays small enough for the lamps near it. Only toon and plain materials are
## joined; the other shaders (flames, swirls) work in their own mesh's space.
func join(root: Node3D, cell_size: float) -> void:
	var joined := {}
	var parts: Array[Node] = []
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if range(part.mesh.get_surface_count()).all(func(i: int) -> bool:
				var material := part.get_active_material(i)
				return material is BaseMaterial3D or (material is ShaderMaterial and (material as ShaderMaterial).shader == TOON)):
			parts.append(part)
	for part: MeshInstance3D in parts:
		var place := part.transform
		var up: Node = part.get_parent()
		while up != root:
			if up is Node3D:
				place = (up as Node3D).transform * place
			up = up.get_parent()
		var turn := place.basis.inverse().transposed()
		var cell := Vector2i((Vector2(place.origin.x, place.origin.z) / cell_size).floor())
		for surface in part.mesh.get_surface_count():
			var key := [part.get_active_material(surface), cell]
			if not joined.has(key):
				joined[key] = {"points": PackedVector3Array(), "normals": PackedVector3Array(),
						"uvs": PackedVector2Array(), "order": PackedInt32Array()}
			var into: Dictionary = joined[key]
			var arrays := part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
			var order: Variant = arrays[Mesh.ARRAY_INDEX]
			var first: int = into.points.size()
			for i in points.size():
				into.points.append(place * points[i])
				into.normals.append((turn * normals[i]).normalized())
				into.uvs.append(uvs[i] if uvs != null else Vector2.ZERO)
			if order == null:
				for i in points.size():
					into.order.append(first + i)
			else:
				for i: int in order:
					into.order.append(first + i)
	# Children first: freeing a mesh frees what hangs under it.
	parts.reverse()
	for part in parts:
		part.free()
	for key: Array in joined:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = joined[key].points
		arrays[Mesh.ARRAY_NORMAL] = joined[key].normals
		arrays[Mesh.ARRAY_TEX_UV] = joined[key].uvs
		arrays[Mesh.ARRAY_INDEX] = joined[key].order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = key[0]
		root.add_child(node)


## Ground already taken by a prop, as (x, z, radius). Shared by the scripts that dress one field, so
## nothing is set down into something else.
var taken: Array[Vector3] = []


## True when nothing has taken the ground within radius of at.
func is_free(at: Vector3, radius: float) -> bool:
	for spot in taken:
		if Vector2(at.x - spot.x, at.z - spot.y).length() < radius + spot.z:
			return false
	return true


## Takes that ground; false, and nothing taken, when some of it is already.
func claim(at: Vector3, radius: float) -> bool:
	if not is_free(at, radius):
		return false
	taken.append(Vector3(at.x, at.z, radius))
	return true


## Everything added since child number `first` made into one mesh, a surface per material: the stall
## picker of the quarter takes one mesh to be the building (its outline, beacon and click).
func one_building(first: int, name_of: String) -> void:
	var holder := Node3D.new()
	holder.name = name_of + "Parts"
	add_child(holder)
	for child: Node in get_children().slice(first):
		if child != holder and not child is CollisionObject3D and not child is Light3D \
				and not child is CPUParticles3D and child.find_children("*", "Skeleton3D", true, false).is_empty():
			remove_child(child)
			holder.add_child(child)
	join(holder, 100000.0)
	var mesh := ArrayMesh.new()
	for part: Node in holder.get_children():
		var piece := part as MeshInstance3D
		# What join() left alone (flames) stays as it is.
		if piece == null or piece.material_override == null or not piece.transform.is_equal_approx(Transform3D()) \
				or (piece.material_override is ShaderMaterial and (piece.material_override as ShaderMaterial).shader != TOON):
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (piece.mesh as ArrayMesh).surface_get_arrays(0))
		mesh.surface_set_material(mesh.get_surface_count() - 1, piece.material_override)
		piece.free()
	var building := MeshInstance3D.new()
	building.name = name_of
	building.mesh = mesh
	holder.add_child(building)


## A cluster of crystals leaning out from one spot, with its pool of light.
func crystals(at: Vector3, size: float, color := VIOLET, strength := 1.0) -> void:
	var material := shine(color, 1.25)
	var count := rng.randi_range(4, 6)
	for i in count:
		var main := i == 0
		var height := size * (1.6 if main else rng.randf_range(0.55, 1.1))
		var width := size * (0.3 if main else rng.randf_range(0.14, 0.22))
		var heading := rng.randf() * TAU
		var lean := 0.06 if main else rng.randf_range(0.3, 0.75)
		var turn := Basis(Vector3(cos(heading), 0.0, sin(heading)), lean)
		var offset := Vector3(sin(heading), 0.0, -cos(heading)) * (0.0 if main else size * 0.34)
		add(prism(6, width * 0.75, width, height * 0.72, height * 0.28), material,
				Transform3D(turn, at + offset + Vector3.DOWN * 0.1))
	glow(at, 2.2 + size * 2.2, color, 0.5 * strength)


func lamp(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.3
	light.light_cull_mask &= ~GROUND_LAYER
	add_child(light)
	return light


## Slow specks in a box: cave dust, or sparks over a fire. Round and soft: a square reads as a mistake.
func motes(at: Vector3, extents: Vector3, count: int, color: Color, rise: float, size := 0.07) -> void:
	var particles := CPUParticles3D.new()
	var quad := QuadMesh.new()
	# A soft dot looks smaller than its quad.
	quad.size = Vector2.ONE * size * 1.3
	var material := StandardMaterial3D.new()
	material.albedo_texture = SOFT_DOT
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.albedo_color = color
	quad.material = material
	particles.mesh = quad
	particles.amount = count
	particles.lifetime = 7.0
	particles.preprocess = 7.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = extents
	particles.direction = Vector3.UP
	particles.spread = 40.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = rise * 0.4
	particles.initial_velocity_max = rise
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.3, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	particles.scale_amount_curve = fade
	particles.position = at
	add_child(particles)


## A solid box on the world layer, for the preview walk.
func block(size: Vector3, at: Vector3, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	body.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	body.add_child(shape)
	add_child(body)
