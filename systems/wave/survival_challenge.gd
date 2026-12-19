class_name SurvivalChallenge
extends Node
## The survival challenge after the campaign's last boss. The commander is carried out of the Fortress
## quarter, a dome makes the Fortress safe, the gate stays open and units come out of the lanes without
## stopping, all of them after the commander alone. The reward multiplier climbs with the units brought down
## outside by the points of the units brought down (tier C 1, B 2, A 3): 1.0x to 2.0x in the first stage, 2.0x to 3.0x in the next, each stage
## taking more points and its units stronger. It ends at once when the commander walks into the quarter, reads the Recall Scroll (3 tenths
## of a second here) or falls; one life only. A fall drops the multiplier to the stage that was
## reached, anything else keeps it. The chests of the run are then multiplied by it, rounded down.
## Numbers: data/config/survival_challenge.tres. Child of the WaveManager, which hands over with begin().

const CONFIG: SurvivalChallengeConfig = preload("res://data/config/survival_challenge.tres")
const BEAM_MATERIAL: ShaderMaterial = preload("res://art/materials/slot_beam.tres")
const CIRCLE_MATERIAL: ShaderMaterial = preload("res://art/materials/travel_circle.tres")
const FIELD_CIRCLE_MATERIAL: ShaderMaterial = preload("res://art/materials/survival_circle.tres")
const DOME_MATERIAL: ShaderMaterial = preload("res://art/materials/survival_dome.tres")

enum Phase { IDLE, INTRO, RUNNING, ENDED }

const END_ENTERED := &"ENTERED"
const END_FELL := &"FELL"

var config: SurvivalChallengeConfig = CONFIG
var phase := Phase.IDLE
## The stage in progress (1 is 1.0x to 2.0x) and the points earned in it.
var stage := 1
var stage_points := 0
## Seconds lived outside since the start.
var run_time := 0.0
var end_reason: StringName = &""
var final_multiplier := 0.0

var _manager: WaveManager
var _rng := RandomNumberGenerator.new()
var _spawn_left := 0.0
## Seconds between two units of an old stage leaving, and the time left to the next one.
var _retire_interval := 0.5
var _retire_left := 0.0
var _dome: MeshInstance3D
var _dome_material: ShaderMaterial
var _circle: MeshInstance3D
var _circle_material: ShaderMaterial
## The magic circle: its centre on the ground and its radius, 0 when the arena has no quarter outline.
var _centre := Vector3.ZERO
var _radius := 0.0


func _ready() -> void:
	add_to_group(&"survival_challenge")


## Starts the challenge: the arrival, then the units. Returns when the arrival is done.
func begin(manager: WaveManager) -> void:
	_manager = manager
	_rng.randomize()
	phase = Phase.INTRO
	_set_up_rules()
	_build_field()
	EventBus.survival_started.emit()
	await _carry_commander_out()
	if phase != Phase.INTRO:
		return
	stage = 1
	stage_points = 0
	run_time = 0.0
	_spawn_left = 0.6
	phase = Phase.RUNNING
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.commander_died.connect(_on_commander_died)
	EventBus.enemy_died.connect(_on_enemy_died)


## Radius of the magic circle in metres, 0 without one.
func circle_radius() -> float:
	return _radius


func circle_centre() -> Vector3:
	return _centre


## The multiplier now: the stage plus how far through it the points are.
func multiplier() -> float:
	return float(stage) + stage_progress()


## The multiplier as the bar shows it, rounded down to one decimal.
func shown_multiplier() -> float:
	return floorf(multiplier() * 10.0 + 0.0001) / 10.0


func stage_progress() -> float:
	return float(stage_points) / float(config.points_needed(stage))


## A unit was brought down: the multiplier moves on, and a full stage begins the next one.
func register_points(points: int) -> void:
	if phase != Phase.RUNNING:
		return
	stage_points += points
	var began_stage := false
	while stage_points >= config.points_needed(stage):
		stage_points -= config.points_needed(stage)
		stage += 1
		began_stage = true
	if began_stage:
		_start_retiring()
	EventBus.survival_progress.emit(multiplier(), stage, stage_progress())


## Ends the challenge: walking in or recalling keeps the multiplier, a fall drops it to the stage.
func finish(reason: StringName) -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	end_reason = reason
	final_multiplier = maxf(1.0, float(stage) if reason == END_FELL else shown_multiplier())
	_disconnect_events()
	for unit in get_tree().get_nodes_in_group(&"challenge_unit"):
		if unit is Enemy and is_instance_valid(unit):
			(unit as Enemy).cull(&"VICTORY")
	# What lies on the ground counts before the multiplier is applied.
	get_tree().call_group(&"chest_drops", &"collect_all")
	var run_state := _run_state()
	if run_state != null:
		run_state.survival_multiplier = final_multiplier
		run_state.survival_time = run_time
		run_state.multiply_chests(final_multiplier)
	EventBus.survival_finished.emit(final_multiplier)
	if run_state != null:
		run_state.end_run(GameState.VICTORY)


## Called when the run ends by another way (abandoned): a challenge still running counts as a fall.
func settle() -> void:
	if phase == Phase.RUNNING or phase == Phase.INTRO:
		finish(END_FELL)


func _physics_process(delta: float) -> void:
	if phase == Phase.INTRO or phase == Phase.RUNNING:
		var seconds := Time.get_ticks_msec() * 0.001
		if _dome_material != null:
			_dome_material.set_shader_parameter(&"game_time", seconds)
		if _circle_material != null:
			_circle_material.set_shader_parameter(&"spin", seconds * config.circle_spin_speed)
	if phase != Phase.RUNNING:
		return
	if _commander_in_circle():
		finish(END_ENTERED)
		return
	run_time += delta
	_retire_old_units(delta)
	EventBus.survival_progress.emit(multiplier(), stage, stage_progress())
	_spawn_left -= delta
	if _spawn_left <= 0.0:
		_spawn_left = config.spawn_interval_at(stage) * _rng.randf_range(0.7, 1.3)
		_spawn_one()


## True when the commander stands inside the magic circle.
func _commander_in_circle() -> bool:
	var commander := _commander()
	if _radius <= 0.0 or commander == null or commander.get(&"is_dead") == true:
		return false
	var flat := commander.global_position - _centre
	flat.y = 0.0
	return flat.length() <= _radius


func _spawn_one() -> void:
	if _alive_units() >= config.max_alive:
		return
	var bias := 0.0
	if _rng.randf() < config.intercept_chance:
		bias = _rng.randf_range(config.intercept_bias_min, config.intercept_bias_max)
	var unit := _manager.spawn_challenge_unit(_manager.random_challenge_scene(_rng),
			config.hp_mult(stage), config.damage_mult(stage), config.speed_mult(stage), bias)
	if unit != null:
		unit.set_meta(&"survival_stage", stage)


## Units of an older stage still on the map.
func _old_units() -> Array[Enemy]:
	var old: Array[Enemy] = []
	for unit in get_tree().get_nodes_in_group(&"challenge_unit"):
		var enemy := unit as Enemy
		if enemy != null and is_instance_valid(enemy) and not enemy.is_dead \
				and int(enemy.get_meta(&"survival_stage", stage)) < stage:
			old.append(enemy)
	return old


## A new stage began: the units of the stage before leave over retire_time, one at a time.
func _start_retiring() -> void:
	_retire_interval = clampf(config.retire_time / float(maxi(_old_units().size(), 1)), 0.1, 1.0)
	_retire_left = 0.0


func _retire_old_units(delta: float) -> void:
	_retire_left -= delta
	if _retire_left > 0.0:
		return
	var old := _old_units()
	if old.is_empty():
		return
	_retire_left = _retire_interval
	old[0].cull(&"STAGE")


func _alive_units() -> int:
	var count := 0
	for unit in get_tree().get_nodes_in_group(&"challenge_unit"):
		if unit is Enemy and is_instance_valid(unit) and not (unit as Enemy).is_dead:
			count += 1
	return count


func _on_town_state_changed(inside: bool) -> void:
	if inside:
		finish(END_ENTERED)


## A unit that fell to the commander or a tower; a unit sent away by the challenge pays nothing.
func _on_enemy_died(type: StringName, _wave: int, _gold: int, _xp: float, _mithril: int, _pos: Vector3,
		killer_source: StringName, _by_commander: bool, _in_hazard: bool) -> void:
	if killer_source != &"OTHER":
		register_points(config.points_for(type))


func _on_commander_died() -> void:
	finish(END_FELL)


func _disconnect_events() -> void:
	if EventBus.town_state_changed.is_connected(_on_town_state_changed):
		EventBus.town_state_changed.disconnect(_on_town_state_changed)
	if EventBus.commander_died.is_connected(_on_commander_died):
		EventBus.commander_died.disconnect(_on_commander_died)
	if EventBus.enemy_died.is_connected(_on_enemy_died):
		EventBus.enemy_died.disconnect(_on_enemy_died)


## The rules of the challenge: the Fortress cannot be hurt, the gate stays open, the scroll is free and
## quick.
func _set_up_rules() -> void:
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	var health := fortress.get(&"health") as HealthComponent if fortress != null else null
	if health != null:
		health.invulnerable = true
	var commander := _commander()
	if commander == null:
		return
	var town: TownState = commander.get(&"town_state")
	if town != null:
		town.challenge_open = true
	var supplies: TownSupplies = commander.get(&"town_supplies")
	if supplies != null:
		supplies.free_scrolls = true
		supplies.cast_time_override = config.recall_cast_time


## The arrival: the commander melts away where it stands, the light column and the ring show where it
## will be, and it rises out in the arena, so nobody can stay in the quarter by accident or on purpose.
func _carry_commander_out() -> void:
	var commander := _commander()
	var area := TownArea.find(get_tree())
	if commander == null or area == null or area.gate == null:
		return
	while commander.get(&"is_dead") == true and phase == Phase.INTRO:
		await get_tree().create_timer(0.5).timeout
	if phase != Phase.INTRO:
		return
	var from := commander.global_position
	var outward := area.gate.global_transform.basis.x
	outward.y = 0.0
	# Out in the arena, straight out of the gate and past the edge of the circle.
	var reach := (_radius if _radius > 0.0 else 0.0) + config.start_distance
	var origin := _centre if _radius > 0.0 else area.gate.global_position
	var destination := origin + outward.normalized() * reach
	destination.y = 0.0
	destination = _on_ground(destination)
	_beacon(from, config.leave_time, true)
	commander.call(&"play_travel_sink", config.leave_time)
	await get_tree().create_timer(config.leave_time).timeout
	if phase != Phase.INTRO:
		return
	var town: TownState = commander.get(&"town_state")
	if town != null and town.in_town:
		town.leave()
	commander.call(&"drop_actions")
	commander.global_position = destination
	commander.velocity = Vector3.ZERO
	commander.call(&"play_travel_rise", config.arrive_time)
	_beacon(destination, config.arrival_ring_time, false)
	await get_tree().create_timer(config.arrive_time).timeout


## A light column and a ring on the ground. Closing on the spot the commander leaves, opening on the
## spot it arrives at.
func _beacon(at: Vector3, seconds: float, closing: bool) -> void:
	var root := Node3D.new()
	root.name = "SurvivalBeacon"
	get_tree().current_scene.add_child(root)
	root.global_position = at
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.7
	tube.bottom_radius = 0.7
	tube.height = config.arrival_beam_height
	tube.cap_top = false
	tube.cap_bottom = false
	beam.mesh = tube
	beam.position.y = config.arrival_beam_height * 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beam_material := BEAM_MATERIAL.duplicate() as ShaderMaterial
	beam_material.set_shader_parameter(&"beam_color", config.arrival_color)
	beam_material.set_shader_parameter(&"height", config.arrival_beam_height)
	beam_material.set_shader_parameter(&"strength", 1.0)
	beam.material_override = beam_material
	root.add_child(beam)
	var ring := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * config.arrival_ring_radius
	ring.mesh = plane
	ring.position.y = 0.05
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_material := CIRCLE_MATERIAL.duplicate() as ShaderMaterial
	ring_material.set_shader_parameter(&"color", config.arrival_color)
	ring_material.set_shader_parameter(&"outer_radius", config.arrival_ring_radius)
	ring.material_override = ring_material
	root.add_child(ring)
	root.scale = Vector3.ONE * (1.0 if closing else 0.2)
	var tween := root.create_tween().set_parallel()
	tween.tween_property(root, ^"scale", Vector3.ONE * (0.2 if closing else 1.0), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(fade: float) -> void:
		ring_material.set_shader_parameter(&"fade", fade)
		beam_material.set_shader_parameter(&"strength", fade), 1.0, 0.0, seconds + 0.5).set_trans(Tween.TRANS_SINE)
	tween.chain().tween_callback(root.queue_free)


## The dome over the Fortress quarter and the magic circle under it, centred on the outline of the
## quarter and reaching past its farthest point. The dome is clear at the top and fades away going
## down; the circle on the ground is the line the commander must not cross.
func _build_field() -> void:
	var area := TownArea.find(get_tree())
	if area == null or area.boundary.size() < 3:
		return
	var low := area.boundary[0]
	var high := area.boundary[0]
	for point in area.boundary:
		low = Vector2(minf(low.x, point.x), minf(low.y, point.y))
		high = Vector2(maxf(high.x, point.x), maxf(high.y, point.y))
	var centre := (low + high) * 0.5
	var radius := 0.0
	for point in area.boundary:
		radius = maxf(radius, centre.distance_to(point))
	radius += config.dome_margin
	_radius = radius
	_centre = Vector3(centre.x, 0.0, centre.y)
	_dome = MeshInstance3D.new()
	_dome.name = "FortressDome"
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.is_hemisphere = true
	_dome.mesh = sphere
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome_material = DOME_MATERIAL.duplicate() as ShaderMaterial
	_dome_material.set_shader_parameter(&"rim_color", config.dome_rim_color)
	_dome_material.set_shader_parameter(&"fill_color", config.dome_fill_color)
	_dome_material.set_shader_parameter(&"band_color", config.dome_rim_color)
	_dome_material.set_shader_parameter(&"fade_bottom", config.dome_fade_bottom)
	_dome_material.set_shader_parameter(&"fade_top", config.dome_fade_top)
	_dome_material.set_shader_parameter(&"fade_curve", config.dome_fade_curve)
	_dome.material_override = _dome_material
	get_tree().current_scene.add_child(_dome)
	_dome.global_position = _centre
	_dome.scale = Vector3.ONE * 0.05
	_dome.create_tween().tween_property(_dome, ^"scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_circle = MeshInstance3D.new()
	_circle.name = "FortressCircle"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	_circle.mesh = plane
	_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_circle_material = FIELD_CIRCLE_MATERIAL.duplicate() as ShaderMaterial
	_circle_material.set_shader_parameter(&"color", config.circle_color)
	_circle_material.set_shader_parameter(&"fade", 0.0)
	_circle.material_override = _circle_material
	get_tree().current_scene.add_child(_circle)
	_circle.global_position = _centre + Vector3.UP * 0.06
	_circle.create_tween().tween_method(func(fade: float) -> void: _circle_material.set_shader_parameter(&"fade", fade), 0.0, 1.0, 1.2)


func _exit_tree() -> void:
	_disconnect_events()
	if is_instance_valid(_dome):
		_dome.queue_free()
	if is_instance_valid(_circle):
		_circle.queue_free()


## The point kept on the walkable ground when the arena has a navigation mesh near it.
func _on_ground(point: Vector3) -> Vector3:
	var map := get_tree().root.world_3d.navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	var closest := NavigationServer3D.map_get_closest_point(map, point)
	return closest if closest.distance_to(point) < 4.0 else point


func _commander() -> CharacterBody3D:
	return get_tree().get_first_node_in_group(&"commander") as CharacterBody3D


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState
