class_name TorrentFx
extends Node
## Torrent's water. When the skill falls (play) a column of water comes down out of the sky onto the point and goes on
## pouring there with a crown of splashes round its foot, until it runs dry from the top. A sheet of water and a ripple
## run out over the ground to the skill's radius, and the pool lies there for pool_time seconds, fading out at the end. The fall shakes the camera once and flashes blue; each
## hit of the pool (EventBus.skill_moment, "tick") sends only a faint ripple. Time is game time, so
## it holds on Pause and runs faster at x2 and x3.

const SKILL_ID := &"torrent"
## Rows and sides of the tube of the column, and rows of the crown at its foot.
const COLUMN_ROWS := 30
const CROWN_ROWS := 6
const COLUMN_SIDES := 28

@export var column_material: ShaderMaterial = preload("res://art/materials/skill_water_column.tres")
@export var ripple_material: ShaderMaterial = preload("res://art/materials/skill_water_ripple.tres")
@export var surge_material: ShaderMaterial = preload("res://art/materials/skill_water_surge.tres")
## Seconds the water takes to spill out over the ground to the skill's radius, and its fade.
@export var surge_time := 0.7
@export var pool_material: ShaderMaterial = preload("res://art/materials/skill_water_pool.tres")
## The column: its radius as a share of the skill's, its height in metres (its top is above every view), and the seconds
## it takes to come down, goes on pouring and takes to run dry.
@export_range(0.1, 1.0) var column_share := 0.36
@export var column_height := 26.0
@export var column_fall := 0.12
@export var column_pour := 0.95
@export var column_drain := 0.32
## Seconds the crown of splashes takes to rise as the water lands and to sink once it has run dry, and its size as shares
## of the column's radius: how far out it goes and how high.
@export var splash_time := 0.16
@export var splash_out := 2.1
@export var splash_height := 0.85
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
## a second), and the floor ring's width as a part of the skill's radius.
@export var crown_drops := 40
@export var crown_rise := 8.0
@export var crown_out := 3.5
@export var drop_size := 0.2
@export var inner_ring_scale := 1.3
## While the water pours, the foot of the column throws this many drops and puffs of spray a second.
@export var splash_drops := 60.0
@export var splash_puffs := 16.0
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

## The tube of the column, one metre in radius and height, made once: UV.y 0 to 1 down the water, then to 2 out over the crown.
static var _column: ArrayMesh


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
	var wide := radius * column_share
	var column := _mesh(column_shape(splash_out, splash_height * wide / column_height), column_material, origin)
	column.scale = Vector3(wide, column_height, wide)
	_effects.append({"kind": &"column", "mesh": column, "elapsed": 0.0, "origin": origin, "radius": radius, "wide": wide, "landed": false, "drops": 0.0, "puffs": 0.0,
			"life": column_fall + column_pour + column_drain + splash_time})
	var surge := _mesh(_flat(radius), surge_material, origin + Vector3.UP * (ground_lift + 0.005))
	ShaderParams.set_param(surge, &"progress", 0.0)
	ShaderParams.set_param(surge, &"reach", edge_reach)
	ShaderParams.set_param(surge, &"fade", 0.0)
	_effects.append({"kind": &"surge", "mesh": surge, "elapsed": -column_fall, "life": surge_time})
	_add_ripple(origin, 0.6, surge_time, column_fall)
	var pool := _mesh(_flat(radius), pool_material, origin + Vector3.UP * ground_lift)
	_effects.append({"kind": &"pool", "mesh": pool, "elapsed": -column_fall, "life": pool_time + pool_fade_out})
	ShaderParams.set_param(pool, &"fade", 0.0)
	ShaderParams.set_param(pool, &"reach", edge_reach)
	ShaderParams.set_param(column, &"reach", 0.0)
	_pools.append({"origin": origin, "radius": radius, "age": 0.0, "life": pool_time, "debt": 0.0})


## The landing: a ring on the floor and a crown of droplets thrown up and out.
func _landing_sprites(origin: Vector3, radius: float) -> void:
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	_sprites.spawn(SkillSprites.KIND_RING, origin + Vector3.UP * (ground_lift + 0.03), Vector3.ZERO, radius * inner_ring_scale, surge_time * 0.6, _core)
	for i in crown_drops:
		var a := randf() * TAU
		var out := randf_range(0.4, 1.0) * crown_out
		_sprites.spawn(SkillSprites.KIND_SPARK, origin + Vector3(cos(a), 0.1, sin(a)) * radius * column_share,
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


## after: seconds until it starts.
func _add_ripple(point: Vector3, strength: float, life: float, after := 0.0) -> void:
	var mesh := _mesh(_flat(_radius), ripple_material, point + Vector3.UP * (ground_lift + 0.01))
	ShaderParams.set_param(mesh, &"progress", 0.0)
	ShaderParams.set_param(mesh, &"reach", edge_reach)
	ShaderParams.set_param(mesh, &"strength", strength)
	_effects.append({"kind": &"ripple", "mesh": mesh, "elapsed": -after, "life": life})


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
		mesh.visible = t >= 0.0
		if t >= life:
			mesh.queue_free()
			_effects.remove_at(i)
			continue
		match fx.kind:
			&"column":
				_pour(fx, delta)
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


## The water comes down faster and faster, pours, and its end falls the same way.
func _pour(fx: Dictionary, delta: float) -> void:
	var mesh: MeshInstance3D = fx.mesh
	var t: float = fx.elapsed
	var dry := t - column_fall - column_pour
	var down := clampf(t / maxf(column_fall, 0.001), 0.0, 1.0)
	var gone := clampf(dry / maxf(column_drain, 0.001), 0.0, 1.0)
	var splash := smoothstep(0.0, 1.0, (t - column_fall) / maxf(splash_time, 0.001)) \
			* (1.0 - smoothstep(0.0, 1.0, (dry - column_drain * 0.6) / maxf(splash_time, 0.001)))
	ShaderParams.set_param(mesh, &"game_time", _time)
	ShaderParams.set_param(mesh, &"reach", down * down * 1.05)
	ShaderParams.set_param(mesh, &"drain", gone * gone * 1.1)
	ShaderParams.set_param(mesh, &"splash", splash)
	if t < column_fall or gone >= 1.0:
		return
	if not fx.landed:
		fx.landed = true
		_landing_sprites(fx.origin, fx.radius)
	fx.drops += splash_drops * delta
	fx.puffs += splash_puffs * delta
	var foot: Vector3 = fx.origin
	while float(fx.drops) >= 1.0:
		fx.drops -= 1.0
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_sprites.spawn(SkillSprites.KIND_SPARK, foot + way * float(fx.wide) * randf_range(0.8, 1.3) + Vector3.UP * 0.2,
				way * randf_range(0.5, 1.0) * crown_out + Vector3.UP * randf_range(0.4, 0.9) * crown_rise, drop_size * randf_range(0.7, 1.5),
				randf_range(0.4, 0.7), _core if randf() < 0.6 else _glow, 0.4, 14.0)
	while float(fx.puffs) >= 1.0:
		fx.puffs -= 1.0
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_sprites.spawn(SkillSprites.KIND_GLOW, foot + way * float(fx.wide) * randf_range(0.9, 1.4) + Vector3.UP * 0.4,
				way * 1.6 + Vector3.UP * 0.8, float(fx.wide) * randf_range(0.5, 0.9), 0.5, _core * Color(1, 1, 1, 0.5), 1.5)


## The tube, its foot at the origin. The crown goes out to out radii and up to high heights of the column.
static func column_shape(out: float, high: float) -> ArrayMesh:
	if _column != null:
		return _column
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := COLUMN_ROWS + CROWN_ROWS + 2
	for row in rows:
		var on_crown := row > COLUMN_ROWS
		var share := float(row - COLUMN_ROWS - 1) / CROWN_ROWS if on_crown else float(row) / COLUMN_ROWS
		var radius := lerpf(0.9, out, share) if on_crown else 1.0
		var height := sin(share * PI * 0.62) * high if on_crown else 1.0 - share
		for side in COLUMN_SIDES + 1:
			var turn := TAU * side / COLUMN_SIDES
			var way := Vector3(cos(turn), 0.0, sin(turn))
			tool.set_uv(Vector2(float(side) / COLUMN_SIDES, share + (1.0 if on_crown else 0.0)))
			tool.set_normal(way)
			tool.add_vertex(way * radius + Vector3.UP * height)
	var across := COLUMN_SIDES + 1
	for row in rows - 1:
		if row == COLUMN_ROWS:
			continue
		for side in COLUMN_SIDES:
			var first := row * across + side
			for corner: int in [0, 1, across, 1, across + 1, across]:
				tool.add_index(first + corner)
	_column = tool.commit()
	return _column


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
