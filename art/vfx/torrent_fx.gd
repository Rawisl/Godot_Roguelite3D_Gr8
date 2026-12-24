class_name TorrentFx
extends Node
## Torrent's water. When the skill falls (play) a column of water drops from the sky onto the point,
## a ripple runs out over the ground to the skill's radius and the pool it leaves lies there for
## pool_time seconds, fading out at the end. The fall shakes the camera once and flashes blue; each
## hit of the pool (EventBus.skill_moment, "tick") sends only a faint ripple. Time is game time, so
## it holds on Pause and runs faster at x2 and x3.

const SKILL_ID := &"torrent"

@export var column_material: ShaderMaterial = preload("res://art/materials/skill_water_column.tres")
@export var ripple_material: ShaderMaterial = preload("res://art/materials/skill_water_ripple.tres")
@export var surge_material: ShaderMaterial = preload("res://art/materials/skill_water_surge.tres")
## Seconds the water takes to spill out over the ground to the skill's radius, and its fade.
@export var surge_time := 0.7
@export var pool_material: ShaderMaterial = preload("res://art/materials/skill_water_pool.tres")
## The column: radius and height in metres, seconds to fall, to stay at full strength and to fade.
@export var column_radius := 1.6
@export var column_height := 16.0
@export var column_fall := 0.1
@export var column_hold := 0.15
@export var column_fade := 0.35
## Seconds after the landing that the foot of the column takes to spread out over the ground.
@export var foot_spread_time := 0.2
## Seconds the ripple of the fall and the fainter ripple of a pool hit take to run out, and the share
## of its strength a pool hit keeps.
@export var tick_ripple_time := 0.45
@export_range(0.0, 1.0) var tick_ripple_strength := 0.45
## Seconds the pool takes to come in and to fade out at the end of its life.
@export var pool_fade_in := 0.12
@export var pool_fade_out := 0.5
@export var ground_lift := 0.05
## Share of the half size of the flat squares that is the skill's radius (the shaders keep their uneven
## edge inside the square).
@export_range(0.5, 1.0) var edge_reach := 0.93

@export_group("Sprites")
## The landing: droplets thrown up and out in a crown (how many, and how high and far they go, metres
## a second), the burst's width and the floor rings' widths as parts of the skill's radius.
@export var crown_drops := 40
@export var crown_rise := 8.0
@export var crown_out := 3.5
@export var drop_size := 0.2
@export var burst_scale := 0.7
@export var ring_scale := 2.2
@export var inner_ring_scale := 1.3
## Streaks of water that fall with the column.
@export var column_drops := 24
## While the pool lies there: specks of spray rise from it, this many a second, rising mist_rise
## metres a second and living mist_life seconds.
@export var mist_rate := 14.0
@export var mist_rise := 0.8
@export var mist_life := 0.9
## A pool hit throws this many droplets.
@export var tick_drops := 8

var _feel: SkillFeelFx
var _radius := 6.0
var _time := 0.0
var _effects: Array[Dictionary] = []
var _sprites: SkillSprites
var _glow := Color(0.3, 0.62, 1.0)
var _core := Color(0.88, 0.96, 1.0)
## Pools still lying: {origin, radius, age, life, debt}.
var _pools: Array[Dictionary] = []


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
	_glow = column_material.get_shader_parameter(&"glow_color")
	_core = column_material.get_shader_parameter(&"core_color")
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	add_child(_sprites)
	EventBus.skill_moment.connect(_on_skill_moment)


## The column falls at origin: radius is the skill's radius, pool_time how long the pool stays.
func play(origin: Vector3, radius: float, pool_time: float, tier: int) -> void:
	_radius = radius
	if _feel != null:
		_feel.play_hit(SKILL_ID, origin, tier)
	var tube := CylinderMesh.new()
	tube.top_radius = column_radius
	tube.bottom_radius = column_radius
	tube.height = column_height
	tube.radial_segments = 16
	tube.rings = 24
	tube.cap_top = false
	tube.cap_bottom = false
	var column := _mesh(tube, column_material, origin + Vector3.UP * column_height * 0.5)
	_effects.append({"kind": &"column", "mesh": column, "elapsed": 0.0,
			"life": column_fall + column_hold + column_fade})
	var surge := _mesh(_flat(radius), surge_material, origin + Vector3.UP * (ground_lift + 0.005))
	ShaderParams.set_param(surge, &"progress", 0.0)
	ShaderParams.set_param(surge, &"reach", edge_reach)
	ShaderParams.set_param(surge, &"fade", 0.0)
	_effects.append({"kind": &"surge", "mesh": surge, "elapsed": 0.0, "life": surge_time})
	_add_ripple(origin, 0.6, surge_time)
	var pool := _mesh(_flat(radius), pool_material, origin + Vector3.UP * ground_lift)
	_effects.append({"kind": &"pool", "mesh": pool, "elapsed": 0.0, "life": pool_time + pool_fade_out})
	ShaderParams.set_param(pool, &"fade", 0.0)
	ShaderParams.set_param(pool, &"reach", edge_reach)
	ShaderParams.set_param(column, &"reach", 0.0)
	ShaderParams.set_param(column, &"fade", 1.0)
	_landing_sprites(origin, radius)
	_pools.append({"origin": origin, "radius": radius, "age": 0.0, "life": pool_time, "debt": 0.0})


## The fall: streaks of water drop with the column, then a burst, two rings on the floor and a crown
## of droplets thrown up and out.
func _landing_sprites(origin: Vector3, radius: float) -> void:
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	for i in column_drops:
		var a := randf() * TAU
		var at := origin + Vector3(cos(a), 0.0, sin(a)) * column_radius * randf_range(0.5, 1.0) + Vector3.UP * randf_range(1.0, column_height)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3.DOWN * randf_range(40.0, 70.0), drop_size * randf_range(0.6, 1.1),
			column_fall + 0.05, _core)
	_sprites.spawn(SkillSprites.KIND_BURST, origin + Vector3.UP * 0.5, Vector3.ZERO, radius * burst_scale, 0.4, _glow)
	_sprites.spawn(SkillSprites.KIND_GLOW, origin + Vector3.UP * 0.6, Vector3.ZERO, radius * 1.1, 0.35, _core)
	_sprites.spawn(SkillSprites.KIND_RING, origin + Vector3.UP * (ground_lift + 0.02), Vector3.ZERO, radius * ring_scale, surge_time, _glow)
	_sprites.spawn(SkillSprites.KIND_RING, origin + Vector3.UP * (ground_lift + 0.03), Vector3.ZERO, radius * inner_ring_scale, surge_time * 0.6, _core)
	for i in crown_drops:
		var a := randf() * TAU
		var out := randf_range(0.4, 1.0) * crown_out
		_sprites.spawn(SkillSprites.KIND_SPARK, origin + Vector3(cos(a), 0.1, sin(a)) * column_radius * 0.6,
			Vector3(cos(a) * out, randf_range(0.5, 1.0) * crown_rise, sin(a) * out), drop_size * randf_range(0.8, 1.6),
			randf_range(0.5, 0.9), _core if randf() < 0.5 else _glow, 0.4, 14.0)


func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if _feel != null and not _feel.is_ours():
		return
	if skill_id == SKILL_ID and moment == &"tick":
		_add_ripple(point, tick_ripple_strength, tick_ripple_time)
		for i in tick_drops:
			var a := randf() * TAU
			_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * 0.1, Vector3(cos(a) * randf_range(0.5, 2.0),
				randf_range(2.5, 5.0), sin(a) * randf_range(0.5, 2.0)), drop_size * randf_range(0.7, 1.3), randf_range(0.35, 0.6),
				_core, 0.3, 12.0)


func _add_ripple(point: Vector3, strength: float, life: float) -> void:
	var mesh := _mesh(_flat(_radius), ripple_material, point + Vector3.UP * (ground_lift + 0.01))
	ShaderParams.set_param(mesh, &"progress", 0.0)
	ShaderParams.set_param(mesh, &"reach", edge_reach)
	ShaderParams.set_param(mesh, &"strength", strength)
	_effects.append({"kind": &"ripple", "mesh": mesh, "elapsed": 0.0, "life": life})


func _flat(half_size: float) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * half_size / edge_reach
	return plane


func _mesh(shape: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	add_child(mesh)
	mesh.global_position = at
	return mesh


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	_update_pools(delta)
	for i in range(_effects.size() - 1, -1, -1):
		var fx := _effects[i]
		fx.elapsed += delta
		var t: float = fx.elapsed
		var life: float = fx.life
		var mesh: MeshInstance3D = fx.mesh
		if t >= life:
			mesh.queue_free()
			_effects.remove_at(i)
			continue
		match fx.kind:
			&"column":
				ShaderParams.set_param(mesh, &"reach", clampf(t / maxf(column_fall, 0.001), 0.0, 1.0))
				ShaderParams.set_param(mesh, &"swell", clampf(t / maxf(column_fall, 0.001), 0.0, 1.0))
				ShaderParams.set_param(mesh, &"spread", clampf((t - column_fall) / maxf(foot_spread_time, 0.001), 0.0, 1.0))
				ShaderParams.set_param(mesh, &"game_time", _time)
				ShaderParams.set_param(mesh, &"fade", 1.0 - clampf((t - column_fall - column_hold) / maxf(column_fade, 0.001), 0.0, 1.0))
			&"surge":
				var spill := clampf(t / life, 0.0, 1.0)
				ShaderParams.set_param(mesh, &"progress", 1.0 - pow(1.0 - spill, 3.0))
				ShaderParams.set_param(mesh, &"fade", 1.0 - spill * spill)
			&"ripple":
				var run := clampf(t / life, 0.0, 1.0)
				# The same run-out as the surge, so the rings stay on its front.
				ShaderParams.set_param(mesh, &"progress", 1.0 - pow(1.0 - run, 3.0))
				ShaderParams.set_param(mesh, &"fade", 1.0 - run * run)
			&"pool":
				var come := clampf(t / maxf(pool_fade_in, 0.001), 0.0, 1.0)
				var go := clampf((life - t) / maxf(pool_fade_out, 0.001), 0.0, 1.0)
				ShaderParams.set_param(mesh, &"fade", come * go)
				ShaderParams.set_param(mesh, &"game_time", _time)


## Spray rises from every pool that still lies, across its whole disc.
func _update_pools(delta: float) -> void:
	for i in range(_pools.size() - 1, -1, -1):
		var pool := _pools[i]
		pool.age += delta
		if float(pool.age) >= float(pool.life):
			_pools.remove_at(i)
			continue
		pool.debt += mist_rate * delta
		while float(pool.debt) >= 1.0:
			pool.debt -= 1.0
			var a := randf() * TAU
			var r := float(pool.radius) * sqrt(randf()) * edge_reach
			var at: Vector3 = (pool.origin as Vector3) + Vector3(cos(a) * r, ground_lift + 0.05, sin(a) * r)
			_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3(randf_range(-0.2, 0.2), mist_rise * randf_range(0.6, 1.3),
				randf_range(-0.2, 0.2)), drop_size * randf_range(0.6, 1.1), mist_life * randf_range(0.7, 1.2),
				_core if randf() < 0.5 else _glow, 0.3)


## Removes every effect, at the start of a run.
func clear() -> void:
	_sprites.clear()
	_pools.clear()
	for fx in _effects:
		(fx.mesh as Node).queue_free()
	_effects.clear()
