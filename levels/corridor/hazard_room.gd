class_name HazardRoom
extends Node3D
## Hazard Trial room: a round floating arena, far from the
## corridor so real wave units never reach it. Its navmesh is baked by the level's own regions,
## because the floor and walls sit in the nav_source group.
## - CommanderSpawn: the middle of the floor, where the commander appears.
## - EnemySpawns/S1..S5: round pads on the rim, on the arc at the top of the screen. S3 is the
##   larger pad and takes the boss on a boss wave.
## - CameraFrame: where the chase camera looks while there is no commander.
## - SkySphere: the sky around the island (art/materials/hazard_sky.tres), a sphere of about
##   60 m that the shader keeps centred on the camera, so the corridor 85 m away stays hidden
##   behind it. Hidden outside the room; shown from hazard_trial_entered until
##   hazard_trial_exited, together with the lavender sun.
## The meshes come from hazard_room_builder.gd; run it again to change the shape.
## While the commander is inside (hazard_trial_entered until hazard_trial_exited) the sun turns
## lavender to match it, and goes back on the way out.
## A map with colours of its own sets theme: the same room, repainted.

const RIM_SHADER := preload("res://art/shaders/hazard_realm_rim.gdshader")
## The floating rocks draw with the plain toon shader: realm_tint, light_sweep and rock_rise are
## part of the toon family. A shader file of their own compiled again for over three seconds on
## the web build's first load.
const FLOATING_ROCK_SHADER := preload("res://art/shaders/toon.gdshader")
const MOUNTAINS_SCRIPT := preload("res://levels/corridor/hazard_mountains.gd")
const FULL_LIGHT_SWEEP := Vector4(0.5, 0.5, 1.0, 100.0)
## Colour the realm's light gives the floating rocks (realm_tint of the toon family).
const FLOATING_ROCK_TINT := Color(0.63, 0.43, 0.84)
const REALM_RADIUS := 15.0
const PAD_RADIUS := 2.8
const BOSS_PAD_RADIUS := 3.5
const WALL_THICKNESS := 0.6
const PAD_WALL_HEIGHT := 0.8
const OUTER_RADIUS := REALM_RADIUS + WALL_THICKNESS
const PAD_COUNT := 5
const ISLAND_TIP := Vector3(0.0, -18.7, 3.0)
const ROCK_RISE_TIME := 2.6
## Reach of contains_point from the centre: the pads end near 20 m, the arena is 85 m away.
const CONTAINS_RADIUS := 40.0

## This map's colours; none keeps the violet the room was made in.
@export var theme: HazardTheme

## Orthographic size after the crossing, wide enough to see the rim from the spawn.
@export var camera_size: float = 31.0
## Orthographic size of the top-down view during the fight: wider than the corridor's Frontline
## size, so the pillars on the far pads stay on screen from the middle of the room.
@export var top_down_size: float = 17.0
## The top-down view looks this many metres past the commander toward the pads.
@export var top_down_far_shift: float = 2.5
## Index in get_enemy_spawns() of the larger pad that takes the boss.
@export var boss_spawn_index: int = 2
## Distance between rows when more than one enemy uses the same pad.
@export var extra_spawn_spacing := 2.0
## Keeps the arena around the growing circle during entry. Off cuts straight to the room.
@export var reveal_arena_during_entry := true

@export_group("Chase camera")
## Numbers of the chase camera in the room. start_yaw_deg is not used: the camera starts at the
## yaw of the corridor camera.
@export var chase_camera: ChaseCameraSettings = preload("res://data/config/hazard_chase_camera.tres")

@export_group("Ambience")
## The level's sun; without it the room keeps the level's light.
@export var sun: DirectionalLight3D
@export var sun_color := Color("#D9C2FF")
@export var sun_energy := 1.05
## Real seconds for the sun to change, the same as a camera frame change.
@export var fade_time := 0.5

var _inside := false
var _level_sun_color := Color.WHITE
var _level_sun_energy := 1.0
var _level_sun_known := false
## Materials of the warm-up pillar, held so their shaders stay compiled until the pillars rise.
var _kept_materials: Array[Material] = []
var _tween: Tween
var _rim: MeshInstance3D
var _mountains: MOUNTAINS_SCRIPT
## The theme's own things, shown with the room. Null with none.
var _dressing: MeshInstance3D
var _backdrop_materials: Array[ShaderMaterial] = []
## The floating rocks' shared material, whose rock_rise lifts them into place.
var _rock_material: ShaderMaterial
var _rock_motion_time := 0.0
var _rock_rise_elapsed := ROCK_RISE_TIME
var _rock_rise_waiting := false
## Built on the first call, since the camera asks for it every tick.
var _ignored_bodies: Array[RID] = []

@onready var _commander_spawn: Marker3D = %CommanderSpawn
@onready var _enemy_spawns: Node3D = %EnemySpawns
@onready var _camera_frame: Marker3D = %CameraFrame
@onready var _sky: MeshInstance3D = %SkySphere
@onready var _walls: StaticBody3D = %Walls
@onready var _cloud_rings: Node3D = $CloudRings
@onready var _floating_rocks: Node3D = $FloatingRocks


func _ready() -> void:
	add_to_group(&"hazard_room")
	EventBus.hazard_trial_entered.connect(_on_hazard_trial_entered)
	EventBus.hazard_trial_exited.connect(_on_hazard_trial_exited)
	_sky.visible = false
	var sky_material := (_sky.mesh as SphereMesh).material.duplicate() as ShaderMaterial
	_sky.material_override = sky_material
	_backdrop_materials.append(sky_material)
	_add_backdrop_material(_cloud_rings)
	_add_backdrop_material(_floating_rocks, FLOATING_ROCK_SHADER)
	_mountains = MOUNTAINS_SCRIPT.new()
	_mountains.name = "FloatingMountains"
	_mountains.hide()
	add_child(_mountains)
	_make_rim()
	if theme != null:
		_paint_theme()
	_remember_level_sun()


## Repaints every part of the room with the theme's colours. Copies of the same materials, so no
## new shader and nothing more to draw.
func _paint_theme() -> void:
	var floor_mesh := get_node(^"Geometry/Floor/Mesh") as MeshInstance3D
	_recolour(floor_mesh, 0, theme.floor_color, theme.floor_shadow)
	_recolour(floor_mesh, 1, theme.rock_color, theme.rock_shadow)
	_recolour(_walls.get_node(^"Mesh") as MeshInstance3D, 0, theme.wall_color, theme.wall_shadow)
	var marks := get_node(^"FloorMarks") as MeshInstance3D
	_recolour(marks, 0, theme.path_color, theme.floor_shadow)
	_recolour(marks, 1, theme.pad_color, theme.rock_shadow)
	var glow := marks.get_active_material(2).duplicate() as StandardMaterial3D
	glow.albedo_color = theme.glow_color
	marks.set_surface_override_material(2, glow)

	_rock_material.set_shader_parameter(&"albedo_color", theme.rock_color)
	_rock_material.set_shader_parameter(&"shadow_tint", theme.rock_shadow)
	_rock_material.set_shader_parameter(&"realm_tint", theme.rock_tint)
	var sky := _sky.material_override as ShaderMaterial
	sky.set_shader_parameter(&"upper_sky", theme.sky_upper)
	sky.set_shader_parameter(&"lower_sky", theme.sky_lower)
	sky.set_shader_parameter(&"cloud_glow", theme.sky_clouds)
	var clouds := (_cloud_rings.get_child(0) as MeshInstance3D).material_override as ShaderMaterial
	clouds.set_shader_parameter(&"cloud_color", theme.cloud_color)
	clouds.set_shader_parameter(&"shade_color", theme.cloud_shade)
	_mountains.paint(theme)
	_add_set_dressing()
	var rim := _rim.material_override as ShaderMaterial
	rim.set_shader_parameter(&"rim_color", theme.rim_color)
	rim.set_shader_parameter(&"rim_hot", theme.rim_hot)
	sun_color = theme.sun_color


## One mesh and no shader of its own: its surfaces use the materials of the room, repainted like the room's.
func _add_set_dressing() -> void:
	var mesh := theme.set_dressing
	if mesh == null:
		return
	_dressing = MeshInstance3D.new()
	_dressing.name = "SetDressing"
	_dressing.mesh = mesh
	# Off the island there is nothing to take a shadow, and on it the pieces lie flat.
	_dressing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dressing.visible = false
	add_child(_dressing)
	var paints: Dictionary[String, Array] = {
		"stone": [theme.wall_color, theme.wall_shadow],
		"rock": [theme.rock_color, theme.rock_shadow],
		"paving": [theme.pad_color, theme.rock_shadow],
	}
	for surface_name in paints:
		var surface := mesh.surface_find_by_name(surface_name)
		if surface >= 0:
			_recolour(_dressing, surface, paints[surface_name][0], paints[surface_name][1])
	var trim := mesh.surface_find_by_name("trim")
	if trim >= 0:
		var glow := mesh.surface_get_material(trim).duplicate() as StandardMaterial3D
		glow.albedo_color = theme.glow_color
		_dressing.set_surface_override_material(trim, glow)


func _recolour(mesh: MeshInstance3D, surface: int, color: Color, shadow: Color) -> void:
	var material := mesh.get_active_material(surface).duplicate() as ShaderMaterial
	material.set_shader_parameter(&"albedo_color", color)
	material.set_shader_parameter(&"shadow_tint", shadow)
	mesh.set_surface_override_material(surface, material)


## Samples for the shader warm-up at the start of the run (ShaderWarmup walks the run's tree and
## takes these from any node that has this method): a laser pillar with its model and shatter
## smoke, the dust a pillar throws as it rises, and the stars over the stunned boss. They are
## only built during the room fight, so on the web their first showing compiled shaders and froze
## the page.
## The pillar's materials are kept: Godot drops the shader of a built-in material once nothing
## uses it, and making it again later compiled it again, a freeze of seconds on the web.
func get_warmup_nodes() -> Array[Node]:
	var pillar := LaserPillar.new()
	pillar.model_scale = LaserPillar.scale_for_orb(HazardPillar.CORE_HEIGHT)
	if theme != null:
		theme.dress(pillar)
	pillar.build_for_warmup()
	_kept_materials = pillar.get_materials()
	return [pillar, HazardPillar.make_dust(theme.dust_color if theme != null else HazardPillar.DUST_COLOR), StunStars.new()]


func get_commander_spawn() -> Marker3D:
	return _commander_spawn


func set_entry_progress(progress: float) -> void:
	(_rim.material_override as ShaderMaterial).set_shader_parameter(&"entry_progress", progress)


func set_backdrop_sweep(sweep: Vector4 = FULL_LIGHT_SWEEP, backdrop_fade: float = 1.0) -> void:
	if backdrop_fade <= 0.0 and _rock_rise_elapsed >= ROCK_RISE_TIME:
		_rock_rise_waiting = true
		_rock_rise_elapsed = 0.0
		_update_rock_motion()
	elif backdrop_fade > 0.0:
		_rock_rise_waiting = false
	for material in _backdrop_materials:
		material.set_shader_parameter(&"light_sweep", sweep)
		material.set_shader_parameter(&"backdrop_fade", backdrop_fade)
	_mountains.set_backdrop_sweep(sweep, backdrop_fade)


func _process(delta: float) -> void:
	if not _inside or _rock_rise_waiting:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	_rock_motion_time += real_delta
	_rock_rise_elapsed = minf(_rock_rise_elapsed + real_delta, ROCK_RISE_TIME)
	_update_rock_motion()


func _update_rock_motion() -> void:
	var rise := smoothstep(0.0, ROCK_RISE_TIME, _rock_rise_elapsed)
	if _rock_material != null:
		_rock_material.set_shader_parameter(&"rock_rise", rise)
	_mountains.set_rock_motion(rise, _rock_motion_time)


func _add_backdrop_material(group: Node3D, sweep_shader: Shader = null) -> void:
	var material: ShaderMaterial
	for node in group.get_children():
		var mesh := node as MeshInstance3D
		if mesh == null:
			continue
		if material == null:
			var original := mesh.get_active_material(0) as ShaderMaterial
			material = original.duplicate() as ShaderMaterial
			if sweep_shader != null:
				material.shader = sweep_shader
				for parameter in original.shader.get_shader_uniform_list():
					var key: StringName = parameter["name"]
					material.set_shader_parameter(key, original.get_shader_parameter(key))
				if sweep_shader == FLOATING_ROCK_SHADER:
					material.set_shader_parameter(&"realm_tint", FLOATING_ROCK_TINT)
					_rock_material = material
			_backdrop_materials.append(material)
		mesh.material_override = material


func _make_rim() -> void:
	var outline_transform := Transform3D(global_basis, _commander_spawn.global_position)
	var pads := get_pad_circles(outline_transform.affine_inverse())
	var radius := OUTER_RADIUS
	for pad in pads:
		radius = maxf(radius, Vector2(pad.x, pad.y).length() + pad.z)
	var width := (radius + 2.0) * 2.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, width)
	var material := ShaderMaterial.new()
	material.shader = RIM_SHADER
	material.set_shader_parameter(&"rim_radius", OUTER_RADIUS)
	material.set_shader_parameter(&"pad_circles", pads)
	_rim = MeshInstance3D.new()
	_rim.name = "RealmRim"
	_rim.mesh = plane
	_rim.material_override = material
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rim.visible = false
	add_child(_rim)
	_rim.global_position = _commander_spawn.global_position + Vector3.UP * 0.15


## The five floor circles in the renderer's XZ plane, with radii out to the wall.
func get_pad_circles(world_to_outline: Transform3D) -> PackedVector3Array:
	var pads := get_enemy_spawns()
	var circles := PackedVector3Array()
	circles.resize(PAD_COUNT)
	for i in mini(pads.size(), PAD_COUNT):
		var center := world_to_outline * pads[i].global_position
		var radius := BOSS_PAD_RADIUS if i == boss_spawn_index else PAD_RADIUS
		circles[i] = Vector3(center.x, center.z, radius + WALL_THICKNESS)
	return circles


## Spawn markers in order S1..S5, each facing the middle of the room.
func get_enemy_spawns() -> Array[Marker3D]:
	var result: Array[Marker3D] = []
	for child in _enemy_spawns.get_children():
		if child is Marker3D:
			result.append(child)
	return result


## The larger pad that takes the boss, or null when the room has no spawn markers.
func get_boss_spawn() -> Marker3D:
	var spawns := get_enemy_spawns()
	if spawns.is_empty():
		return null
	return spawns[clampi(boss_spawn_index, 0, spawns.size() - 1)]


## True for a point on the room's island (floor, pads and a margin around them). Used to keep
## the room at full speed while the arena slows down (TimeManager.arena_scale_for).
func contains_point(point: Vector3) -> bool:
	var centre := _commander_spawn.global_position if is_instance_valid(_commander_spawn) else global_position
	return Vector2(point.x - centre.x, point.z - centre.z).length() <= CONTAINS_RADIUS


## The way to the pads (the top of the screen once the camera faces the room), flat and unit long.
func get_far_direction() -> Vector3:
	var far := -global_basis.z
	far.y = 0.0
	return far.normalized() if far.length_squared() > 0.0001 else Vector3.FORWARD


## Ground point the chase camera looks at while there is no commander.
func get_camera_focus() -> Vector3:
	return _camera_frame.global_position


## Bodies the chase camera passes through. The walls block walking up to 3 m, but only low stones
## show, so the camera would be pulled in by a wall that is not there to the eye.
func get_camera_ignored_bodies() -> Array[RID]:
	if _ignored_bodies.is_empty() and _walls != null:
		_ignored_bodies.append(_walls.get_rid())
	return _ignored_bodies


## Profile for the reusable chase orbit, from the room's chase camera resource.
func get_chase_settings() -> Dictionary:
	if chase_camera == null:
		return ChaseCameraSettings.new().get_orbit_settings()
	return chase_camera.get_orbit_settings()


## True while the room light is on.
func is_ambience_on() -> bool:
	return _inside


func _on_hazard_trial_entered(_wave_index: int, _enemy_types: Array) -> void:
	if _inside:
		return
	_inside = true
	_sky.visible = true
	_mountains.show()
	if _dressing != null:
		_dressing.show()
	_rim.visible = true
	# The level's own light is read once, never in the middle of a fade back.
	_remember_level_sun()
	_fade_sun(sun_color, sun_energy)


func _on_hazard_trial_exited(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	if not _inside:
		return
	_inside = false
	_sky.visible = false
	_mountains.hide()
	if _dressing != null:
		_dressing.hide()
	_rock_rise_waiting = false
	_rock_rise_elapsed = ROCK_RISE_TIME
	_update_rock_motion()
	_rim.visible = false
	if _level_sun_known:
		_fade_sun(_level_sun_color, _level_sun_energy)


func _remember_level_sun() -> void:
	if _level_sun_known or not is_instance_valid(sun):
		return
	_level_sun_color = sun.light_color
	_level_sun_energy = sun.light_energy
	_level_sun_known = true


func _fade_sun(color: Color, energy: float) -> void:
	if not is_instance_valid(sun):
		return
	if _tween != null:
		_tween.kill()
	# Real time: the change looks the same at x1, x2 and x3.
	_tween = create_tween().set_parallel().set_ignore_time_scale()
	_tween.tween_property(sun, "light_color", color, fade_time)
	_tween.tween_property(sun, "light_energy", energy, fade_time)
