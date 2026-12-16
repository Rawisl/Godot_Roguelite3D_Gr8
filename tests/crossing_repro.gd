extends "res://tests/cheat_main.gd"
## Crossing repro: one group of units out of a side spawn zone against a commander who stands still
## on the causeway, to see whether the group jams at the mouth of the river crossing.
## One process plays one fight and writes one JSON line. Nothing reaches the save (see cheat_main.gd).
##
## Arguments after "--" on the command line:
##   --lane=North|South   side spawn zone the group comes out of (default North)
##   --hero-z=N           z the commander stands at, x is the causeway's (default none: no commander
##                        in the way, the group walks to the Fortress)
##   --hero-x=N           x the commander stands at (default: the causeway, 24)
##   --count=N            units in the group (default 5)
##   --unit=grunt         unit id (default grunt)
##   --wave=N             wave scale of the units (default 7)
##   --seed=N             seed of the hero rolls (default 1)
##   --seconds=N          game seconds to watch (default 40)
##   --grid=X0:X1:DX,Z0:Z1:DZ   one trial per commander spot of the grid instead of a single fight
##   --taunt              every unit is taunted onto the commander (the aggro case); default on in a grid
##   --trial-seconds=N    longest a grid trial lasts (default 14)
##   --out=PATH           append the JSON line to this file too (default: print only)
##
## A unit counts as stalled while it is walking (ADVANCE, CHASE, FRENZY) and has moved less than
## STALL_MOVE metres in the last STALL_WINDOW seconds, more than ARRIVE_DIST from the commander.

const STALL_WINDOW := 2.0
const STALL_MOVE := 0.4
const ARRIVE_DIST := 3.0
const SAMPLE_EVERY := 0.25
const SPAWN_GAP := 0.2
const NAVCHECK_RADIUS := 0.4
const NAVCHECK_ON_MESH := 0.15
## A unit past this x has walked its lane; reach_at in the single-fight result is the time it got there.
const REACH_X := -10.0
## Game seconds a taunted unit keeps the commander as its target, as Battle Cry does.
const TAUNT_SECONDS := 8.0
## A grid spot this far or less from the navigation mesh counts as ground the commander can stand on.
const NAV_SPOT_TOLERANCE := 0.3

var lane := "North"
var hero_z := INF
var hero_x := 24.0
var count := 5
var unit_id := &"grunt"
var wave := 7
var seed_value := 1
var watch_seconds := 40.0
var out_path := ""
var navcheck := false
var grid_spec := ""
var taunt := false
var trial_seconds := 14.0
var _spots: Array[Vector2] = []
var _spot_index := 0
var _grid_rows: Array = []
var _trial_start := 0.0

var _wm: WaveManager
var _commander: Node3D
var _units: Array[Enemy] = []
var _tracks: Array[Dictionary] = []
var _setup_frames := 20
var _started := false
var _finished := false
var _seconds := 0.0
var _spawn_timer := 0.0
var _spawned := 0
var _sample_timer := 0.0
var _events: Array = []
var _zone: Area3D = null
var _taunted: Dictionary = {}


func _enter_tree() -> void:
	_read_args()
	var tutorial := get_node_or_null(^"Gameplay/TutorialService")
	if tutorial != null:
		tutorial.get_parent().remove_child(tutorial)
		tutorial.queue_free()
	RunLoader.hand_over(RunLoader.build_config({}, seed_value))
	super._enter_tree()


func _ready() -> void:
	super._ready()
	_wm = get_node(^"Gameplay/WaveManager") as WaveManager
	_wm.enable_victory_screen = false
	EventBus.stuck_event_logged.connect(_on_stuck_event)


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		var value := parts[1] if parts.size() > 1 else ""
		match parts[0]:
			"lane": lane = value
			"hero-z": hero_z = float(value)
			"hero-x": hero_x = float(value)
			"count": count = maxi(1, int(value))
			"unit": unit_id = StringName(value)
			"wave": wave = maxi(1, int(value))
			"seed": seed_value = int(value)
			"seconds": watch_seconds = maxf(5.0, float(value))
			"navcheck": navcheck = true
			"grid": grid_spec = value
			"taunt": taunt = true
			"trial-seconds": trial_seconds = maxf(4.0, float(value))
			"march": GameConfig.lane_march_mult = float(value)
			"out": out_path = value


func _start_run() -> void:
	super._start_run()
	# No wave may come in: the group is the whole fight.
	_wm.set_physics_process(false)
	_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
	var health := _commander.get(&"health") as HealthComponent
	health.max_hp = 1000000
	health.hp = health.max_hp
	for zone: Area3D in _wm.get("_spawn_zones"):
		if String(zone.name) == "Spawn" + lane:
			_zone = zone
	_started = true


func _physics_process(delta: float) -> void:
	if _finished or not _started or not is_inside_tree():
		return
	if _setup_frames > 0:
		_setup_frames -= 1
		if _setup_frames == 0:
			_place()
		return
	_seconds += delta
	_spawn_timer -= delta
	if _spawned < count and _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_GAP
		_spawn_one()
	if taunt:
		# One taunt per unit, as Battle Cry gives one: a unit that drops the chase is not pulled back.
		for unit in _units:
			if is_instance_valid(unit) and not unit.is_dead and not _taunted.has(unit):
				unit.apply_commander_taunt(_commander, TAUNT_SECONDS)
				if unit.taunted_by_player:
					_taunted[unit] = true
	_sample_timer += delta
	if _sample_timer >= SAMPLE_EVERY:
		var step := _sample_timer
		_sample_timer = 0.0
		_sample(step)
	if not _spots.is_empty():
		var trial_time := _seconds - _trial_start
		var arrived := _tracks.filter(func(t: Dictionary) -> bool: return t.arrived_at >= 0.0).size()
		if trial_time >= trial_seconds or (_spawned >= count and (arrived >= count or _all_done())):
			_end_trial()
		return
	if _seconds >= watch_seconds or (_spawned >= count and _all_done()):
		_finish()


func _place() -> void:
	var nav_map := get_viewport().world_3d.navigation_map
	if navcheck:
		_navcheck()
		return
	if grid_spec != "":
		_parse_grid()
		taunt = true
		hero_z = 0.0
		TimeManager.set_time_scale(3)
		_begin_trial()
		return
	if hero_z != INF:
		var at := Vector3(hero_x, 0.0, hero_z)
		var closest := NavigationServer3D.map_get_closest_point(nav_map, at)
		_commander.global_position = closest if closest != Vector3.ZERO else at
	else:
		# Out of the way: far on the other side of the map, where no unit goes after it.
		_commander.global_position = Vector3(-30.0, 0.0, 0.0)
	TimeManager.set_time_scale(3)
	print("[cross] lane %s, hero at %s, %d x %s, wave %d" % [lane, _commander.global_position, count, unit_id, wave])


## Walls the navigation mesh does not know: spots the mesh says a unit may stand on (within
## NAVCHECK_ON_MESH of it) where a unit-sized sphere touches a static body. Printed as clusters.
func _navcheck() -> void:
	var nav_map := get_viewport().world_3d.navigation_map
	var space := get_viewport().world_3d.direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = NAVCHECK_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 0xFFFFFFFF
	var bad: Array = []
	var z := -42.0
	while z <= 42.0:
		var x := 8.0
		while x <= 50.0:
			var p := Vector3(x, 0.0, z)
			var closest := NavigationServer3D.map_get_closest_point(nav_map, p)
			if Vector2(closest.x - x, closest.z - z).length() <= NAVCHECK_ON_MESH:
				query.transform = Transform3D(Basis.IDENTITY, Vector3(x, 1.0, z))
				for hit in space.intersect_shape(query, 4):
					var body := hit.collider as Node
					if body is StaticBody3D and not body.is_in_group(&"enemy"):
						bad.append(Vector2(x, z))
						break
			x += 0.5
		z += 0.5
	print("[cross] navcheck: %d spots on the mesh touch a static body" % bad.size())
	var clusters: Array[Vector2] = []
	for spot: Vector2 in bad:
		var joined := false
		for c in clusters:
			if c.distance_to(spot) < 2.5:
				joined = true
				break
		if not joined:
			clusters.append(spot)
	for c in clusters:
		print("[cross] navcheck cluster near (%.1f, %.1f)" % [c.x, c.y])
	_finish()


## "x0:x1:dx,z0:z1:dz" -> every spot of the grid.
func _parse_grid() -> void:
	var axes := grid_spec.split(",")
	var xs := axes[0].split(":")
	var zs := axes[1].split(":")
	var z := float(zs[0])
	while z <= float(zs[1]) + 0.001:
		var x := float(xs[0])
		while x <= float(xs[1]) + 0.001:
			# Only spots the commander can stand on: on the navigation mesh.
			var spot := Vector3(x, 0.0, z)
			var closest := NavigationServer3D.map_get_closest_point(get_viewport().world_3d.navigation_map, spot)
			if Vector2(closest.x - x, closest.z - z).length() <= NAV_SPOT_TOLERANCE:
				_spots.append(Vector2(x, z))
			x += float(xs[2])
		z += float(zs[2])


func _begin_trial() -> void:
	for unit in _units:
		if is_instance_valid(unit):
			unit.queue_free()
	_units.clear()
	_tracks.clear()
	_taunted.clear()
	_spawned = 0
	_spawn_timer = 0.0
	_sample_timer = 0.0
	_trial_start = _seconds
	var spot := _spots[_spot_index]
	_commander.global_position = Vector3(spot.x, 0.0, spot.y)
	_commander.velocity = Vector3.ZERO


func _end_trial() -> void:
	var spot := _spots[_spot_index]
	var worst := 0.0
	var at := Vector3.ZERO
	var arrived := 0
	var culled := 0
	var late := 0.0
	var debug := {}
	for i in _units.size():
		var unit := _units[i]
		var track := _tracks[i]
		if not is_instance_valid(unit):
			culled += 1
		if track.max_stall > worst:
			worst = track.max_stall
			at = track.stall_at
			debug = track.get("debug", {})
		if track.arrived_at >= 0.0:
			arrived += 1
			late = maxf(late, track.arrived_at - _trial_start)
	_grid_rows.append({"hero": [spot.x, spot.y], "arrived": arrived, "count": count, "culled": culled, "worst_stall": worst,
			"stall_at": [snappedf(at.x, 0.1), snappedf(at.z, 0.1)], "last_arrival": snappedf(late, 0.1),
			"events": _events.duplicate(), "debug": debug})
	_events.clear()
	_spot_index += 1
	if _spot_index >= _spots.size():
		_finish()
	else:
		_begin_trial()


func _spawn_one() -> void:
	var scene := _wm.get_enemy_scene(unit_id)
	if scene == null or _zone == null:
		_spawned = count
		return
	var enemy := scene.instantiate() as Enemy
	enemy.hero_rng.seed = hash([seed_value, "hero", _spawned])
	# The spawner's own set-up: lane, wave scale, spawn grace and the unit lists.
	_wm._place_spawned_unit(enemy, _wm._random_point_in_zone(_zone), wave)
	_units.append(enemy)
	_tracks.append({"max_stall": 0.0, "stall_at": Vector3.ZERO, "stall_state": "", "last": enemy.global_position, "since": 0.0, "stall": 0.0, "arrived_at": -1.0, "end": "", "spawned_at": _seconds, "grace_s": -1.0})
	_spawned += 1


func _sample(step: float) -> void:
	for i in _units.size():
		var unit := _units[i]
		var track := _tracks[i]
		if not is_instance_valid(unit) or unit.is_dead:
			continue
		var walking := unit.current_state == Enums.EnemyState.ADVANCE \
				or unit.current_state == Enums.EnemyState.CHASE or unit.current_state == Enums.EnemyState.FRENZY
		var to_hero := _commander.global_position - unit.global_position
		to_hero.y = 0.0
		if track.grace_s < 0.0 and not unit.spawn_grace:
			track.grace_s = _seconds - track.spawned_at
		if track.get("reach_at", -1.0) < 0.0 and unit.global_position.x <= REACH_X:
			track["reach_at"] = _seconds
		if hero_z != INF and to_hero.length() <= ARRIVE_DIST and track.arrived_at < 0.0:
			track.arrived_at = _seconds
		track.since += step
		if track.since < STALL_WINDOW:
			continue
		var window_move: float = Vector2(unit.global_position.x - track.last.x, unit.global_position.z - track.last.z).length()
		track.last = unit.global_position
		track.since = 0.0
		var near_hero: bool = hero_z != INF and to_hero.length() <= ARRIVE_DIST
		if walking and not unit.spawn_grace and window_move < STALL_MOVE and not near_hero:
			track.stall += STALL_WINDOW
			if track.stall > track.max_stall:
				track.max_stall = track.stall
				track.stall_at = unit.global_position
				track.stall_state = String(Enums.EnemyState.keys()[unit.current_state])
				track["debug"] = _debug(unit)
		else:
			track.stall = 0.0


## Where a stalled unit is trying to go: the agent's target, whether it can be reached, the next waypoint.
func _debug(unit: Enemy) -> Dictionary:
	var next := unit.nav.get_next_path_position()
	var final := unit.nav.get_final_position()
	var target := "none"
	if is_instance_valid(unit.current_target):
		target = String(unit.current_target.name)
	return {"target": target, "nav_target": [snappedf(unit.nav.target_position.x, 0.1), snappedf(unit.nav.target_position.z, 0.1)],
			"reachable": unit.nav.is_target_reachable(), "final": [snappedf(final.x, 0.1), snappedf(final.z, 0.1)],
			"next": [snappedf(next.x, 0.1), snappedf(next.z, 0.1)], "hero_mode": int(unit.hero_mode), "breaking": unit.breaking_through,
			"vel": [snappedf(unit.velocity.x, 0.1), snappedf(unit.velocity.z, 0.1)], "pos": [snappedf(unit.global_position.x, 0.1), snappedf(unit.global_position.z, 0.1)],
			"touching": _touching(unit), "state": String(Enums.EnemyState.keys()[unit.current_state])}


## What the unit's body is pressed against: the bodies its last slide hit, with the point of contact.
func _touching(unit: Enemy) -> Array:
	var touching := []
	for i in unit.get_slide_collision_count():
		var hit := unit.get_slide_collision(i)
		var collider := hit.get_collider()
		var name := String(collider.name) if collider != null else "?"
		touching.append("%s@(%.1f,%.1f)" % [name, hit.get_position().x, hit.get_position().z])
	return touching


func _all_done() -> bool:
	for unit in _units:
		if is_instance_valid(unit) and not unit.is_dead:
			return false
	return true


func _on_stuck_event(tier: int, type_id: StringName, pos: Vector3, _wave: int) -> void:
	_events.append({"tier": tier, "type": String(type_id), "t": snappedf(_seconds, 0.1), "x": snappedf(pos.x, 0.1), "z": snappedf(pos.z, 0.1)})


func _finish() -> void:
	if _finished:
		return
	_finished = true
	TimeManager.reset_time_scale()
	var rows: Array = []
	var culled := 0
	var arrived := 0
	var worst := 0.0
	for i in _units.size():
		var unit := _units[i]
		var track := _tracks[i]
		var end := "alive"
		if not is_instance_valid(unit):
			end = "gone"
			culled += 1
		elif unit.is_dead:
			end = "dead"
		if track.arrived_at >= 0.0:
			arrived += 1
		worst = maxf(worst, track.max_stall)
		rows.append({"end": end, "max_stall": track.max_stall, "stall_at": [snappedf(track.stall_at.x, 0.1), snappedf(track.stall_at.z, 0.1)],
				"stall_state": track.stall_state, "arrived_at": snappedf(track.arrived_at, 0.1), "reach_at": snappedf(track.get("reach_at", -1.0), 0.1), "grace_s": snappedf(track.grace_s, 0.1),
				"final": [snappedf(unit.global_position.x, 0.1), snappedf(unit.global_position.z, 0.1)] if is_instance_valid(unit) else []})
	var result := {"lane": lane, "hero_z": hero_z if hero_z != INF else null, "hero_x": hero_x, "count": count, "unit": String(unit_id), "wave": wave,
			"seed": seed_value, "seconds": snappedf(_seconds, 0.1), "arrived": arrived, "culled": culled, "worst_stall": worst,
			"events": _events, "units": rows}
	if not _grid_rows.is_empty():
		result = {"lane": lane, "count": count, "unit": String(unit_id), "wave": wave, "grid": _grid_rows}
	var line := JSON.stringify(result)
	print("[cross] RESULT ", line)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(line)
			f.close()
	get_tree().quit(0)
