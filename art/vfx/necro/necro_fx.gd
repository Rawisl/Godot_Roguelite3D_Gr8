class_name NecroFx
extends RefCounted
## The kit the Necromancer's effects are built from: its colours, the low-poly meshes and the
## materials, made once and shared, and small builders for decals and particles. Looks only:
## nothing here hurts or times anything.

const INK := Color(0.08, 0.02, 0.14)
const DEEP := Color(0.3, 0.1, 0.55)
const MID := Color(0.58, 0.3, 0.95)
const LIGHT := Color(0.82, 0.68, 1.0)
const CORE := Color(0.97, 0.93, 1.0)
## The green of the souls it calls back, used only where something is raised or set free.
const SOUL := Color(0.5, 0.98, 0.72)

const GROUND_SHADER: Shader = preload("res://art/shaders/necro_ground.gdshader")
const ENERGY_SHADER: Shader = preload("res://art/shaders/necro_energy.gdshader")
const SOLID_SHADER: Shader = preload("res://art/shaders/necro_solid.gdshader")
const SKULL_PATH := "res://contents/assets/environment/battlefield_debris/skeleton_skull.res"

## Values of the ground shader's style.
const SIGIL := 0
const SWIRL := 1
const BAND := 2
const SCORCH := 3
const WHIRL := 4

## Solid palettes: light, mid, dark.
const PALETTES := {
	&"rock": [Color(0.55, 0.42, 0.68), Color(0.3, 0.19, 0.42), Color(0.13, 0.07, 0.2)],
	&"crystal": [Color(0.86, 0.72, 1.0), Color(0.58, 0.3, 0.95), Color(0.28, 0.1, 0.52)],
	&"bone": [Color(0.96, 0.92, 0.84), Color(0.72, 0.65, 0.62), Color(0.38, 0.3, 0.4)],
	&"flame": [Color(1.0, 0.96, 1.0), Color(0.8, 0.6, 1.0), Color(0.55, 0.26, 0.92)],
	&"smoke": [Color(0.4, 0.28, 0.54), Color(0.27, 0.17, 0.4), Color(0.16, 0.09, 0.27)],
	&"soul": [Color(0.88, 1.0, 0.94), Color(0.48, 0.96, 0.72), Color(0.18, 0.6, 0.5)],
	&"star": [Color(1.0, 0.98, 1.0), Color(0.86, 0.72, 1.0), Color(0.6, 0.36, 0.96)],
}

static var _meshes := {}
static var _solids := {}


static func reduce_flash() -> bool:
	return GameState.get_setting(&"reduce_flash", false) == true


static func shake(intensity: float) -> void:
	EventBus.screen_shake_requested.emit(intensity, &"necromancer")


#region Materials
## A toon solid of one palette, shared by everything that does not fade.
static func solid(palette: StringName, cracks: float = 0.0) -> ShaderMaterial:
	var key := "%s %.2f" % [palette, cracks]
	if not _solids.has(key):
		_solids[key] = new_solid(palette, cracks)
	return _solids[key]


## A toon solid of its own, for one that fades.
static func new_solid(palette: StringName, cracks: float = 0.0) -> ShaderMaterial:
	var colours: Array = PALETTES[palette]
	var material := ShaderMaterial.new()
	material.shader = SOLID_SHADER
	material.set_shader_parameter(&"color_light", colours[0])
	material.set_shader_parameter(&"color_mid", colours[1])
	material.set_shader_parameter(&"color_dark", colours[2])
	material.set_shader_parameter(&"cracks", cracks)
	return material


static func energy(params: Dictionary = {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ENERGY_SHADER
	for key: StringName in params:
		material.set_shader_parameter(key, params[key])
	return material


static func set_param(geo: GeometryInstance3D, name: StringName, value: Variant) -> void:
	var material := geo.material_override as ShaderMaterial
	if material != null:
		material.set_shader_parameter(name, value)
#endregion


#region Nodes
static func mesh_node(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## A flat decal of radius r in the given style, with a material of its own.
static func ground(style: int, radius: float, params: Dictionary = {}) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter(&"style", style)
	for key: StringName in params:
		material.set_shader_parameter(key, params[key])
	return mesh_node(plane(radius), material)


static func plane(radius: float) -> PlaneMesh:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * radius * 2.0
	return mesh


## CPU particles (the Web build has no trouble with them) of one mesh, shrinking over their life.
## They stay where they were born, unless local is set.
static func particles(mesh: Mesh, material: Material, amount: int, lifetime: float, size: float,
		local: bool = false) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	node.mesh = mesh
	node.material_override = material
	node.amount = maxi(1, amount)
	node.lifetime = lifetime
	node.local_coords = local
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gravity = Vector3.ZERO
	node.scale_amount_min = size * 0.6
	node.scale_amount_max = size
	node.scale_amount_curve = _shrink()
	node.particle_flag_rotate_y = false
	node.angle_min = -180.0
	node.angle_max = 180.0
	return node


static func _shrink() -> Curve:
	if not _meshes.has(&"shrink"):
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.6))
		curve.add_point(Vector2(0.2, 1.0))
		curve.add_point(Vector2(1.0, 0.0))
		_meshes[&"shrink"] = curve
	return _meshes[&"shrink"]


## Spreads particles from a ball of radius r.
static func from_ball(node: CPUParticles3D, r: float, speed_min: float, speed_max: float) -> CPUParticles3D:
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	node.emission_sphere_radius = r
	node.direction = Vector3.UP
	node.spread = 180.0
	node.initial_velocity_min = speed_min
	node.initial_velocity_max = speed_max
	return node


## Particles born on a ring of radius r that drift into its middle (or up, with rise).
static func from_ring(node: CPUParticles3D, r: float, inward: float, rise: float) -> CPUParticles3D:
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	node.emission_ring_axis = Vector3.UP
	node.emission_ring_radius = r
	node.emission_ring_inner_radius = r * 0.8
	node.emission_ring_height = 0.1
	node.direction = Vector3.UP
	node.spread = 0.0
	node.initial_velocity_min = rise * 0.6
	node.initial_velocity_max = rise
	node.radial_accel_min = -inward
	node.radial_accel_max = -inward * 0.7
	return node
#endregion


#region Meshes
## A small four-sided chunk, for particles and debris.
static func chunk() -> ArrayMesh:
	if not _meshes.has(&"chunk"):
		var st := _begin()
		var p := [Vector3(0.5, 0.5, 0.5), Vector3(-0.5, -0.5, 0.5), Vector3(-0.5, 0.5, -0.5), Vector3(0.5, -0.5, -0.5)]
		for face in [[0, 1, 2], [0, 3, 1], [0, 2, 3], [1, 3, 2]]:
			_tri(st, p[face[0]], p[face[1]], p[face[2]], Vector3.ZERO)
		_meshes[&"chunk"] = st.commit()
	return _meshes[&"chunk"]


## A long crystal, 1.6 tall and 0.5 wide, along Y.
static func shard() -> ArrayMesh:
	if not _meshes.has(&"shard"):
		var st := _begin()
		var ring := _circle(4, 0.25, 0.1)
		_fan(st, ring, Vector3(0, 0.9, 0), Vector3.ZERO)
		_fan(st, ring, Vector3(0, -0.7, 0), Vector3.ZERO)
		_meshes[&"shard"] = st.commit()
	return _meshes[&"shard"]


## A cone of five sides standing on its base: radius 0.5, height 1.
static func spike() -> ArrayMesh:
	if not _meshes.has(&"spike"):
		var st := _begin()
		var ring := _circle(5, 0.5, 0.0)
		var middle := Vector3(0, 0.3, 0)
		_fan(st, ring, Vector3(0, 1, 0), middle)
		_fan(st, ring, Vector3.ZERO, middle)
		_meshes[&"spike"] = st.commit()
	return _meshes[&"spike"]


## A spiked star about 1 across: four long points level, two short ones up and down.
static func star() -> ArrayMesh:
	if not _meshes.has(&"star"):
		var st := _begin()
		for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3.DOWN]:
			var length := 0.28 if axis.y != 0.0 else 0.62
			var side := Vector3.UP if axis.y == 0.0 else Vector3.RIGHT
			var other := axis.cross(side).normalized()
			var base := [side * 0.14, other * 0.14, -side * 0.14, -other * 0.14]
			for i in 4:
				var a: Vector3 = base[i]
				var b: Vector3 = base[(i + 1) % 4]
				_tri(st, a, b, axis * length, axis * 0.15)
		_meshes[&"star"] = st.commit()
	return _meshes[&"star"]


## A lumpy rock of the given radius. The same seed gives the same rock.
static func rock(radius: float, rock_seed: int = 7) -> ArrayMesh:
	var key := "rock %.2f %d" % [radius, rock_seed]
	if not _meshes.has(key):
		_meshes[key] = _lump(radius, 0.3, rock_seed)
	return _meshes[key]


## A cloud puff clump: a few faceted balls pushed together, about radius across.
static func clump(radius: float, clump_seed: int) -> ArrayMesh:
	var key := "clump %.2f %d" % [radius, clump_seed]
	if not _meshes.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = clump_seed
		var st := _begin()
		for i in 7:
			var at := Vector3.ZERO
			if i > 0:
				var angle := TAU * float(i) / 6.0 + rng.randf() * 0.5
				at = Vector3(cos(angle), rng.randf_range(-0.15, 0.2), sin(angle)) * radius * rng.randf_range(0.45, 0.68)
			var size := radius * (0.52 if i == 0 else rng.randf_range(0.24, 0.38))
			_add_ball(st, at, size, 0.62, 0.12, rng)
		_meshes[key] = st.commit()
	return _meshes[key]


## A flat crescent in the XZ plane opening toward +Z, radius 1: the sweep of a claw. UV.y runs
## along the arc.
static func crescent() -> ArrayMesh:
	if not _meshes.has(&"crescent"):
		var st := _begin()
		var steps := 18
		for i in steps:
			var k0 := float(i) / steps
			var k1 := float(i + 1) / steps
			var a0 := lerpf(-1.2, 1.2, k0)
			var a1 := lerpf(-1.2, 1.2, k1)
			var outer0 := Vector3(sin(a0), 0, cos(a0))
			var outer1 := Vector3(sin(a1), 0, cos(a1))
			var inner0 := outer0 * (1.0 - 0.42 * sin(k0 * PI))
			var inner1 := outer1 * (1.0 - 0.42 * sin(k1 * PI))
			# Wound to face up.
			for corner: Array in [[inner0, 0.0, k0], [outer1, 0.5, k1], [outer0, 0.5, k0],
					[inner0, 0.0, k0], [inner1, 0.0, k1], [outer1, 0.5, k1]]:
				st.set_uv(Vector2(corner[1], corner[2]))
				st.set_normal(Vector3.UP)
				st.add_vertex(corner[0])
		_meshes[&"crescent"] = st.commit()
	return _meshes[&"crescent"]


static func ball(segments: int, rings: int) -> SphereMesh:
	var key := "ball %d %d" % [segments, rings]
	if not _meshes.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = segments
		mesh.rings = rings
		_meshes[key] = mesh
	return _meshes[key]


static func tube(segments: int) -> CylinderMesh:
	var key := "tube %d" % segments
	if not _meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.5
		mesh.bottom_radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = segments
		mesh.rings = 1
		mesh.cap_top = false
		mesh.cap_bottom = false
		_meshes[key] = mesh
	return _meshes[key]


static func skull() -> Mesh:
	return load(SKULL_PATH) as Mesh


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## One flat face of a solid whose inside holds `middle`, wound so it shows from outside.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, middle: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.dot((a + b + c) / 3.0 - middle) > 0.0:
		var swap := b
		b = c
		c = swap
	else:
		normal = -normal
	normal = normal.normalized()
	for v: Vector3 in [a, b, c]:
		st.set_uv(Vector2.ZERO)
		st.set_normal(normal)
		st.add_vertex(v)


static func _circle(count: int, radius: float, y: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in count:
		var a := TAU * float(i) / count
		out.append(Vector3(cos(a) * radius, y, sin(a) * radius))
	return out


static func _fan(st: SurfaceTool, ring: Array[Vector3], tip: Vector3, middle: Vector3) -> void:
	for i in ring.size():
		_tri(st, ring[i], ring[(i + 1) % ring.size()], tip, middle)


static func _lump(radius: float, rough: float, lump_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = lump_seed
	var st := _begin()
	_add_ball(st, Vector3.ZERO, radius, 1.0, rough, rng)
	return st.commit()


## An icosahedron split once, each corner pushed in or out, squashed to `height` of its width.
static func _add_ball(st: SurfaceTool, at: Vector3, radius: float, height: float, rough: float,
		rng: RandomNumberGenerator) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var v: Array[Vector3] = []
	for p: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		v.append(p.normalized())
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
			[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
			[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var pushed := {}
	var corner := func(p: Vector3) -> Vector3:
		var key := p.snapped(Vector3.ONE * 0.001)
		if not pushed.has(key):
			pushed[key] = at + p * Vector3(1.0, height, 1.0) * radius * (1.0 + rng.randf_range(-rough, rough))
		return pushed[key]
	for face in faces:
		var a: Vector3 = v[face[0]]
		var b: Vector3 = v[face[1]]
		var c: Vector3 = v[face[2]]
		var ab := (a + b).normalized()
		var bc := (b + c).normalized()
		var ca := (c + a).normalized()
		for small: Array in [[a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]]:
			_tri(st, corner.call(small[0]), corner.call(small[1]), corner.call(small[2]), at)
#endregion
