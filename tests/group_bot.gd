extends "res://tests/cheat_main.gd"
## Group bot: the commander alone against one group of units, to measure how often a player of the
## target level dies to it. One process plays one fight and writes one JSON line.
## Nothing reaches the save, the cloud or the leaderboard (see cheat_main.gd).
##
## Arguments after "--" on the command line:
##   --seed=N       fight seed (default 1): picks the units and their rolls
##   --group=c3     3 C units of the block
##   --group=b5     1 B unit and 4 weaker ones
##   --group=x10    6 C, 3 B and 1 A unit of the block
##   --block=1..6   block of five waves: the units, their wave scale and the commander level come
##                  from the first wave of the block
##   --speed=N      time scale, 1..3 (default 3)
##   --damage-mult=X  extra factor on unit damage (default 1), to see how a change would move the
##                  death rates before it goes into the balance sheet
##   --strong-damage-mult=X  the same on B and A units only (default 1)
##   --out=PATH     append the JSON line to this file too (default: print only)
##
## The commander has only its sword and its dodge: no skills, no Battle Cry, no towers. It swings at
## the nearest unit and dodges a telegraphed swing or blast it stands in. Every unit is taunted onto
## the commander all fight long, so the group fights it instead of walking to the Fortress. The
## wave clock is stopped, so no wave comes in. The fight ends when the commander dies, when the
## group is dead, or after MAX_SECONDS game seconds.

const MAX_SECONDS := 90.0
const SPAWN_RADIUS := 8.0
const REACH := 1.8
const WALK_SPEED := 5.0
## Game seconds before the hit when the bot dodges a telegraph; under the dodge i-frames (0.3 s).
const DODGE_LEAD := 0.2
## Extra distance around a telegraph area that still counts as inside it.
const DODGE_MARGIN := 0.5
## A common swing faster than this is not dodged although it shows its cone, so results stay
## comparable with the runs made when only slow swings showed one.
const QUICK_SWING := 0.6

## First wave and commander level at its start (target_levels in balance/balance.xlsx) of each block.
const BLOCK_WAVE := [1, 6, 11, 16, 21, 26]
const BLOCK_LEVEL := [0, 15, 28, 33, 39, 42]
## Units of each block by group (target_roster and target_groups in balance/balance.xlsx).
const BLOCK_UNITS := [
	{"C": [&"grunt", &"archer", &"suicide_squad"], "B": [], "A": []},
	{"C": [&"archer", &"grunt", &"suicide_squad"], "B": [&"undead"], "A": []},
	{"C": [&"archer", &"suicide_squad", &"grunt"], "B": [&"assassin", &"undead"], "A": []},
	{"C": [&"archer", &"suicide_squad"], "B": [&"rider", &"captain", &"assassin", &"undead"], "A": []},
	{"C": [&"archer"], "B": [&"sniper", &"assassin", &"rider", &"captain", &"undead"], "A": [&"brute"]},
	{"C": [&"archer"], "B": [&"sniper", &"assassin", &"captain", &"rider", &"undead"], "A": [&"knight"]},
]

var seed_value := 1
var group := &"c3"
var block := 1
var speed := 3
var damage_mult := 1.0
var strong_damage_mult := 1.0
var out_path := ""

var _wm: WaveManager
var _commander: Node3D
var _units: Array[Enemy] = []
var _rng := RandomNumberGenerator.new()
var _started := false
var _finished := false
var _seconds := 0.0
var _hp_min := 0
## Game seconds left until each planned dodge.
var _dodges: Array[Dictionary] = []
var _dodge_count := 0
var _ids: Array[String] = []
var _damage_dealt := 0
## Physics frames to wait before the fight, so the navigation map has synced.
var _setup_frames := 20
var _nav_map := RID()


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
	_rng.seed = hash([seed_value, String(group), block])
	EventBus.telegraph_started.connect(_on_telegraph)
	EventBus.melee_telegraph_started.connect(_on_melee_telegraph)
	EventBus.commander_died.connect(func() -> void: _finish(true))


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		var value := parts[1] if parts.size() > 1 else ""
		match parts[0]:
			"seed": seed_value = int(value)
			"group": group = StringName(value)
			"block": block = clampi(int(value), 1, BLOCK_WAVE.size())
			"speed": speed = clampi(int(value), 1, 3)
			"damage-mult": damage_mult = maxf(0.0, float(value))
			"strong-damage-mult": strong_damage_mult = maxf(0.0, float(value))
			"out": out_path = value


func _start_run() -> void:
	super._start_run()
	# No wave may come in: the fight is the group alone.
	_wm.set_physics_process(false)
	_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
	var tracker := _wm.get_xp_tracker() as XpTracker
	var level: int = BLOCK_LEVEL[block - 1]
	var xp := 0
	for n in range(1, level + 1):
		xp += tracker.stats.get_xp_to_level(n)
	tracker.add_xp(float(xp))
	var health := _commander.get(&"health") as HealthComponent
	health.hp = health.max_hp
	_hp_min = health.hp
	_started = true


func _pick_units() -> Array[StringName]:
	var units: Dictionary = BLOCK_UNITS[block - 1]
	var weak: Array = units["C"] if not units["C"].is_empty() else units["B"]
	var result: Array[StringName] = []
	match group:
		&"c3":
			for i in 3:
				result.append(weak[_rng.randi() % weak.size()])
		&"b5":
			if units["B"].is_empty():
				return result
			result.append(units["B"][_rng.randi() % units["B"].size()])
			for i in 4:
				result.append(weak[_rng.randi() % weak.size()])
		&"x10":
			# 6 C, 3 B and 1 A, so every block is measured on the same mix; a block with no B or A
			# fills those places from the group below.
			var strong: Array = units["B"] if not units["B"].is_empty() else weak
			var top: Array = units["A"] if not units["A"].is_empty() else strong
			for i in 6:
				result.append(weak[_rng.randi() % weak.size()])
			for i in 3:
				result.append(strong[_rng.randi() % strong.size()])
			result.append(top[_rng.randi() % top.size()])
	return result


## The fight takes place halfway down the main lane, where units walk, on the navigation mesh.
func _place_fight() -> void:
	_nav_map = get_viewport().world_3d.navigation_map
	var path := _wm.get_zone_lane_curve(_wm.get_wave_zone(1))
	if path != null and path.curve != null and path.curve.get_baked_length() > 0.0:
		var middle := path.to_global(path.curve.sample_baked(path.curve.get_baked_length() * 0.5))
		_commander.global_position = _on_nav(middle)
	_spawn_group()
	TimeManager.set_time_scale(speed)
	print("[group] seed %d, group %s, block %d, level %d, at %s, units %s" % [seed_value, group, block, (_wm.get_xp_tracker() as XpTracker).commander_level, _commander.global_position, _ids])


func _on_nav(point: Vector3) -> Vector3:
	if not _nav_map.is_valid() or NavigationServer3D.map_get_regions(_nav_map).is_empty():
		return point
	var closest := NavigationServer3D.map_get_closest_point(_nav_map, point)
	# A map that has not synced yet answers the origin.
	return point if closest == Vector3.ZERO else closest


func _spawn_group() -> void:
	var wave: int = BLOCK_WAVE[block - 1]
	var ids := _pick_units()
	for i in ids.size():
		var scene := _wm.get_enemy_scene(ids[i])
		if scene == null:
			continue
		var enemy := scene.instantiate() as Enemy
		var angle := TAU * float(i) / float(ids.size()) + _rng.randf() * 0.3
		enemy.position = _on_nav(_commander.global_position + Vector3(cos(angle), 0.0, sin(angle)) * SPAWN_RADIUS)
		enemy.spawn_grace = false
		enemy.is_in_spawn_zone = false
		var weak: Array = BLOCK_UNITS[block - 1]["C"]
		var factor := damage_mult * (1.0 if weak.has(ids[i]) else strong_damage_mult)
		_wm.apply_wave_scale_to(enemy, wave, 1.0, factor)
		enemy.hero_rng.seed = hash([seed_value, "hero", i])
		var parent: Node = _wm.enemy_container if _wm.enemy_container != null else _wm
		parent.add_child(enemy)
		_units.append(enemy)
		_ids.append(String(ids[i]))
		if enemy.health != null:
			enemy.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: _damage_dealt += amount)


func _physics_process(delta: float) -> void:
	if _finished or not _started or not is_inside_tree():
		return
	if _setup_frames > 0:
		_setup_frames -= 1
		if _setup_frames == 0:
			_place_fight()
		return
	if _commander == null or not is_instance_valid(_commander) or bool(_commander.get(&"is_dead")):
		_finish(true)
		return
	_seconds += delta
	var health := _commander.get(&"health") as HealthComponent
	_hp_min = mini(_hp_min, health.hp)
	var alive: Array[Enemy] = []
	for unit in _units:
		if is_instance_valid(unit) and not unit.is_dead:
			alive.append(unit)
			unit.apply_commander_taunt(_commander, 2.0)
	if alive.is_empty():
		_finish(false)
		return
	if _seconds >= MAX_SECONDS:
		_finish(false, true)
		return
	_run_dodges(delta)
	_fight(alive, delta)


func _fight(alive: Array[Enemy], delta: float) -> void:
	if bool(_commander.get(&"is_dodging")):
		return
	var target: Enemy = null
	var best := INF
	for unit in alive:
		var d := unit.global_position.distance_squared_to(_commander.global_position)
		if d < best:
			best = d
			target = unit
	var to := target.global_position - _commander.global_position
	to.y = 0.0
	if OS.has_environment("BOT_TRACE") and Engine.get_physics_frames() % 60 == 0:
		print("[group] t %.1f hero %s target %s dist %.2f attacking %s state %s" % [_seconds, _commander.global_position, target.global_position, to.length(), _commander.get(&"is_attacking"), target.current_state])
	if to.length() > REACH:
		_commander.global_position += to.normalized() * WALK_SPEED * delta
	_commander.call(&"face_toward", to)
	if not bool(_commander.get(&"is_attacking")):
		_commander.call(&"_try_attack")


## Plans a dodge for a blast or stomp circle the commander stands in.
func _on_telegraph(_kind: StringName, position: Vector3, radius: float, duration: float) -> void:
	if _commander == null or not is_instance_valid(_commander):
		return
	var flat := _commander.global_position - position
	flat.y = 0.0
	if flat.length() <= radius + DODGE_MARGIN:
		_plan_dodge(position, duration)


## Plans a dodge for a telegraphed swing that reaches the commander from the front of the unit.
func _on_melee_telegraph(kind: StringName, origin: Vector3, forward: Vector3, reach: float,
		_arc_deg: float, _width: float, duration: float) -> void:
	if kind == Enemy.SWING_MARK and duration < QUICK_SWING:
		return
	if _commander == null or not is_instance_valid(_commander):
		return
	var to := _commander.global_position - origin
	to.y = 0.0
	if to.length() <= reach + DODGE_MARGIN and to.dot(forward) >= 0.0:
		_plan_dodge(origin, duration)


func _plan_dodge(from: Vector3, duration: float) -> void:
	_dodges.append({"left": maxf(0.0, duration - DODGE_LEAD), "from": from})


func _run_dodges(delta: float) -> void:
	for i in range(_dodges.size() - 1, -1, -1):
		_dodges[i]["left"] -= delta
		if _dodges[i]["left"] > 0.0:
			continue
		var from: Vector3 = _dodges[i]["from"]
		_dodges.remove_at(i)
		# With no move key held the dodge steps back from the aim, so aim at the threat.
		var toward := from - _commander.global_position
		toward.y = 0.0
		if toward.length() > 0.01:
			_commander.set(&"aim_dir", toward.normalized())
		var before := bool(_commander.get(&"is_dodging"))
		_commander.call(&"_try_dodge", get_viewport().get_camera_3d())
		if not before and bool(_commander.get(&"is_dodging")):
			_dodge_count += 1


func _finish(died: bool, timed_out: bool = false) -> void:
	if _finished:
		return
	_finished = true
	TimeManager.reset_time_scale()
	var alive := 0
	for unit in _units:
		if is_instance_valid(unit) and not unit.is_dead:
			alive += 1
	var tracker := _wm.get_xp_tracker() as XpTracker
	var row := {
		"seed": seed_value, "group": String(group), "block": block, "damage_mult": damage_mult, "strong_damage_mult": strong_damage_mult, "wave": BLOCK_WAVE[block - 1],
		"level": tracker.commander_level, "units": _ids, "died": died, "timed_out": timed_out,
		"seconds": snappedf(_seconds, 0.1), "hero_hp_min": _hp_min, "units_left": alive, "dodges": _dodge_count, "damage_dealt": _damage_dealt,
	}
	var line := JSON.stringify(row)
	print("[group] RESULT ", line)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(line)
			f.close()
	get_tree().quit(0)
