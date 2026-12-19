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

var _feel: SkillFeelFx
var _radius := 6.0
var _time := 0.0
var _effects: Array[Dictionary] = []


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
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


func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if skill_id == SKILL_ID and moment == &"tick":
		_add_ripple(point, tick_ripple_strength, tick_ripple_time)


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


## Removes every effect, at the start of a run.
func clear() -> void:
	for fx in _effects:
		(fx.mesh as Node).queue_free()
	_effects.clear()
