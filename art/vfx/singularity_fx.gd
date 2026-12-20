class_name SingularityFx
extends Node3D
## The Arcane Singularity of the Gravity Well: a black core with a white-violet event horizon in the
## middle of a composition of separate meshes. Three tilted accretion disks turn against each other,
## five orbital rings (one multimesh) of different sizes, thickness and tilt turn both ways, three
## floating rune circles and long energy ribbons spiral in, runes come off the circles and crystal
## shards and rubble fall in along curved paths, small electric arcs jump between the rings, and glowing
## motes stream in. SkillAreaFx drives it from the well's timeline: advance() gets how far the
## singularity has appeared, how far it has been gathered in (rings contract, everything speeds up
## inward), how charged it is, and how long ago it burst. At the burst the body goes: the core is a
## white point, a white-violet flash goes off, layered shock rings run out on the floor and through
## the air, sparks fly and slow scattered motes are left behind.
## Everything is in units of the core radius, so the high tier is the same shape, bigger.
##
## body is the singularity itself (hidden in the impact frame); after holds what outlives it (flash,
## shock rings, sparks, scattered motes).

const PARTICLE_AREA := 16.0

@export_group("Materials")
## The black core: opaque to what is behind it, writing depth so the disks and rings pass behind it.
@export var core_material: ShaderMaterial = preload("res://art/materials/skill_gravity_core.tres")
## The outline of the core, and with other values its halo and the burst flash.
@export var horizon_material: ShaderMaterial = preload("res://art/materials/skill_singularity_horizon.tres")
@export var disk_material: ShaderMaterial = preload("res://art/materials/skill_singularity_disk.tres")
@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_singularity_ring.tres")
@export var rune_material: ShaderMaterial = preload("res://art/materials/skill_singularity_rune.tres")
@export var glyph_material: ShaderMaterial = preload("res://art/materials/skill_singularity_glyph.tres")
@export var ribbon_material: ShaderMaterial = preload("res://art/materials/skill_singularity_ribbon.tres")
@export var shard_material: ShaderMaterial = preload("res://art/materials/skill_singularity_shard.tres")
@export var bolt_material: ShaderMaterial = preload("res://art/materials/skill_singularity_bolt.tres")
@export var wave_material: ShaderMaterial = preload("res://art/materials/skill_singularity_wave.tres")
@export var mote_material: Material = preload("res://art/materials/skill_singularity_mote.tres")

@export_group("Core")
## Size of the horizon shell and of the halo, as multiples of the core radius, and how strong each glows.
@export var horizon_scale := 1.06
@export var halo_scale := 1.9
@export var halo_scale_charged := 2.4
@export var horizon_strength := 1.0
@export var halo_strength := 0.3
## How much brighter the horizon and the halo get as the singularity is charged to a point.
@export var horizon_charge_gain := 0.9
@export var halo_charge_gain := 1.6

@export_group("Accretion disks")
## One entry per disk: outer radius (multiples of the core radius), tilt in degrees (x y z), the way it
## turns (1 or -1), and how many spiral arms it has.
@export var disk_sizes: Array[float] = [2.6, 2.1, 3.2]
@export var disk_tilts: Array[Vector3] = [Vector3(8.0, 0.0, -6.0), Vector3(40.0, 25.0, 14.0),
	Vector3(-55.0, -40.0, 22.0)]
@export var disk_dirs: Array[float] = [1.0, -1.0, 1.0]
@export var disk_arms: Array[float] = [3.0, 2.0, 4.0]
## Disks wobble about their tilt by this many degrees, so they never sit still.
@export var disk_wobble := 4.0
## How small a disk is squeezed to as the singularity is gathered, as a part of its size.
@export var disk_squeezed := 0.16

@export_group("Orbital rings")
## One entry per ring: size (multiples of the core radius), tilt in degrees, tube thickness factor, turns
## per second (the sign is the way it turns), and a small offset of its middle off the core (multiples of
## the core radius), so the set is not perfectly round. The colours tint the ring.
@export var ring_sizes: Array[float] = [1.5, 1.85, 2.25, 2.75, 3.3]
@export var ring_tilts: Array[Vector3] = [Vector3(70.0, 0.0, 10.0), Vector3(20.0, 40.0, -25.0),
	Vector3(-45.0, 15.0, 55.0), Vector3(85.0, 70.0, 0.0), Vector3(30.0, -30.0, 70.0)]
@export var ring_thickness: Array[float] = [0.7, 1.1, 0.5, 1.3, 0.8]
@export var ring_turns: Array[float] = [0.22, -0.31, 0.16, -0.12, 0.26]
@export var ring_offsets: Array[Vector3] = [Vector3(0.0, 0.1, 0.0), Vector3(0.15, -0.2, 0.1),
	Vector3(-0.1, 0.25, -0.15), Vector3(0.2, 0.1, -0.2), Vector3(-0.15, -0.1, 0.2)]
@export var ring_colors: Array[Color] = [Color(0.85, 0.5, 1.0), Color(1.0, 0.4, 0.9), Color(0.6, 0.3, 1.0),
	Color(0.9, 0.6, 1.0), Color(0.75, 0.35, 1.0)]
## Rings wobble about their tilt by this many degrees.
@export var ring_wobble := 8.0
## Each ring starts to contract this much (part of the gather) after the one before it, and the size it
## contracts to as a part of its own.
@export var ring_stagger := 0.06
@export var ring_squeezed := 0.1
## Tube radius of the unit torus, as a part of the ring radius.
@export var ring_tube := 0.03

@export_group("Rune circles")
## One entry per circle: radius (multiples of the core radius), height of its middle (the same unit),
## tilt in degrees, and turns per second. The lowest hangs just over the floor.
@export var rune_sizes: Array[float] = [2.45, 1.8, 3.3]
@export var rune_heights: Array[float] = [0.2, -0.4, -0.85]
@export var rune_tilts: Array[Vector3] = [Vector3(18.0, 0.0, 10.0), Vector3(-30.0, 20.0, -15.0),
	Vector3(3.0, 0.0, -3.0)]
@export var rune_turns: Array[float] = [0.08, -0.12, 0.05]
@export var rune_squeezed := 0.45
## Floating runes that come off the circles: how many (and on the high tier), when they let go (the
## first and the last, seconds) and how long they fall in for.
@export var glyph_count := 16
@export var glyph_high_count := 26
@export var glyph_detach_first := 0.55
@export var glyph_detach_last := 1.5
@export var glyph_fall_min := 0.9
@export var glyph_fall_max := 1.15
## Edge of a floating rune, in core radii.
@export var glyph_size := 0.34

@export_group("Energy ribbons")
## One entry per ribbon: where it starts (core radii), tilt in degrees, turns it makes on the way in, the
## way it spirals (1 or -1), its width at the start, its height at the start and how fast it turns (turns
## per second).
@export var ribbon_starts: Array[float] = [2.6, 3.0, 3.4, 2.8, 3.6]
@export var ribbon_tilts: Array[Vector3] = [Vector3(10.0, 0.0, 5.0), Vector3(-25.0, 60.0, 15.0),
	Vector3(35.0, 120.0, -20.0), Vector3(-10.0, 200.0, 25.0), Vector3(20.0, 280.0, -10.0)]
@export var ribbon_turns: Array[float] = [1.1, 0.85, 1.3, 0.9, 1.15]
@export var ribbon_dirs: Array[float] = [1.0, 1.0, 1.0, -1.0, 1.0]
@export var ribbon_widths: Array[float] = [0.34, 0.28, 0.4, 0.26, 0.32]
@export var ribbon_heights: Array[float] = [0.5, -0.3, 0.7, 0.1, -0.5]
@export var ribbon_spin := 0.12
@export var ribbon_segments := 64
## The streaks on a ribbon, the speed they flow at, and how far the ribbon is wound up per second.
@export var ribbon_streaks := 3.0
@export var ribbon_flow := 0.55
@export var ribbon_wind := 0.3
## When the ribbons start to reach in from their outer ends, and how long they take to reach the core.
@export var ribbon_start_time := 0.25
@export var ribbon_reach_time := 1.2

@export_group("Shards and electric arcs")
## Crystal shards: how many (and on the high tier), the first and last time one pops in, where it starts
## (core radii out from the middle, and up or down), its length in core radii, and when it has been
## swallowed (the first and the last, seconds).
@export var shard_count := 22
@export var shard_high_count := 34
@export var shard_spawn_first := 0.25
@export var shard_spawn_last := 0.6
@export var shard_reach_min := 1.7
@export var shard_reach_max := 3.7
@export var shard_height := 1.0
@export var shard_length_min := 0.35
@export var shard_length_max := 0.8
@export var shard_swallow_first := 1.7
@export var shard_swallow_last := 2.5
## Arcs between rings: how many (and on the high tier), seconds between two sets of jumps, the length of
## the quad they are drawn on, and the share of them that is lit at a time.
@export var arc_count := 8
@export var arc_high_count := 12
@export var arc_refresh := 0.08
@export var arc_height := 0.8
@export_range(0.0, 1.0) var arc_lit := 0.7

@export_group("Particles")
## Motes streaming in: how many, how long each lives, the sphere they start on (core radii), the pull
## in and the swirl. They reach the middle as they die.
@export var mote_count := 80
@export var mote_high_count := 130
@export var mote_life := 1.5
@export var mote_start := 3.3
@export var mote_pull := 5.6
@export var mote_swirl := 3.0
@export var mote_size_min := 0.25
@export var mote_size_max := 0.55
## Sparks at the burst, and the motes left scattered after it.
@export var spark_count := 48
@export var spark_high_count := 72
@export var scatter_count := 36
@export var scatter_high_count := 54
@export var scatter_life := 2.2

@export_group("Burst")
## The flash shell: how far it grows (core radii) in flash_time seconds, and how strong it is. With
## reduced flashing it is much dimmer.
@export var flash_size := 2.4
@export var flash_time := 0.28
@export var flash_strength := 1.3
@export var flash_strength_reduced := 0.3
## Shock rings: for each, the radius as a part of the skill's circle, the seconds it takes, and whether it
## runs on the floor (true) or stands in the air through the core. They end as rings of this thickness
## (a part of their radius).
@export var wave_radii: Array[float] = [1.15, 0.9, 0.65, 0.65, 0.5, 0.4]
@export var wave_times: Array[float] = [0.85, 1.1, 1.4, 0.55, 0.5, 0.45]
@export var wave_on_floor: Array[bool] = [true, true, true, false, false, false]
@export var wave_thickness := 0.07
## Floor rings lie this high over the floor, in metres.
@export var wave_lift := 0.07

## Layers of the singularity, to be switched off one by one in the skill lab to find which of them draws
## wrongly on a machine. A layer in this
## list is hidden. Not used in the game.
const LAYERS: Array[StringName] = [&"core", &"disks", &"rings", &"runes", &"ribbons", &"shards", &"arcs", &"motes",
	&"sparks", &"scatter", &"flash", &"waves"]
static var hidden_layers: Dictionary = {}

## 1 normal, 0 when flashing is reduced. SkillAreaFx sets it every frame.
var flicker := 1.0
var body: Node3D
var after: Node3D

var _sphere_r := 1.8
var _area_radius := 6.0
var _centre_y := 2.1
var _high := false
var _t := 0.0
var _appear := 0.0
var _ap := 0.0
var _gather := 0.0
var _ge := 0.0
var _charge := 0.0
var _since := -1.0
var _core_r := 0.001
var _body_allowed := true
var _burst := false
var _timed: Array[ShaderMaterial] = []

var _core: MeshInstance3D
var _horizon: MeshInstance3D
var _halo: MeshInstance3D
var _flash: MeshInstance3D
var _disks: Array[Dictionary] = []
var _rings: MultiMeshInstance3D
var _ring_basis: Array[Basis] = []
var _ring_pos: Array[Vector3] = []
var _ring_r: Array[float] = []
var _runes: Array[Dictionary] = []
var _glyphs: MultiMeshInstance3D
var _glyph_data: Array[Dictionary] = []
var _ribbons: Array[Dictionary] = []
var _shards: MultiMeshInstance3D
var _shard_data: Array[Dictionary] = []
var _arcs: MultiMeshInstance3D
var _arc_data: Array[Dictionary] = []
var _arc_clock := 0.0
var _waves: MultiMeshInstance3D
var _wave_data: Array[Dictionary] = []
var _motes: CPUParticles3D
var _sparks: CPUParticles3D
var _scatter: CPUParticles3D
var _motes_started := false


## Builds every part. Call once, with the node already in the tree. sphere_r is the core radius in
## metres, area_radius the skill's circle, centre_y the height of the core over the floor.
func build(sphere_r: float, area_radius: float, centre_y: float, high_tier: bool) -> void:
	_sphere_r = sphere_r
	_area_radius = area_radius
	_centre_y = centre_y
	_high = high_tier
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	after = Node3D.new()
	after.name = "After"
	add_child(after)
	_build_core()
	_build_disks()
	_build_rings()
	_build_runes()
	_build_glyphs()
	_build_ribbons()
	_build_shards()
	_build_arcs()
	_build_motes()
	_build_after()
	advance(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1.0)


## The core radius now, in metres.
func core_radius() -> float:
	return _core_r


## Shows or hides the singularity itself (the impact frame hides it); what is left after it stays.
func set_body_allowed(allowed: bool) -> void:
	_body_allowed = allowed


## The particle emitters, so the effect can count them and wait for them.
func particles() -> Array[CPUParticles3D]:
	var all: Array[CPUParticles3D] = []
	for p: CPUParticles3D in [_motes, _sparks, _scatter]:
		if p != null:
			all.append(p)
	return all


## The burst: sparks and scattered motes go off, the inflow stops.
func burst() -> void:
	if _burst:
		return
	_burst = true
	if _motes != null:
		_motes.emitting = false
	for p: CPUParticles3D in [_sparks, _scatter]:
		if p != null:
			p.visible = true
			p.restart()
			p.emitting = true


#region Build
func _mat(proto: ShaderMaterial, timed := false) -> ShaderMaterial:
	var m := proto.duplicate() as ShaderMaterial
	if timed:
		_timed.append(m)
	return m


func _mesh(parent: Node3D, mesh_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _sphere(segments: int) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = segments
	sphere.rings = int(segments * 0.5)
	return sphere


func _plane(size: float) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size
	return plane


func _multimesh(mesh: Mesh, count: int, colors: bool, custom: bool, reach: float) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3.ONE * -reach, Vector3.ONE * reach * 2.0)
	return mm


func _multimesh_node(parent: Node3D, node_name: String, mm: MultiMesh, material: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _euler(degrees: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z)))


func _build_core() -> void:
	_core = _mesh(body, "Core", _sphere(32), _mat(core_material))
	_horizon = _mesh(body, "Horizon", _sphere(48), _mat(horizon_material, true))
	var halo_mat := _mat(horizon_material, true)
	halo_mat.set_shader_parameter(&"power", 3.5)
	halo_mat.set_shader_parameter(&"outer_color", Color(0.55, 0.15, 0.95))
	halo_mat.set_shader_parameter(&"strength", halo_strength)
	_halo = _mesh(body, "Halo", _sphere(32), halo_mat)
	var flash_mat := _mat(horizon_material)
	flash_mat.set_shader_parameter(&"power", 0.9)
	flash_mat.set_shader_parameter(&"pulse_depth", 0.0)
	flash_mat.set_shader_parameter(&"outer_color", Color(0.85, 0.55, 1.0))
	_flash = _mesh(after, "Flash", _sphere(32), flash_mat)
	_flash.visible = false


func _build_disks() -> void:
	for i in disk_sizes.size():
		var pivot := Node3D.new()
		pivot.name = "DiskPivot%d" % i
		body.add_child(pivot)
		var m := _mat(disk_material, true)
		m.set_shader_parameter(&"direction", disk_dirs[i] if i < disk_dirs.size() else 1.0)
		m.set_shader_parameter(&"arms", disk_arms[i] if i < disk_arms.size() else 3.0)
		m.set_shader_parameter(&"seed", randf() * 50.0)
		_mesh(pivot, "Disk%d" % i, _plane(2.0), m)
		_disks.append({"pivot": pivot, "mat": m})


func _build_rings() -> void:
	var n := ring_sizes.size()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.0 - ring_tube * 2.0
	torus.outer_radius = 1.0
	torus.rings = 64
	torus.ring_segments = 6
	var reach: float = _sphere_r * (float(ring_sizes.max()) + 1.0) * 1.3
	var mm := _multimesh(torus, n, true, true, reach)
	for i in n:
		mm.set_instance_color(i, ring_colors[i] if i < ring_colors.size() else Color.WHITE)
		var turns: float = ring_turns[i] if i < ring_turns.size() else 0.2
		var seed_value := 0.5 + randf() * 3.5
		mm.set_instance_custom_data(i, Color(ring_thickness[i] if i < ring_thickness.size() else 1.0,
			seed_value * signf(turns), 0.0, 0.0))
		_ring_basis.append(Basis.IDENTITY)
		_ring_pos.append(Vector3.ZERO)
		_ring_r.append(0.001)
	_rings = _multimesh_node(body, "Rings", mm, _mat(ring_material, true))


func _build_runes() -> void:
	for i in rune_sizes.size():
		var pivot := Node3D.new()
		pivot.name = "RunePivot%d" % i
		body.add_child(pivot)
		var m := _mat(rune_material, true)
		m.set_shader_parameter(&"seed", randf() * 50.0)
		# 2.2 wide, so the outer line of the circle (at 1) is not cut off at the plane's edge.
		_mesh(pivot, "Rune%d" % i, _plane(2.2), m)
		_runes.append({"pivot": pivot, "mat": m, "basis": Basis.IDENTITY, "radius": 0.001, "y": 0.0})


func _build_glyphs() -> void:
	var count := glyph_high_count if _high else glyph_count
	if _runes.is_empty() or count <= 0:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := _multimesh(quad, count, false, true, _sphere_r * 8.0)
	for i in count:
		var order := (float(i) + randf()) / float(count)
		_glyph_data.append({
			"circle": [0, 2, 1, 0][i % 4] if _runes.size() >= 3 else 0,
			"angle": randf() * TAU,
			"id": float(randi() % 40),
			"detach": lerpf(glyph_detach_first, glyph_detach_last, order),
			"fall": randf_range(glyph_fall_min, glyph_fall_max),
			"size": glyph_size * randf_range(0.8, 1.25),
			"swirl": 1.0 if randf() > 0.2 else -1.0,
			"tumble": Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.0), randf_range(-1.0, 1.0)).normalized(),
			"captured": false,
			"from": Vector3.ZERO,
		})
		mm.set_instance_custom_data(i, Color(float(_glyph_data[i].id), 0.0, 0.0, 0.0))
	_glyphs = _multimesh_node(body, "Glyphs", mm, _mat(glyph_material))


func _build_ribbons() -> void:
	for i in ribbon_starts.size():
		var pivot := Node3D.new()
		pivot.name = "RibbonPivot%d" % i
		pivot.basis = _euler(ribbon_tilts[i] if i < ribbon_tilts.size() else Vector3.ZERO)
		body.add_child(pivot)
		var dir: float = ribbon_dirs[i] if i < ribbon_dirs.size() else 1.0
		var m := _mat(ribbon_material)
		m.set_shader_parameter(&"direction", dir)
		m.set_shader_parameter(&"streaks", ribbon_streaks + float(i % 3))
		var mesh := _ribbon_mesh(_sphere_r * ribbon_starts[i], _sphere_r * 0.35,
			ribbon_turns[i] if i < ribbon_turns.size() else 1.0, dir,
			_sphere_r * (ribbon_widths[i] if i < ribbon_widths.size() else 0.3),
			_sphere_r * (ribbon_heights[i] if i < ribbon_heights.size() else 0.0), randf() * TAU)
		var node := _mesh(pivot, "Ribbon%d" % i, mesh, m)
		_ribbons.append({"mesh": node, "mat": m})


## A flat band spiralling in from radius r_out to r_in over turns turns: UV.x runs along it from the
## outer end, UV.y across it. Narrower towards the core.
func _ribbon_mesh(r_out: float, r_in: float, turns: float, dir: float, width: float, height: float,
		phase: float) -> ArrayMesh:
	var segments := maxi(ribbon_segments, 4)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in segments + 1:
		var s := float(i) / float(segments)
		var r := lerpf(r_out, r_in, pow(s, 0.85))
		var th := dir * turns * TAU * pow(s, 0.9)
		var radial := Vector3(cos(th), 0.0, sin(th))
		var y := height * (1.0 - s) + sin(s * TAU + phase) * 0.1 * r_out * (1.0 - s)
		var centre := radial * r + Vector3.UP * y
		var w := width * lerpf(1.0, 0.3, s)
		verts.append(centre + radial * w * 0.5)
		verts.append(centre - radial * w * 0.5)
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(s, 0.0))
		uvs.append(Vector2(s, 1.0))
		if i < segments:
			var a := i * 2
			indices.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_shards() -> void:
	var count := shard_high_count if _high else shard_count
	if count <= 0:
		return
	# A diamond a metre tall: a sphere of four segments and two rings.
	var diamond := SphereMesh.new()
	diamond.radius = 0.5
	diamond.height = 1.0
	diamond.radial_segments = 4
	diamond.rings = 2
	var mm := _multimesh(diamond, count, true, false, _sphere_r * 6.0)
	for i in count:
		var order := (float(i) + randf()) / float(count)
		var t0 := lerpf(shard_spawn_first, shard_spawn_last, randf())
		_shard_data.append({
			"reach": _sphere_r * randf_range(shard_reach_min, shard_reach_max),
			"angle": randf() * TAU,
			"y": _sphere_r * randf_range(-shard_height, shard_height),
			"omega": randf_range(0.7, 1.5),
			"spawn": t0,
			"swallow": lerpf(shard_swallow_first, shard_swallow_last, order),
			"length": _sphere_r * randf_range(shard_length_min, shard_length_max),
			"rot": Basis(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized(),
				randf() * TAU),
			"tumble": Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0)).normalized(),
			"phase": randf() * TAU,
		})
		var shade := randf_range(0.65, 1.0)
		mm.set_instance_color(i, Color(shade, shade, shade))
	_shards = _multimesh_node(body, "Shards", mm, _mat(shard_material))


func _build_arcs() -> void:
	var count := arc_high_count if _high else arc_count
	if count <= 0 or ring_sizes.size() < 2:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := _multimesh(quad, count, false, true, _sphere_r * 8.0)
	for i in count:
		_arc_data.append({"a": 0, "b": 1, "ta": 0.0, "tb": 0.0, "seed": 0.0, "lit": 0.0})
	_arcs = _multimesh_node(body, "Arcs", mm, _mat(bolt_material))
	_pick_arcs()


func _build_motes() -> void:
	var count := mote_high_count if _high else mote_count
	if count <= 0 or not ParticleBudget.has_room(get_tree(), count, true):
		return
	_motes = _particles(body, "Motes", count, mote_life)
	_motes.one_shot = false
	_motes.explosiveness = 0.0
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_motes.emission_sphere_radius = _sphere_r * mote_start
	_motes.direction = Vector3.ZERO
	_motes.spread = 0.0
	_motes.initial_velocity_min = 0.0
	_motes.initial_velocity_max = 0.0
	# Pulled to the middle so that they get there as they die: distance = a t^2 / 2.
	var pull := 2.0 * _sphere_r * mote_start / (mote_life * mote_life)
	_motes.radial_accel_min = -pull * 0.9
	_motes.radial_accel_max = -pull * 1.1
	_motes.tangential_accel_min = mote_swirl * 0.7
	_motes.tangential_accel_max = mote_swirl * 1.3
	_motes.gravity = Vector3.ZERO
	_motes.scale_amount_min = mote_size_min
	_motes.scale_amount_max = mote_size_max
	_motes.scale_amount_curve = _curve([Vector2(0.0, 0.2), Vector2(0.2, 1.0), Vector2(0.75, 1.0), Vector2(1.0, 0.0)])
	_motes.color_ramp = _ramp([0.0, 0.15, 0.7, 1.0], [Color(0.5, 0.15, 1.0, 0.0), Color(0.6, 0.25, 1.0, 0.8),
		Color(1.0, 0.45, 0.95, 1.0), Color(1.0, 0.95, 1.0, 0.0)])


func _build_after() -> void:
	var count := spark_high_count if _high else spark_count
	if count > 0 and ParticleBudget.has_room(get_tree(), count, true):
		_sparks = _particles(after, "Sparks", count, 1.0)
		_sparks.one_shot = true
		_sparks.explosiveness = 1.0
		_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_sparks.emission_sphere_radius = _sphere_r * 0.3
		_sparks.direction = Vector3.UP
		_sparks.spread = 180.0
		_sparks.initial_velocity_min = _sphere_r * 3.5
		_sparks.initial_velocity_max = _sphere_r * 9.0
		_sparks.damping_min = 4.0
		_sparks.damping_max = 6.0
		_sparks.gravity = Vector3.ZERO
		_sparks.scale_amount_min = 0.12
		_sparks.scale_amount_max = 0.3
		_sparks.scale_amount_curve = _curve([Vector2(0.0, 1.0), Vector2(1.0, 0.0)])
		_sparks.color_ramp = _ramp([0.0, 0.25, 0.65, 1.0], [Color(1.0, 0.97, 1.0, 1.0), Color(1.0, 0.5, 0.95, 0.9),
			Color(0.6, 0.2, 1.0, 0.6), Color(0.35, 0.08, 0.8, 0.0)])
	var scatter := scatter_high_count if _high else scatter_count
	if scatter > 0 and ParticleBudget.has_room(get_tree(), scatter, true):
		_scatter = _particles(after, "Scatter", scatter, scatter_life)
		_scatter.one_shot = true
		_scatter.explosiveness = 0.5
		_scatter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_scatter.emission_sphere_radius = _sphere_r * 0.8
		_scatter.direction = Vector3.UP
		_scatter.spread = 180.0
		_scatter.initial_velocity_min = _sphere_r * 0.5
		_scatter.initial_velocity_max = _sphere_r * 2.4
		_scatter.damping_min = 1.2
		_scatter.damping_max = 2.0
		_scatter.gravity = Vector3(0.0, 0.25, 0.0)
		_scatter.scale_amount_min = 0.1
		_scatter.scale_amount_max = 0.24
		_scatter.scale_amount_curve = _curve([Vector2(0.0, 0.3), Vector2(0.15, 1.0), Vector2(1.0, 0.0)])
		_scatter.color_ramp = _ramp([0.0, 0.3, 1.0], [Color(0.95, 0.6, 1.0, 0.9), Color(0.6, 0.22, 1.0, 0.6),
			Color(0.35, 0.1, 0.75, 0.0)])
	var plane := _plane(2.0)
	var mm := _multimesh(plane, wave_radii.size(), false, true, _area_radius * 1.5)
	for i in wave_radii.size():
		var floor_ring: bool = wave_on_floor[i] if i < wave_on_floor.size() else true
		var basis := Basis.IDENTITY
		var pos := Vector3(0.0, -_centre_y + wave_lift, 0.0)
		if not floor_ring:
			basis = Basis(Vector3.UP, float(i) * 1.05) * Basis(Vector3.RIGHT, PI * 0.5)
			pos = Vector3.ZERO
		_wave_data.append({"basis": basis, "pos": pos, "radius": _area_radius * wave_radii[i],
			"time": wave_times[i] if i < wave_times.size() else 1.0})
	_waves = _multimesh_node(after, "ShockRings", mm, _mat(wave_material))


func _particles(parent: Node3D, node_name: String, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	# Hidden until it starts: a particle buffer that has never been filled can hold anything, and on some
	# graphics cards it is drawn as big stray quads.
	p.visible = false
	# Local: the mote shader billboards round the particle position, which the Compatibility renderer
	# only gets right in the emitter's own space.
	p.local_coords = true
	var quad := QuadMesh.new()
	quad.material = mote_material
	p.mesh = quad
	p.visibility_aabb = AABB(Vector3.ONE * -PARTICLE_AREA, Vector3.ONE * PARTICLE_AREA * 2.0)
	parent.add_child(p)
	return p


static func _curve(points: Array[Vector2]) -> Curve:
	var curve := Curve.new()
	for point in points:
		curve.add_point(point)
	return curve


static func _ramp(offsets: Array[float], colors: Array[Color]) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(offsets)
	ramp.colors = PackedColorArray(colors)
	return ramp
#endregion


#region Paths
## Where something that spirals in is at time t, from the middle: it starts radius r0 out at angle a0 and
## height y0 and turns at omega radians a second, from t0 drifts in slowly and then faster and faster
## (accel is how sharply) until it reaches the middle at swallow. bob lifts it up and down.
static func spiral(r0: float, a0: float, y0: float, omega: float, t0: float, swallow: float, t: float,
		bob := 0.0, accel := 2.4) -> Vector3:
	var span := maxf(swallow - t0, 0.001)
	var q := swallow_q(t0, swallow, t, accel)
	var r := r0 * (1.0 - q)
	var ang := a0 + omega * (t - t0) + omega * 2.0 * q * span
	var y := lerpf(y0 + bob, 0.0, pow(q, 1.3))
	return Vector3(cos(ang) * r, y, sin(ang) * r)


## How far in (0 to 1) something that is swallowed at swallow, and starts to fall in at t0, is at t.
static func swallow_q(t0: float, swallow: float, t: float, accel := 2.4) -> float:
	return pow(clampf((t - t0) / maxf(swallow - t0, 0.001), 0.0, 1.0), accel)
#endregion


#region Advance
## Moves the whole singularity to time t (game seconds). appear: 0 to 1 as it pops in. gather: 0 to 1
## as it is gathered in. charge: 0 to 1 up to the burst. core_scale: the core's size as a part of its full
## radius. since_burst: seconds since the burst, negative before it.
func advance(t: float, delta: float, appear: float, gather: float, charge: float, core_scale: float,
		since_burst: float) -> void:
	_t = t
	_appear = clampf(appear, 0.0, 1.0)
	_ap = smoothstep(0.0, 1.0, _appear)
	_gather = clampf(gather, 0.0, 1.0)
	_ge = pow(_gather, 2.2)
	_charge = clampf(charge, 0.0, 1.0)
	_since = since_burst
	_core_r = maxf(_sphere_r * core_scale, 0.001)
	body.visible = _body_allowed and since_burst < 0.12
	for m in _timed:
		m.set_shader_parameter(&"game_time", t)
		m.set_shader_parameter(&"flicker", flicker)
	if body.visible:
		_advance_core()
		_advance_disks()
		_advance_rings()
		_advance_runes()
		_advance_glyphs()
		_advance_ribbons()
		_advance_shards()
		_advance_arcs(delta)
		_advance_motes()
	_advance_after()
	_apply_layers()


func _apply_layers() -> void:
	var off := func(layer: StringName) -> bool: return hidden_layers.has(layer)
	_core.visible = not off.call(&"core")
	_horizon.visible = _core.visible
	_halo.visible = _core.visible
	for d: Dictionary in _disks:
		(d.pivot as Node3D).visible = not off.call(&"disks")
	_rings.visible = not off.call(&"rings")
	for r: Dictionary in _runes:
		(r.pivot as Node3D).visible = not off.call(&"runes")
	if _glyphs != null:
		_glyphs.visible = not off.call(&"runes")
	for rb: Dictionary in _ribbons:
		(rb.mesh as Node3D).visible = not off.call(&"ribbons")
	if _shards != null:
		_shards.visible = not off.call(&"shards")
	if _arcs != null:
		_arcs.visible = not off.call(&"arcs")
	if _motes != null:
		_motes.visible = _motes_started and not off.call(&"motes")
	if _sparks != null:
		_sparks.visible = _burst and not off.call(&"sparks")
	if _scatter != null:
		_scatter.visible = _burst and not off.call(&"scatter")
	_flash.visible = _flash.visible and not off.call(&"flash")
	_waves.visible = not off.call(&"waves")


func _advance_core() -> void:
	var charge := pow(_charge, 1.5)
	_core.scale = Vector3.ONE * _core_r
	_horizon.scale = Vector3.ONE * _core_r * horizon_scale
	(_horizon.material_override as ShaderMaterial).set_shader_parameter(&"fade",
		_ap * horizon_strength * (1.0 + horizon_charge_gain * charge))
	_halo.scale = Vector3.ONE * _core_r * lerpf(halo_scale, halo_scale_charged, _charge)
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"fade",
		_ap * (1.0 + halo_charge_gain * pow(_charge, 2.5)))


func _advance_disks() -> void:
	for i in _disks.size():
		var d: Dictionary = _disks[i]
		var pivot: Node3D = d.pivot
		var size := _sphere_r * disk_sizes[i] * lerpf(1.0, disk_squeezed, _ge) * _ap
		var wobble := Vector3(sin(_t * 0.9 + float(i) * 2.1), 0.0, cos(_t * 0.7 + float(i) * 1.3)) * deg_to_rad(disk_wobble)
		var tilt: Vector3 = disk_tilts[i] if i < disk_tilts.size() else Vector3.ZERO
		var basis := Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(tilt.y), deg_to_rad(tilt.z)) + wobble)
		pivot.basis = basis.scaled(Vector3.ONE * maxf(size, 0.001))
		(d.mat as ShaderMaterial).set_shader_parameter(&"fade", _ap * (1.0 + _charge * 0.3))


func _advance_rings() -> void:
	var mm := _rings.multimesh
	var n := ring_sizes.size()
	var span := maxf(1.0 - ring_stagger * float(n - 1), 0.2)
	for i in n:
		var local_g := clampf((_gather - ring_stagger * float(i)) / span, 0.0, 1.0)
		var contract := lerpf(1.0, ring_squeezed, local_g * local_g)
		var ring_ap := smoothstep(0.0, 1.0, clampf(_appear * 1.5 - 0.12 * float(i), 0.0, 1.0))
		var radius := _sphere_r * ring_sizes[i] * contract * ring_ap
		var tilt: Vector3 = ring_tilts[i] if i < ring_tilts.size() else Vector3.ZERO
		var wobble := Vector3(sin(_t * 0.8 + float(i) * 1.7), 0.0, cos(_t * 0.6 + float(i) * 2.3)) * deg_to_rad(ring_wobble)
		var turns: float = ring_turns[i] if i < ring_turns.size() else 0.2
		var spin := turns * TAU * (_t + 1.8 * local_g * local_g)
		var basis := Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(tilt.y), deg_to_rad(tilt.z)) + wobble) \
			* Basis(Vector3.UP, spin)
		var offset: Vector3 = (ring_offsets[i] if i < ring_offsets.size() else Vector3.ZERO) * _sphere_r * contract
		_ring_basis[i] = basis
		_ring_pos[i] = offset
		_ring_r[i] = maxf(radius, 0.001)
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * _ring_r[i]), offset))
	(_rings.material_override as ShaderMaterial).set_shader_parameter(&"fade", 1.0 + 0.3 * _charge)


func _advance_runes() -> void:
	for i in _runes.size():
		var r: Dictionary = _runes[i]
		var pivot: Node3D = r.pivot
		var radius := _sphere_r * rune_sizes[i] * lerpf(1.0, rune_squeezed, _ge) * _ap
		var height := _sphere_r * rune_heights[i] * lerpf(1.0, 0.3, _ge)
		var tilt: Vector3 = rune_tilts[i] if i < rune_tilts.size() else Vector3.ZERO
		var wobble := Vector3(sin(_t * 0.5 + float(i) * 2.9), 0.0, cos(_t * 0.4 + float(i) * 1.1)) * deg_to_rad(2.0)
		var turns: float = rune_turns[i] if i < rune_turns.size() else 0.05
		var basis := Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(tilt.y), deg_to_rad(tilt.z)) + wobble) \
			* Basis(Vector3.UP, turns * TAU * _t)
		r.basis = basis
		r.radius = maxf(radius, 0.001)
		r.y = height
		pivot.transform = Transform3D(basis.scaled(Vector3.ONE * r.radius), Vector3(0.0, height, 0.0))
		(r.mat as ShaderMaterial).set_shader_parameter(&"fade", _ap * (1.0 - smoothstep(0.55, 1.0, _gather)))


## Where the point at angle a of rune circle i is, at fraction of its radius (the band of runes is at
## about 0.92).
func _rune_point(i: int, a: float, fraction: float) -> Vector3:
	var r: Dictionary = _runes[i]
	var local := Vector3(cos(a), 0.0, sin(a)) * float(r.radius) * fraction
	return Vector3(0.0, float(r.y), 0.0) + (r.basis as Basis) * local


func _advance_glyphs() -> void:
	if _glyphs == null:
		return
	var mm := _glyphs.multimesh
	var face := Basis(Vector3.RIGHT, -PI * 0.5)
	for i in _glyph_data.size():
		var g: Dictionary = _glyph_data[i]
		var circle: int = g.circle
		var detach: float = g.detach
		var size: float = _sphere_r * float(g.size)
		var alpha := _ap
		var pos := Vector3.ZERO
		var basis: Basis = (_runes[circle].basis as Basis) * face
		if _t < detach:
			pos = _rune_point(circle, float(g.angle), 0.92)
		else:
			if not g.captured:
				g.captured = true
				g.from = _rune_point(circle, float(g.angle), 0.92)
			var u := clampf((_t - detach) / float(g.fall), 0.0, 1.0)
			var q := pow(u, 2.2)
			var from: Vector3 = g.from
			var swing := Basis(Vector3.UP, float(g.swirl) * TAU * 0.8 * u * (1.0 + u))
			pos = swing * (from * (1.0 - q))
			basis = Basis(g.tumble, u * 5.0) * basis
			size *= 1.0 - smoothstep(0.75, 1.0, q)
			alpha = 1.0 - smoothstep(0.8, 1.0, q)
		if _since >= 0.0 or size < 0.001:
			size = 0.001
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * size), pos))
		mm.set_instance_custom_data(i, Color(float(g.id), alpha, 0.0, 0.0))


func _advance_ribbons() -> void:
	for i in _ribbons.size():
		var rb: Dictionary = _ribbons[i]
		var node: MeshInstance3D = rb.mesh
		var m: ShaderMaterial = rb.mat
		var reach := clampf((_t - ribbon_start_time - 0.08 * float(i)) / maxf(ribbon_reach_time, 0.01), 0.0, 1.0)
		var scale_now := lerpf(1.0, 0.15, _ge) * smoothstep(0.0, 1.0, clampf(_appear * 2.0, 0.0, 1.0))
		var dir: float = ribbon_dirs[i] if i < ribbon_dirs.size() else 1.0
		node.basis = Basis(Vector3.UP, dir * ribbon_spin * TAU * (_t + 1.5 * _ge)).scaled(Vector3.ONE * maxf(scale_now, 0.001))
		m.set_shader_parameter(&"grow", smoothstep(0.0, 1.0, reach) * 1.05)
		m.set_shader_parameter(&"wind", (_t + 1.2 * _ge) * ribbon_wind)
		m.set_shader_parameter(&"flow", (_t + 1.5 * _ge) * ribbon_flow)
		m.set_shader_parameter(&"fade", _ap * (1.0 - smoothstep(0.65, 1.0, _gather)) * (1.0 + _charge * 0.6))


func _advance_shards() -> void:
	if _shards == null:
		return
	var mm := _shards.multimesh
	for i in _shard_data.size():
		var s: Dictionary = _shard_data[i]
		var spawn: float = s.spawn
		var swallow: float = s.swallow
		var t0 := spawn + 0.2
		var pop := smoothstep(0.0, 1.0, clampf((_t - spawn) / 0.25, 0.0, 1.0))
		var bob := sin(_t * 1.6 + float(s.phase)) * _sphere_r * 0.12 * pop
		var pos := spiral(float(s.reach), float(s.angle), float(s.y), float(s.omega), t0, swallow, _t, bob)
		var q := swallow_q(t0, swallow, _t)
		var length := float(s.length) * pop * (1.0 - smoothstep(0.7, 1.0, q))
		if _since >= 0.0 or length < 0.001:
			length = 0.001
		var turned := (s.rot as Basis).rotated(s.tumble, (_t - spawn) * 0.9 * (1.0 + 3.0 * q))
		mm.set_instance_transform(i, Transform3D(turned.scaled(Vector3(0.28, 1.0, 0.28) * length), pos))


## Picks new ends for every arc: a point on one ring and a point on another.
func _pick_arcs() -> void:
	var n := ring_sizes.size()
	for a: Dictionary in _arc_data:
		var first := randi() % n
		var second := (first + 1 + randi() % (n - 1)) % n
		a.a = first
		a.b = second
		a.ta = randf() * TAU
		a.tb = randf() * TAU
		a.seed = randf() * 40.0
		a.lit = 1.0 if randf() < arc_lit else 0.0


func _advance_arcs(delta: float) -> void:
	if _arcs == null:
		return
	_arc_clock += delta
	if _arc_clock >= arc_refresh * (1.0 if flicker > 0.0 else 4.0):
		_arc_clock = 0.0
		_pick_arcs()
	var mm := _arcs.multimesh
	var camera := get_viewport().get_camera_3d()
	var view := Vector3(0.0, -0.7, -0.7)
	if camera != null:
		view = -camera.global_basis.z
	var strength := smoothstep(0.4, 0.8, _appear) * (0.6 + 0.8 * _charge) * (1.0 if flicker > 0.0 else 0.5)
	for i in _arc_data.size():
		var a: Dictionary = _arc_data[i]
		var from := _ring_pos[a.a] + _ring_basis[a.a] * (Vector3(cos(a.ta), 0.0, sin(a.ta)) * _ring_r[a.a])
		var to := _ring_pos[a.b] + _ring_basis[a.b] * (Vector3(cos(a.tb), 0.0, sin(a.tb)) * _ring_r[a.b])
		var along := to - from
		var length := along.length()
		var lit := float(a.lit) * strength
		if length < 0.2 or lit <= 0.0:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), from))
			mm.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
			continue
		var x_axis := along / length
		var y_axis := x_axis.cross(view).normalized()
		var z_axis := x_axis.cross(y_axis).normalized()
		var basis := Basis(x_axis * length, y_axis * arc_height, z_axis)
		mm.set_instance_transform(i, Transform3D(basis, (from + to) * 0.5))
		mm.set_instance_custom_data(i, Color(float(a.seed), lit, 0.0, 0.0))


func _advance_motes() -> void:
	if _motes == null:
		return
	var on := _appear > 0.05 and _charge < 0.8 and not _burst
	if on and not _motes_started:
		_motes_started = true
		_motes.visible = true
	_motes.emitting = on


func _advance_after() -> void:
	# The flash shell: ready as the singularity is charged to a point, then it blows out.
	var k := 0.0
	var size := _core_r * 2.4
	if _since < 0.0:
		k = smoothstep(0.88, 1.0, _charge)
	else:
		var u := clampf(_since / maxf(flash_time, 0.01), 0.0, 1.0)
		k = 1.0 - u
		size = lerpf(_core_r * 2.4, _sphere_r * flash_size, 1.0 - pow(1.0 - u, 3.0))
	_flash.visible = k > 0.001
	_flash.scale = Vector3.ONE * maxf(size, 0.001)
	(_flash.material_override as ShaderMaterial).set_shader_parameter(&"fade",
		k * (flash_strength if flicker > 0.0 else flash_strength_reduced))
	var mm := _waves.multimesh
	for i in _wave_data.size():
		var w: Dictionary = _wave_data[i]
		var u := clampf(_since / maxf(float(w.time), 0.01), 0.0, 1.0) if _since >= 0.0 else 0.0
		var progress := 1.0 - pow(1.0 - u, 2.4)
		var radius := float(w.radius) if _since >= 0.0 and u < 1.0 else 0.001
		mm.set_instance_transform(i, Transform3D((w.basis as Basis).scaled(Vector3.ONE * radius), w.pos))
		mm.set_instance_custom_data(i, Color(progress, wave_thickness * lerpf(1.0, 1.8, progress), 0.0, 0.0))
#endregion
