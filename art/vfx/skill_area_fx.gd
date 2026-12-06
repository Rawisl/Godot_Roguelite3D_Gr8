class_name SkillAreaFx
extends Node
## Visuals of the area skills that reuse the slam and Whirlwind looks. SkillFxManager makes one as
## its child and hands it these casts:
## - Ground Pound: the Bulwark slam (contact flash, air rush, dust) round the commander in the
##   colours of the equipped sword, with cracks in darker shades of the floor under the stomp, and
##   small blocks of that floor thrown out round it, in its colour; the high tier throws the blocks higher and
##   farther and puffs thicker dust
## - Vortex Pull: a dark disc with a bold rim fades in on the floor growing out to the radius, and a half-sphere
##   field fades in growing out from its centre, both reaching full size together; wind streaks
##   inside fly straight in at the caster near the end, and both shrink back to the centre as they
##   fade out;
##   the high tier adds a flash at the centre when the pull ends
## - Gravity Well: a black sphere high over the cast point with arcs in the sword's colours turning
##   round it, over the same disc as Vortex Pull. Rubble of the floor rises round it and bobs in
##   the air while the sphere squeezes down and shakes; the sphere bursts back out under a white
##   impact frame (sharp black spikes and ink rays from a white centre, the rubble flying far out
##   and the caster in black),
##   then pops out with a flash and the slam's pressure wave on the floor, with big dust clouds
##   rolling out in the floor colour
## Every effect runs on game time (follows x2 / x3, holds while paused), reduced flashing turns
## the flashes, white heads and the impact frame off, and dust, rocks and rubble are skipped over
## the particle budget while the effect itself still plays.
# TODO(kiezroth): when skills carry their rarity tier, pass the tier from skill_cast in
# SkillFxManager to these play functions instead of always the low tier.

const SLAM_SCENE := preload("res://art/vfx/boss_slam.tscn")
## Shader colour parameters read, in this order, to find the colour of a floor material.
const FLOOR_COLOR_PARAMS: Array[StringName] = [&"albedo_color", &"albedo", &"base_color", &"color"]

@export_group("Materials")
## Lit cubes that take their colour from the particle colour.
@export var block_material: Material = preload("res://art/materials/skill_ground_block.tres")
@export var circle_material: ShaderMaterial = preload("res://art/materials/skill_pull_circle.tres")
@export var dome_material: ShaderMaterial = preload("res://art/materials/skill_pull_dome.tres")
@export var streak_material: Material = preload("res://art/materials/skill_wind_streak.tres")
@export var well_core_material: ShaderMaterial = preload("res://art/materials/skill_gravity_core.tres")
@export var well_arc_material: ShaderMaterial = preload("res://art/materials/skill_gravity_arc.tres")
## Billowing dust puffs of the burst (the slam's dust); their colour comes from the floor.
@export var well_dust_material: Material = preload("res://art/materials/boss_slam_dust.tres")
## Impact frame: the white screen, and the black every shape left on it is drawn in.
@export var impact_screen_material: ShaderMaterial = preload("res://art/materials/skill_impact_screen.tres")
@export var impact_silhouette_material: Material = preload("res://art/materials/skill_impact_silhouette.tres")

@export_group("Ground Pound")
## Seconds the cracks stay; the whole slam is timed to this.
@export var pound_lifetime := 2.0
## High tier: dust puff size multiplier.
@export var pound_high_dust_scale := 1.45

@export_group("Ground Blocks")
## Blocks of floor thrown out by Ground Pound, and their edge length range in metres.
@export var block_count := 40
@export var block_size_min := 0.12
@export var block_size_max := 0.3
## Seconds a block flies before it shrinks away.
@export var block_lifetime := 0.9
## How far the blocks land as a part of the radius, and how high they hop (metres), per tier.
@export var block_reach := 0.75
@export var block_hop := 0.9
@export var block_high_reach := 0.95
@export var block_high_hop := 1.5
## Shades round the floor colour: how much darker and lighter the blocks get.
@export_range(0.0, 1.0) var block_dark := 0.3
@export_range(0.0, 1.0) var block_light := 0.15
## Cracks of Ground Pound in shades of the floor: how much darker their edge, the halo round them
## and their core are than the floor colour.
@export_range(0.0, 1.0) var crack_edge_dark := 0.55
@export_range(0.0, 1.0) var crack_halo_dark := 0.7
@export_range(0.0, 1.0) var crack_core_dark := 0.88
## Used when no floor mesh with a colour is found under the stomp.
@export var block_fallback_color := Color(0.42, 0.38, 0.33)

@export_group("Vortex Pull")
## The circle grows out from circle_start_scale to full size over pull_grow_time while it fades
## in; the field starts growing pull_dome_delay later and reaches full size at the same moment.
@export var pull_grow_time := 1.0
@export var pull_dome_delay := 0.5
@export var pull_circle_start_scale := 0.3
## Seconds at full size, then the shrink: both go back to pull_end_scale of their size while they
## fade out, ending at pull_time from the cast.
@export var pull_hold_time := 1.5
@export var pull_time := 3.0
@export var pull_end_scale := 0.1
## Height of the field as a part of its radius.
@export var pull_dome_height := 0.6
## Height above the floor the circle lies at, and where on the caster the streaks fly to.
@export var pull_circle_lift := 0.03
@export var pull_target_height := 0.9
## Wind streaks: seconds from the cast when they start flying in (they stop at pull_time), how
## many are on screen, seconds each flies, its length and thickness in metres.
@export var pull_streak_start := 2.0
@export var pull_streak_count := 48
@export var pull_streak_lifetime := 0.28
@export var pull_streak_length := 0.8
@export var pull_streak_width := 0.03
## High tier: size of the centre flash in metres at radius 3.
@export var pull_flash_diameter := 0.9

@export_group("Gravity Well")
## Timeline of the well, in seconds from the cast. The whole effect ends at well_time.
@export var well_time := 3.0
## The sphere: its full radius in metres and the height of its centre over the cast point.
@export var well_sphere_radius := 3.0
@export var well_height := 3.3
## High tier: the sphere, its height, the arcs and the rubble are this much bigger.
@export var well_high_scale := 1.3
## It pops in at well_pop_in from well_pop_scale of its size and reaches full size at well_full.
@export var well_pop_in := 0.25
@export var well_pop_scale := 0.15
@export var well_full := 0.5
## It squeezes down to well_squeeze_scale of its size between these two times, then shakes.
@export var well_squeeze_start := 1.5
@export var well_squeeze_end := 2.0
@export var well_squeeze_scale := 0.25
## How far the squeezed sphere shakes, in metres.
@export var well_shake := 0.22
## It bursts back out to well_burst_scale between these two times, then pops out over well_pop_out.
@export var well_burst_start := 2.5
@export var well_burst_end := 2.7
@export var well_burst_scale := 0.6
@export var well_pop_out := 0.1
## Arcs round the sphere: their tilt (degrees, x y z), size (part of the sphere radius), lit
## length (part of the way round) and turn speed factor, one entry per arc.
@export var well_arc_tilts: Array[Vector3] = [Vector3(15.0, 0.0, 10.0), Vector3(150.0, 30.0, 40.0),
	Vector3(75.0, -20.0, -25.0)]
@export var well_arc_sizes: Array[float] = [1.12, 1.2, 1.28]
@export var well_arc_lengths: Array[float] = [0.32, 0.22, 0.27]
@export var well_arc_speeds: Array[float] = [1.0, 1.3, 0.8]
## Thickness of an arc as a part of the sphere radius.
@export var well_arc_thickness := 0.06
## Turns per second of the arcs: slow while the sphere pops in, fast once it is full, fastest
## once it is squeezed.
@export var well_arc_spin_slow := 0.4
@export var well_arc_spin_fast := 1.6
@export var well_arc_spin_squeezed := 3.0
## The circle on the floor: it fades in growing from well_circle_start_scale of its radius (a
## quarter of its area) to full by well_full, closes in between well_squeeze_end and
## well_circle_closed to the squeezed sphere plus well_circle_margin metres, and fades out from
## well_circle_fade.
@export var well_circle_start_scale := 0.5
@export var well_circle_closed := 2.3
@export var well_circle_margin := 1.0
@export var well_circle_fade := 2.75
## Rubble of the floor: how many pieces and their edge length range in metres.
@export var well_debris_count := 10
@export var well_high_debris_count := 20
@export var well_debris_size_min := 0.9
@export var well_debris_size_max := 1.7
## Each piece rises off the floor as the circle reaches it, by well_full, to a height between
## the bottom and the top of the sphere, never inside it (well_debris_clear of the sphere radius
## at least from its centre). Then it bobs up and down, well_hover_bob metres at well_hover_rate
## times a second, turning slowly, until the impact frame.
@export var well_debris_clear := 1.2
@export var well_hover_bob := 0.3
@export var well_hover_rate := 0.7
@export var well_hover_turn := 0.6
## While the sphere squeezes (well_squeeze_start to well_squeeze_end) each piece is drawn in
## along its own line from the sphere's centre, well_hover_gather of the way to a tight shell
## well_gather_gap metres off the squeezed sphere, so the pieces bunch up round it; they keep
## bobbing there and never touch it.
@export_range(0.0, 1.0) var well_hover_gather := 0.8
@export var well_gather_gap := 0.4
## Burst, from well_impact_start: each piece flies straight away from the sphere's centre to a
## random part (from well_burst_reach_min) of well_burst_reach metres in well_burst_time
## seconds, fast at first, with its height change cut to well_burst_lift, falling as it goes.
@export var well_burst_reach := 40.0
@export var well_burst_time := 0.6
@export var well_burst_lift := 0.5
@export var well_burst_gravity := 9.8
@export var well_burst_reach_min := 0.6
## Impact frame: the screen flashes white with the sphere, its rubble and the caster in black
## between these two times. Reduced flashing skips it.
@export var well_impact_start := 2.5
@export var well_impact_end := 2.75
## The explosion when the sphere pops out: a flash and the slam's pressure wave in the sword's colours.
@export var well_flash_diameter := 1.6
## Radius of the slam's pressure wave, and its lifetime: the whole slam timeline scales with
## that, so at 1.5 the wave reaches its radius about 0.28 s after the burst.
@export var well_wave_radius := 25.0
@export var well_wave_lifetime := 1.5
## Big dust clouds of the burst: how many, seconds they last, their size (part of the circle
## radius) and how far out they roll (part of the circle radius, reached after well_dust_roll s).
## Their colour is the floor colour lightened by well_dust_light, at most well_dust_alpha opaque.
@export var well_dust_count := 6
@export var well_dust_hold := 2.0
@export var well_dust_size := 2.0
@export var well_dust_reach := 0.8
@export var well_dust_roll := 0.6
@export_range(0.0, 1.0) var well_dust_light := 0.25
@export var well_dust_alpha := 0.7


var _effects: Array[Dictionary] = []
var _floor_colors: Dictionary = {}  # Material -> Color, or null when it has none
var _flicker := 1.0


func _ready() -> void:
	add_to_group(ParticleBudget.GROUP)
	_flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.run_started.connect(clear)


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key != &"reduce_flash":
		return
	_flicker = 0.0 if value == true else 1.0
	for fx in _effects:
		for slam: BossSlam in fx.slams:
			slam.set_flicker(_flicker)


#region Ground Pound
func play_ground_pound(origin: Vector3, radius: float, palette: SkillPalette, high_tier := false) -> void:
	var fx := _new_effect(&"ground_pound", high_tier)
	var floor_color := floor_color_at(origin)
	var slam := _spawn_slam(origin, radius, palette, _pound_setup.bind(high_tier))
	slam.set_crack_colors(floor_color.darkened(crack_edge_dark), floor_color.darkened(crack_halo_dark),
		floor_color.darkened(crack_core_dark))
	fx.slams.append(slam)
	var blocks := _ground_blocks(origin, radius, high_tier, floor_color)
	if blocks != null:
		fx.particles.append(blocks)
	_effects.append(fx)


## The floor blocks replace the slam's rock chips.
func _pound_setup(s: BossSlam, high_tier: bool) -> void:
	s.total_lifetime = pound_lifetime
	s.show_rocks = false
	if high_tier:
		s.dust_size_scale = pound_high_dust_scale


## Blocks of the floor at origin thrown out in a ring and falling back, in shades of the floor colour.
func _ground_blocks(origin: Vector3, radius: float, high_tier: bool, floor_color: Color) -> CPUParticles3D:
	if block_count <= 0 or not ParticleBudget.has_room(get_tree(), block_count, true):
		return null
	var p := CPUParticles3D.new()
	p.name = "GroundBlocks"
	p.amount = block_count
	p.lifetime = block_lifetime
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = block_material
	p.mesh = box
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius * 0.25
	p.emission_ring_inner_radius = 0.0
	p.emission_ring_height = 0.0
	# Out and up: the flight time to land is about twice the time to the top of the hop.
	var hop := block_high_hop if high_tier else block_hop
	var reach := (block_high_reach if high_tier else block_reach) * radius
	var gravity := 2.0 * hop / pow(block_lifetime * 0.45, 2.0)
	var up_speed := sqrt(2.0 * gravity * hop)
	var flight := 2.0 * up_speed / gravity
	var out_speed := (reach - radius * 0.25) / maxf(flight, 0.001)
	p.direction = Vector3.UP
	p.spread = rad_to_deg(atan2(out_speed, up_speed))
	p.flatness = 0.0
	p.gravity = Vector3(0.0, -gravity, 0.0)
	var speed := Vector2(out_speed, up_speed).length()
	p.initial_velocity_min = speed * 0.7
	p.initial_velocity_max = speed
	p.particle_flag_rotate_y = true
	p.angle_max = 360.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = block_size_min
	p.scale_amount_max = block_size_max
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.75, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	var shades := Gradient.new()
	shades.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	shades.colors = PackedColorArray([floor_color.darkened(block_dark), floor_color,
		floor_color.lightened(block_light)])
	p.color_initial_ramp = shades
	add_child(p)
	p.global_position = origin + Vector3.UP * 0.1
	p.emitting = true
	return p


## Colour of the floor material under at: the top mesh below at whose material has an albedo
## colour (and an albedo texture, averaged), block_fallback_color when there is none.
func floor_color_at(at: Vector3) -> Color:
	var world := get_viewport().find_world_3d() if get_viewport() != null else null
	if world == null:
		return block_fallback_color
	var best: GeometryInstance3D = null
	var best_top := -INF
	for id in RenderingServer.instances_cull_ray(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.0, world.scenario):
		var node := instance_from_id(id) as MeshInstance3D
		if node == null or not node.is_visible_in_tree() or is_ancestor_of(node):
			continue
		var top := node.global_transform * node.get_aabb()
		var top_y := top.end.y
		# Units and props standing on the floor reach above the stomp point; the floor does not.
		if top_y > at.y + 0.2 or top_y <= best_top:
			continue
		best = node
		best_top = top_y
	if best == null:
		return block_fallback_color
	var material := _floor_material(best)
	if material == null:
		return block_fallback_color
	if not _floor_colors.has(material):
		_floor_colors[material] = _material_color(material)
	var color: Variant = _floor_colors[material]
	return color if color is Color else block_fallback_color


func _floor_material(node: GeometryInstance3D) -> Material:
	if node.material_override != null:
		return node.material_override
	var mesh_node := node as MeshInstance3D
	return mesh_node.get_active_material(0) if mesh_node != null else null


func _material_color(material: Material) -> Variant:
	if material is StandardMaterial3D:
		var std := material as StandardMaterial3D
		return std.albedo_color * _texture_average(std.albedo_texture)
	if material is ShaderMaterial:
		for param in FLOOR_COLOR_PARAMS:
			var value: Variant = (material as ShaderMaterial).get_shader_parameter(param)
			if value is Color:
				return value
	return null


func _texture_average(texture: Texture2D) -> Color:
	if texture == null:
		return Color.WHITE
	var image := texture.get_image()
	if image == null or image.is_empty():
		return Color.WHITE
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	return image.get_pixel(0, 0)
#endregion


#region Vortex Pull
func play_vortex_pull(origin: Vector3, radius: float, palette: SkillPalette, high_tier := false) -> void:
	var fx := _new_effect(&"vortex_pull", high_tier)
	fx["origin"] = origin
	fx["radius"] = radius
	fx["palette"] = palette
	fx["end_time"] = pull_time
	fx["flashed"] = false
	fx["circle"] = _make_circle(origin, radius, palette)
	fx["dome"] = null
	_effects.append(fx)


func _update_vortex_pull(fx: Dictionary, _delta: float) -> bool:
	var t: float = fx.elapsed
	var circle: MeshInstance3D = fx.circle
	var size := _pull_size(t, 0.0)
	circle.scale = Vector3.ONE * maxf(size.x, 0.001)
	ShaderParams.set_param(circle, &"fade", size.y)
	ShaderParams.set_param(circle, &"flicker", _flicker)
	if t >= pull_dome_delay and fx.dome == null:
		_raise_field(fx)
	if fx.dome != null:
		_shape_field(fx, t)
	if fx.high_tier and not fx.flashed and t >= pull_time:
		fx.flashed = true
		fx.slams.append(_spawn_slam(fx.origin, fx.radius, fx.palette, _centre_flash_only))
	return t < pull_time


## Size (x, part of full) and opacity (y) at time t of a part that starts growing at start: it
## fades in while it grows to full size at pull_grow_time, holds, then shrinks and fades out by
## pull_time. The circle starts at pull_circle_start_scale, the field from nothing.
func _pull_size(t: float, start: float) -> Vector2:
	var from := pull_circle_start_scale if start <= 0.0 else 0.0
	var shrink_from := pull_grow_time + pull_hold_time
	if t < pull_grow_time:
		var k := clampf((t - start) / maxf(pull_grow_time - start, 0.001), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - k, 3.0)
		return Vector2(lerpf(from, 1.0, eased), k)
	if t < shrink_from:
		return Vector2(1.0, 1.0)
	var u := clampf((t - shrink_from) / maxf(pull_time - shrink_from, 0.001), 0.0, 1.0)
	return Vector2(lerpf(1.0, pull_end_scale, u * u), 1.0 - u)


## The half-sphere field and its wind streaks.
func _raise_field(fx: Dictionary) -> void:
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 1.0
	dome_mesh.height = 2.0
	dome_mesh.is_hemisphere = true
	dome_mesh.radial_segments = 48
	dome_mesh.rings = 16
	var dome := MeshInstance3D.new()
	dome.name = "PullField"
	dome.mesh = dome_mesh
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := dome_material.duplicate() as ShaderMaterial
	var palette: SkillPalette = fx.palette
	if palette != null:
		material.set_shader_parameter(&"rim_color", palette.rim)
		material.set_shader_parameter(&"fill_color", palette.mid)
		material.set_shader_parameter(&"band_color", palette.band)
	dome.material_override = material
	add_child(dome)
	dome.global_position = fx.origin
	fx.dome = dome
	var streaks := _wind_streaks(fx.origin, palette)
	if streaks != null:
		fx.particles.append(streaks)
		fx["streaks"] = streaks


## Grows the field out from the centre, holds it, then shrinks it back; the streaks fly from
## pull_streak_start to the end, starting on its shell.
func _shape_field(fx: Dictionary, t: float) -> void:
	var size := _pull_size(t, pull_dome_delay)
	var r: float = fx.radius * maxf(size.x, 0.001)
	var dome: MeshInstance3D = fx.dome
	dome.scale = Vector3(r, r * pull_dome_height, r)
	ShaderParams.set_param(dome, &"fade", size.y)
	ShaderParams.set_param(dome, &"flicker", _flicker)
	ShaderParams.set_param(dome, &"game_time", t)
	var streaks: CPUParticles3D = fx.get("streaks")
	if streaks != null:
		_aim_streaks(streaks, r)
		streaks.emitting = t >= pull_streak_start and t < pull_time


## Thin bright streaks starting on the field's shell and flying straight in at the caster.
func _wind_streaks(origin: Vector3, palette: SkillPalette) -> CPUParticles3D:
	var count := pull_streak_count
	if count <= 0 or not ParticleBudget.has_room(get_tree(), count, true):
		return null
	var p := CPUParticles3D.new()
	p.name = "WindStreaks"
	p.amount = count
	p.lifetime = pull_streak_lifetime
	p.local_coords = true
	var streak := SphereMesh.new()
	streak.radius = pull_streak_width
	streak.height = pull_streak_length
	streak.radial_segments = 6
	streak.rings = 3
	streak.material = streak_material
	p.mesh = streak
	p.particle_flag_align_y = true
	p.gravity = Vector3.ZERO
	p.spread = 0.0
	p.direction = Vector3(0.0, 0.0, 1.0)
	var spark := palette.spark if palette != null else Color.WHITE
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.colors = PackedColorArray([Color(spark, 0.0), Color(spark, 0.9), Color(spark, 0.0)])
	p.color_ramp = ramp
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	add_child(p)
	p.global_position = origin
	p.set_meta(&"dirs", _shell_dirs(count))
	_aim_streaks(p, 0.001)
	p.emitting = true
	return p


## Random directions over the upper half, a little above the floor.
func _shell_dirs(count: int) -> PackedVector3Array:
	var dirs := PackedVector3Array()
	for i in count:
		var a := randf() * TAU
		var e := asin(randf_range(0.08, 0.95))
		dirs.append(Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)))
	return dirs


## Puts the streak starts on a shell of radius r and points each one at the caster.
func _aim_streaks(p: CPUParticles3D, r: float) -> void:
	var dirs: PackedVector3Array = p.get_meta(&"dirs")
	var target := Vector3.UP * pull_target_height
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for d in dirs:
		var start := Vector3(d.x * r, d.y * r * pull_dome_height, d.z * r)
		points.append(start)
		normals.append((target - start).normalized())
	p.emission_points = points
	p.emission_normals = normals
	var speed := r * 0.9 / maxf(pull_streak_lifetime, 0.001)
	p.initial_velocity_min = speed * 0.8
	p.initial_velocity_max = speed


## The disc on the floor, its rim in the palette's colours, not shown yet.
func _make_circle(origin: Vector3, radius: float, palette: SkillPalette) -> MeshInstance3D:
	var material := circle_material.duplicate() as ShaderMaterial
	if palette != null:
		material.set_shader_parameter(&"rim_color", palette.rim)
		material.set_shader_parameter(&"glow_color", palette.band)
	material.set_shader_parameter(&"radius", radius)
	var reach: float = circle_material.get_shader_parameter(&"outer_reach")
	var mesh := _ground_plane(material, radius * reach)
	mesh.name = "PullCircle"
	mesh.global_position = origin + Vector3.UP * pull_circle_lift
	mesh.scale = Vector3.ONE * maxf(pull_circle_start_scale, 0.001)
	ShaderParams.set_param(mesh, &"fade", 0.0)
	return mesh


func _ground_plane(material: Material, half_size: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * half_size
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	add_child(mesh)
	return mesh


func _centre_flash_only(s: BossSlam) -> void:
	s.show_cracks = false
	s.show_air = false
	s.show_dust = false
	s.show_rocks = false
	s.flash_diameter = pull_flash_diameter
	s.total_lifetime = 0.6
#endregion


#region Gravity Well
## A black sphere over origin with arcs turning round it. Rubble of the floor under it rises,
## sticks to the sphere and is squeezed with it, then the sphere bursts, the screen flashes white
## round black shapes for an instant, and it pops out. caster also turns black in that flash.
func play_gravity_well(origin: Vector3, radius: float, palette: SkillPalette, caster: Node3D = null,
		high_tier := false) -> void:
	var fx := _new_effect(&"gravity_well", high_tier)
	fx["origin"] = origin
	fx["radius"] = radius
	fx["palette"] = palette
	fx["caster"] = caster
	var grow := well_high_scale if high_tier else 1.0
	fx["sphere_r"] = well_sphere_radius * grow
	fx["grow"] = grow
	fx["centre"] = Vector3.UP * well_height * grow
	fx["impact"] = null
	fx["impact_done"] = false
	fx["burst"] = false
	fx["saved"] = []
	var circle := _make_circle(origin, radius, palette)
	circle.scale = Vector3.ONE
	fx["circle"] = circle
	_make_well_sphere(fx)
	fx["debris"] = _make_debris(fx)
	_effects.append(fx)


func _update_gravity_well(fx: Dictionary, delta: float) -> bool:
	var t: float = fx.elapsed
	_shape_well_circle(fx, t)
	_shape_well_sphere(fx, t, delta)
	if fx.debris != null:
		_place_debris(fx, t)
	if not fx.impact_done and t >= well_impact_start:
		fx.impact_done = true
		_start_impact(fx)
	if fx.impact != null and t >= well_impact_end:
		_end_impact(fx)
	if fx.impact != null:
		_aim_impact(fx, t)
	if not fx.burst and t >= well_burst_end:
		fx.burst = true
		fx.slams.append(_spawn_slam(fx.origin, well_wave_radius, fx.palette, _well_burst_setup))
		var dust := _burst_dust(fx)
		if dust != null:
			fx.particles.append(dust)
	return t < maxf(maxf(well_time, well_impact_start + well_burst_time), well_burst_end + well_dust_hold)


## Size of the sphere at time t, as a part of well_sphere_radius.
func _well_scale(t: float) -> float:
	if t < well_pop_in:
		return 0.0
	if t < well_full:
		var k := (t - well_pop_in) / maxf(well_full - well_pop_in, 0.001)
		return lerpf(well_pop_scale, 1.0, _ease_out_back(k))
	if t < well_squeeze_start:
		return 1.0
	if t < well_squeeze_end:
		var k := (t - well_squeeze_start) / maxf(well_squeeze_end - well_squeeze_start, 0.001)
		return lerpf(1.0, well_squeeze_scale, k * k)
	if t < well_burst_start:
		return well_squeeze_scale
	if t < well_burst_end:
		var k := (t - well_burst_start) / maxf(well_burst_end - well_burst_start, 0.001)
		return lerpf(well_squeeze_scale, well_burst_scale, 1.0 - pow(1.0 - k, 3.0))
	var k := clampf((t - well_burst_end) / maxf(well_pop_out, 0.001), 0.0, 1.0)
	return lerpf(well_burst_scale, 0.0, k * k)


func _ease_out_back(k: float) -> float:
	var c := 1.4
	var u := k - 1.0
	return 1.0 + (c + 1.0) * u * u * u + c * u * u


## Turns per second of the arcs at time t.
func _arc_spin(t: float) -> float:
	if t < well_full:
		return well_arc_spin_slow
	if t < well_squeeze_start:
		return well_arc_spin_fast
	var k := clampf((t - well_squeeze_start) / maxf(well_squeeze_end - well_squeeze_start, 0.001), 0.0, 1.0)
	return lerpf(well_arc_spin_fast, well_arc_spin_squeezed, k)


## Radius of the circle once it has closed round the squeezed sphere.
func _closed_circle_radius(fx: Dictionary) -> float:
	return float(fx.sphere_r) * well_squeeze_scale + well_circle_margin


func _shape_well_circle(fx: Dictionary, t: float) -> void:
	var circle: MeshInstance3D = fx.circle
	var full: float = fx.radius
	var r := full
	var fade := 1.0
	if t < well_full:
		var k := t / maxf(well_full, 0.001)
		r = full * lerpf(well_circle_start_scale, 1.0, 1.0 - pow(1.0 - k, 3.0))
		fade = k
	elif t >= well_squeeze_end:
		var k := clampf((t - well_squeeze_end) / maxf(well_circle_closed - well_squeeze_end, 0.001), 0.0, 1.0)
		r = lerpf(full, minf(_closed_circle_radius(fx), full), k * k * (3.0 - 2.0 * k))
		fade = 1.0 - clampf((t - well_circle_fade) / maxf(well_time - well_circle_fade, 0.001), 0.0, 1.0)
	ShaderParams.set_param(circle, &"radius", r)
	ShaderParams.set_param(circle, &"fade", fade)
	ShaderParams.set_param(circle, &"flicker", _flicker)


## The sphere node: the black core and the arcs, each arc on its own tilted pivot.
func _make_well_sphere(fx: Dictionary) -> void:
	var palette: SkillPalette = fx.palette
	var sphere := Node3D.new()
	sphere.name = "GravitySphere"
	add_child(sphere)
	sphere.global_position = fx.origin + fx.centre
	sphere.scale = Vector3.ONE * 0.001
	sphere.visible = false
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 1.0
	core_mesh.height = 2.0
	core_mesh.radial_segments = 32
	core_mesh.rings = 16
	var core_material := well_core_material.duplicate() as ShaderMaterial
	if palette != null:
		core_material.set_shader_parameter(&"rim_color", palette.rim)
	fx["core"] = _well_mesh(sphere, "Core", core_mesh, core_material)
	var arcs: Array[MeshInstance3D] = []
	for i in well_arc_tilts.size():
		var pivot := Node3D.new()
		pivot.name = "ArcPivot%d" % i
		var tilt: Vector3 = well_arc_tilts[i]
		pivot.rotation_degrees = tilt
		sphere.add_child(pivot)
		var size: float = well_arc_sizes[i] if i < well_arc_sizes.size() else 1.15
		var torus := TorusMesh.new()
		torus.inner_radius = size - well_arc_thickness
		torus.outer_radius = size + well_arc_thickness
		torus.rings = 64
		torus.ring_segments = 6
		var material := well_arc_material.duplicate() as ShaderMaterial
		if palette != null:
			material.set_shader_parameter(&"head_color", palette.rim)
			material.set_shader_parameter(&"tail_color", palette.band)
		if i < well_arc_lengths.size():
			material.set_shader_parameter(&"arc_length", well_arc_lengths[i])
		var arc := _well_mesh(pivot, "Arc%d" % i, torus, material)
		arc.rotation.y = randf() * TAU
		arcs.append(arc)
	fx["sphere"] = sphere
	fx["arcs"] = arcs


func _well_mesh(parent: Node3D, mesh_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _shape_well_sphere(fx: Dictionary, t: float, delta: float) -> void:
	var sphere: Node3D = fx.sphere
	var s := _well_scale(t)
	sphere.visible = s > 0.001 and fx.impact == null
	sphere.scale = Vector3.ONE * maxf(s * float(fx.sphere_r), 0.001)
	sphere.global_position = fx.origin + fx.centre + _well_shake(t)
	var spin := _arc_spin(t) * TAU * delta
	var arcs: Array = fx.arcs
	for i in arcs.size():
		var arc: MeshInstance3D = arcs[i]
		var factor: float = well_arc_speeds[i] if i < well_arc_speeds.size() else 1.0
		arc.rotation.y += spin * factor
	# In the impact frame they wear the black material, which has no flicker.
	if fx.impact != null:
		return
	for arc: MeshInstance3D in arcs:
		ShaderParams.set_param(arc, &"flicker", _flicker)
	ShaderParams.set_param(fx.core, &"flicker", _flicker)


## Shake of the squeezed sphere, from well_squeeze_end until it bursts.
func _well_shake(t: float) -> Vector3:
	if t < well_squeeze_end or t >= well_burst_start:
		return Vector3.ZERO
	var k := (t - well_squeeze_end) / maxf(well_burst_start - well_squeeze_end, 0.001)
	var amount := well_shake * lerpf(0.6, 1.0, k)
	return Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * amount


## Rubble of the floor under the well, one multimesh instance a piece. Each piece starts in the
## circle as it grows (inner pieces first).
func _make_debris(fx: Dictionary) -> MultiMeshInstance3D:
	var count := well_high_debris_count if fx.high_tier else well_debris_count
	if count <= 0 or not ParticleBudget.has_room(get_tree(), count, true):
		return null
	var floor_color := floor_color_at(fx.origin)
	var radius: float = fx.radius
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = count
	var grow: float = fx.grow
	var sphere_r: float = fx.sphere_r
	var centre_y: float = (fx.centre as Vector3).y
	var reach := maxf(maxf(radius, sphere_r), well_burst_reach) + well_debris_size_max * grow * 2.0
	var top := centre_y + sphere_r + well_debris_size_max * grow * 2.0 + well_burst_reach * well_burst_lift
	mm.custom_aabb = AABB(Vector3(-reach, -1.0, -reach), Vector3(reach * 2.0, top + 1.0, reach * 2.0))
	var node := MultiMeshInstance3D.new()
	node.name = "GravityDebris"
	node.multimesh = mm
	node.material_override = block_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = fx.origin
	var dark := floor_color.darkened(block_dark)
	var light := floor_color.lightened(block_light)
	var pieces: Array[Dictionary] = []
	for i in count:
		var spot := sqrt((float(i) + 0.5) / float(count))
		var spawn := spot * well_full * 0.8
		var circle_r := radius * lerpf(well_circle_start_scale, 1.0, spot) * 0.92
		var angle := float(i) * 2.39996 + randf_range(-0.3, 0.3)
		var ground := Vector3(cos(angle), 0.0, sin(angle)) * circle_r * spot
		var hang := Vector3(ground.x, maxf(centre_y + randf_range(-sphere_r, sphere_r), 0.5), ground.z)
		var off := hang - Vector3.UP * centre_y
		if off.length() < sphere_r * well_debris_clear:
			var side := Vector3(cos(angle), 0.0, sin(angle))
			off = (off if off.length() > 0.05 else side).normalized() * sphere_r * well_debris_clear
			hang = Vector3(off.x, maxf(centre_y + off.y, 0.5), off.z)
		pieces.append({
			"spawn": spawn,
			"ground": Vector3(hang.x, 0.0, hang.z),
			"hang": hang,
			"phase": randf() * TAU,
			"size": randf_range(well_debris_size_min, well_debris_size_max) * grow,
			"rot": Basis(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized(),
				randf() * TAU),
			"tumble": Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0)).normalized(),
			"reach": randf_range(well_burst_reach_min, 1.0),
		})
		mm.set_instance_color(i, dark.lerp(light, randf()))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), ground))
	fx["pieces"] = pieces
	return node


func _place_debris(fx: Dictionary, t: float) -> void:
	var mm: MultiMesh = (fx.debris as MultiMeshInstance3D).multimesh
	var pieces: Array = fx.pieces
	for i in pieces.size():
		mm.set_instance_transform(i, _piece_transform(fx, pieces[i], t))


## Where piece p is at time t: rising, bobbing in the air (drawn a little towards the sphere as it
## squeezes), or thrown out.
func _piece_transform(fx: Dictionary, p: Dictionary, t: float) -> Transform3D:
	var size: float = p.size
	var rot: Basis = p.rot
	var ground: Vector3 = p.ground
	var hang: Vector3 = p.hang
	if t < p.spawn:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), ground)
	if t < well_full:
		var k := clampf((t - p.spawn) / maxf(well_full - p.spawn, 0.001), 0.0, 1.0)
		var rise := ground.lerp(hang, 1.0 - pow(1.0 - k, 3.0))
		return Transform3D(rot.scaled(Vector3.ONE * size), rise)
	var start := hang + Vector3.UP * _bob(p, minf(t, well_impact_start)) + _pull(fx, p, t)
	var turned := rot.rotated(p.tumble, (minf(t, well_impact_start) - well_full) * well_hover_turn)
	if t < well_impact_start:
		return Transform3D(turned.scaled(Vector3.ONE * size), start)
	# Thrown straight away from the sphere's centre, fast at first, then falling.
	var tau := t - well_impact_start
	var k := clampf(tau / maxf(well_burst_time, 0.001), 0.0, 1.0)
	var away := start - (fx.centre as Vector3)
	away.y *= well_burst_lift
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	var pos := start + away * well_burst_reach * float(p.reach) * (1.0 - pow(1.0 - k, 3.0))
	var piece_size := size * (1.0 - smoothstep(0.6, 1.0, k))
	pos.y = maxf(pos.y - 0.5 * well_burst_gravity * tau * tau, piece_size * 0.5)
	var turn := turned.rotated(p.tumble, tau * 9.0)
	return Transform3D(turn.scaled(Vector3.ONE * maxf(piece_size, 0.001)), pos)


## Draw of a hanging piece in towards the sphere while it squeezes, held after that: along its
## line from the centre, part of the way to a shell just off the squeezed sphere.
func _pull(fx: Dictionary, p: Dictionary, t: float) -> Vector3:
	var k := clampf((t - well_squeeze_start) / maxf(well_squeeze_end - well_squeeze_start, 0.001), 0.0, 1.0)
	if k <= 0.0:
		return Vector3.ZERO
	var hang: Vector3 = p.hang
	var from_centre := hang - (fx.centre as Vector3)
	var shell := float(fx.sphere_r) * well_squeeze_scale + well_gather_gap + float(p.size) * 0.5
	var dist := from_centre.length()
	if dist <= shell:
		return Vector3.ZERO
	var target := (fx.centre as Vector3) + from_centre / dist * shell
	return (target - hang) * well_hover_gather * k * k * (3.0 - 2.0 * k)


## Height of a hanging piece over its spot: bobbing in after well_full.
func _bob(p: Dictionary, t: float) -> float:
	var since := maxf(t - well_full, 0.0)
	return sin(since * well_hover_rate * TAU + float(p.phase)) * well_hover_bob * minf(since / 0.3, 1.0)


## White screen with a ring of sharp black spikes and ink rays bursting from where the sphere is
## (the sphere itself hidden), and the rubble and the caster drawn in black over it. The circle on the floor is hidden under the white.
## Skipped when flashing is reduced.
func _start_impact(fx: Dictionary) -> void:
	if _flicker <= 0.0:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var screen := MeshInstance3D.new()
	screen.name = "ImpactScreen"
	screen.mesh = quad
	screen.material_override = impact_screen_material
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The quad is moved onto the view by its shader, so it must never be culled where it stands.
	screen.extra_cull_margin = 16384.0
	add_child(screen)
	screen.global_position = fx.origin
	fx.impact = screen
	ShaderParams.set_param(screen, &"seed", randf() * 100.0)
	_aim_impact(fx, fx.elapsed)
	(fx.circle as Node3D).visible = false
	var saved: Array = fx.saved
	# The sphere itself is hidden in the frame: the burst is the white centre and the spikes.
	var shapes: Array[GeometryInstance3D] = []
	if fx.debris != null:
		shapes.append(fx.debris)
	for shape in shapes:
		saved.append([shape, &"material_override", shape.material_override])
		shape.material_override = impact_silhouette_material
	var caster: Node3D = fx.caster
	if caster != null and is_instance_valid(caster):
		for mesh: MeshInstance3D in caster.find_children("*", "MeshInstance3D", true, false):
			saved.append([mesh, &"material_overlay", mesh.material_overlay])
			mesh.material_overlay = impact_silhouette_material


## Puts the start of the ink rays on the sphere as the camera sees it and shoots them out over
## the frame: most of the way in its first third.
func _aim_impact(fx: Dictionary, t: float) -> void:
	var screen: MeshInstance3D = fx.impact
	var k := clampf((t - well_impact_start) / maxf(well_impact_end - well_impact_start, 0.001), 0.0, 1.0)
	ShaderParams.set_param(screen, &"grow", 1.0 - pow(1.0 - k, 3.0))
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var sphere: Node3D = fx.sphere
	var at := sphere.global_position
	if camera.is_position_behind(at):
		return
	var size := get_viewport().get_visible_rect().size
	var centre := camera.unproject_position(at)
	var side := camera.unproject_position(at + camera.global_basis.x * sphere.scale.x)
	ShaderParams.set_param(screen, &"burst_center", centre / size)
	ShaderParams.set_param(screen, &"inner_radius", centre.distance_to(side) / maxf(size.y, 1.0))


func _end_impact(fx: Dictionary) -> void:
	for entry: Array in fx.saved:
		if is_instance_valid(entry[0]):
			(entry[0] as Object).set(entry[1], entry[2])
	(fx.saved as Array).clear()
	if fx.impact != null and is_instance_valid(fx.impact):
		(fx.impact as Node).queue_free()
	fx.impact = null
	if is_instance_valid(fx.circle):
		(fx.circle as Node3D).visible = true


## Big dust clouds rolling out from the cast point to near the edge of the circle at its fullest,
## growing and thinning out, in the floor's colour.
func _burst_dust(fx: Dictionary) -> CPUParticles3D:
	var count := well_dust_count
	if count <= 0 or not ParticleBudget.has_room(get_tree(), count, true):
		return null
	var radius: float = fx.radius
	var p := CPUParticles3D.new()
	p.name = "BurstDust"
	p.amount = count
	p.lifetime = well_dust_hold
	p.one_shot = true
	p.explosiveness = 1.0
	# Local: the dust shader billboards round the particle position, which the Compatibility
	# renderer only gets right in the emitter's own space. The emitter never moves.
	p.local_coords = true
	var quad := QuadMesh.new()
	quad.material = well_dust_material
	p.mesh = quad
	var start := radius * 0.15
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in count:
		var angle := (float(i) + randf_range(-0.3, 0.3)) / float(count) * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle))
		points.append(out * start)
		normals.append(out)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	p.emission_points = points
	p.emission_normals = normals
	p.direction = Vector3(0.0, 0.0, 1.0)
	p.spread = 0.0
	# Slowed to a stop well_dust_roll seconds in, at well_dust_reach of the radius.
	var roll := maxf(well_dust_roll, 0.05)
	var distance := maxf(radius * well_dust_reach - start, 0.0)
	var speed := 2.0 * distance / roll
	p.initial_velocity_min = speed * 0.85
	p.initial_velocity_max = speed
	p.damping_min = speed / roll
	p.damping_max = speed / roll
	p.gravity = Vector3(0.0, 0.4, 0.0)
	p.angle_max = 360.0
	p.angular_velocity_min = -12.0
	p.angular_velocity_max = 12.0
	var size := radius * well_dust_size
	p.scale_amount_min = size * 0.8
	p.scale_amount_max = size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.6))
	grow.add_point(Vector2(0.3, 0.85))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var tint := floor_color_at(fx.origin).lightened(well_dust_light)
	var ramp := Gradient.new()
	# Fully there from the first frame of the burst, thinning out after.
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(tint, well_dust_alpha), Color(tint, well_dust_alpha * 0.6),
		Color(tint, 0.0)])
	p.color_ramp = ramp
	add_child(p)
	p.global_position = (fx.origin as Vector3) + Vector3.UP * size * 0.3
	p.emitting = true
	return p


## The explosion as the sphere pops out: the slam's flash and its pressure wave rushing out on the
## floor to the full circle, no cracks.
func _well_burst_setup(s: BossSlam) -> void:
	s.show_cracks = false
	s.show_dust = false
	s.show_rocks = false
	s.flash_diameter = well_flash_diameter
	s.total_lifetime = well_wave_lifetime
#endregion


#region Slams
## A slam at origin in the palette's colours; setup changes its exports before it plays.
func _spawn_slam(origin: Vector3, radius: float, palette: SkillPalette, setup: Callable) -> BossSlam:
	var slam := SLAM_SCENE.instantiate() as BossSlam
	if setup.is_valid():
		setup.call(slam)
	add_child(slam)
	slam.apply_palette(palette)
	slam.play(origin, radius, false, _flicker)
	return slam


func _advance_slams(fx: Dictionary, delta: float) -> bool:
	var playing := false
	for slam: BossSlam in fx.slams:
		if not slam.is_playing():
			continue
		slam.advance(delta)
		if slam.wants_rocks():
			slam.start_rocks(ParticleBudget.has_room(get_tree(), slam.get_rock_budget_cost(), true))
		if slam.wants_dust():
			slam.start_dust(ParticleBudget.has_room(get_tree(), slam.get_dust_budget_cost(), true))
		playing = playing or slam.is_playing()
	return playing
#endregion


func _new_effect(kind: StringName, high_tier: bool) -> Dictionary:
	var slams: Array[BossSlam] = []
	var particles: Array[CPUParticles3D] = []
	return {"kind": kind, "high_tier": high_tier, "elapsed": 0.0, "spin": 0.0, "slams": slams,
		"particles": particles}


func _process(delta: float) -> void:
	# Backwards, so remove_at never skips an effect.
	for i in range(_effects.size() - 1, -1, -1):
		var fx := _effects[i]
		fx.elapsed += delta
		var alive := false
		match fx.kind:
			&"vortex_pull":
				alive = _update_vortex_pull(fx, delta)
			&"gravity_well":
				alive = _update_gravity_well(fx, delta)
		alive = _advance_slams(fx, delta) or alive
		for p: CPUParticles3D in fx.particles:
			alive = alive or p.emitting
		if not alive:
			_free_effect(fx)
			_effects.remove_at(i)


## Removes every effect at once, at the start of a run.
func clear() -> void:
	for fx in _effects:
		_free_effect(fx)
	_effects.clear()


func _free_effect(fx: Dictionary) -> void:
	var nodes: Array = []
	nodes.append_array(fx.slams)
	nodes.append_array(fx.particles)
	if fx.get("impact") != null:
		_end_impact(fx)
	for key in [&"circle", &"dome", &"sphere", &"debris"]:
		if fx.get(key) != null:
			nodes.append(fx[key])
	for node: Node in nodes:
		if is_instance_valid(node):
			node.queue_free()


## Live particles of the effects: emitting streaks and blocks, the slams' rocks and dust, and rubble.
func active_particles() -> int:
	var total := 0
	for fx in _effects:
		for p: CPUParticles3D in fx.particles:
			if p.emitting:
				total += p.amount
		for slam: BossSlam in fx.slams:
			total += slam.active_particles()
		if fx.get("debris") != null:
			total += (fx.debris as MultiMeshInstance3D).multimesh.instance_count
	return total


## Effects still on screen, fading ones included. For tests.
func get_active_count(kind: StringName = &"") -> int:
	if kind == &"":
		return _effects.size()
	return _effects.filter(func(fx: Dictionary) -> bool: return fx.kind == kind).size()


## The newest effect of that kind, empty when there is none. For tests.
func get_effect(kind: StringName) -> Dictionary:
	for i in range(_effects.size() - 1, -1, -1):
		if _effects[i].kind == kind:
			return _effects[i]
	return {}
