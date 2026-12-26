extends "res://tests/tower_skill_test.gd"
## Measures the damage per second of the commander and of one tower in the real run scene.
## Run headless at a fixed step, so game time runs as fast as it can:
##   godot --headless --fixed-fps 60 --path . res://tests/dps_bench.tscn -- jobs=<jobs.json> out=<out.json>
## jobs is a list of {id, kind, ...}:
##   commander: level, skills [{id, level, high}], stats {card: level}, crowd (bool), seconds,
##              tower {type, level, cards} (optional, shoots the same targets)
##   tower:     type, level, cards {card: level}, crowd, seconds
##   team:      towers [{type, level}] one per wall slot, cards {card: level}, size (enemies pulled together), seconds
##   hp:        waves [..]: max HP of every unit, elite and boss of those waves in the campaign
## Targets are grunts held in place with a huge HP pool; damage is the HP they lost.

const HUGE_HP := 1000000000
## One target, and four more packed round it for the crowd (metres: out, across).
const CLUSTER: Array[Vector2] = [Vector2.ZERO, Vector2(0.3, 1.1), Vector2(0.3, -1.1), Vector2(1.4, 0.6), Vector2(1.4, -0.6)]
const SWORD_DISTANCE := 1.7
const TOWER_DISTANCE := 10.0
## Seconds a job runs before it is measured.
const WARM_UP := 3.0

var _dummies: Array[Enemy] = []
var _hero: CharacterBody3D
var _home := Vector3.ZERO
var _out := Vector3.RIGHT
var _drive := false
var _casts: Dictionary = {}


func _start_run() -> void:
	super()
	_run_jobs.call_deferred()


func _run_jobs() -> void:
	_fix_ghost_sword()
	# Plain tower numbers: no +20% of a commander standing near.
	GameConfig.frontline_aura_radius = 0.0
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=", true, 1)
		if pair.size() == 2:
			args[pair[0]] = pair[1]
	var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string(args.get("jobs", "")))
	await _wait(2.0)
	_hero = get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	_out = fortress.global_basis.x.normalized()
	_home = _hero.global_position
	EventBus.skill_cast.connect(func(id: StringName, _slot: int, _level: int, _at: Vector3, _size: float) -> void:
		_casts[id] = int(_casts.get(id, 0)) + 1)
	var results := []
	for job: Dictionary in jobs:
		var result := {}
		match String(job.kind):
			"commander":
				result = await _measure_commander(job)
			"tower":
				result = await _measure_tower(job)
			"team":
				result = await _measure_team(job)
			"hp":
				result = await _read_hp(job)
		result.id = job.id
		results.append(result)
	var file := FileAccess.open(args.get("out", ""), FileAccess.WRITE)
	file.store_string(JSON.stringify(results))
	file.close()
	get_tree().quit()


func _measure_commander(job: Dictionary) -> Dictionary:
	reset_test()
	for slot in slots():
		remove_tower(slot.slot_id)
	# Nothing of the job before may stay: its stat cards, buffs and running skill effects.
	for node in _hero.get_parent().get_children():
		if node is TimedSkill:
			node.queue_free()
	await _wait(1.0)
	_hero.stat_block.clear_all()
	_casts.clear()
	_hero._on_level_up(int(job.level), 0)
	var state := _run_state().skill_state
	state.reset()
	var rewards := get_tree().get_first_node_in_group(&"reward_service") as RewardService
	var slot := 0
	for skill: Dictionary in job.get("skills", []):
		rewards.grant(rewards.find_card_data(StringName(skill.id)), slot, int(skill.level),
				rewards.config.tier_of(StringName(skill.id)) + (1 if skill.get("high", false) else 0))
		slot += 1
	for id: String in job.get("stats", {}):
		var data := rewards.find_card_data(StringName(id))
		rewards.grant(data, -1, int(job.stats[id]))
		EventBus.reward_picked.emit(data.id, &"STAT", int(job.stats[id]))
	_hero.skill_runner.reset_cooldowns()
	await _place_dummies(_home + _out * SWORD_DISTANCE, job.crowd)
	if job.has("tower"):
		var tower := place_tower(slots()[0].slot_id, StringName(job.tower.type))
		tower.apply_level(int(job.tower.level))
		for id: String in job.tower.get("cards", {}):
			set_card_level(StringName(id), int(job.tower.cards[id]))
	_drive = true
	var result := await _record(float(job.seconds))
	_drive = false
	result.casts = _casts.duplicate()
	result.sword_mult = _hero.get_sword_dealt_mult()
	return result


func _measure_tower(job: Dictionary) -> Dictionary:
	reset_test()
	for slot in slots():
		remove_tower(slot.slot_id)
	await _wait(0.1)
	var spot := slots()[0]
	await _place_dummies(Vector3(spot.global_position.x, 0.0, spot.global_position.z) + _out * TOWER_DISTANCE, job.crowd)
	var tower := place_tower(spot.slot_id, StringName(job.type))
	tower.apply_level(int(job.level))
	for id: String in job.get("cards", {}):
		set_card_level(StringName(id), int(job.cards[id]))
	return await _record(float(job.seconds))


## Several towers on one packed group in front of the middle of the wall slots.
func _measure_team(job: Dictionary) -> Dictionary:
	reset_test()
	for slot in slots():
		remove_tower(slot.slot_id)
	await _wait(0.1)
	var middle := Vector3.ZERO
	for slot in slots():
		middle += slot.global_position / float(slots().size())
	middle.y = 0.0
	await _place_dummies(middle + _out * TOWER_DISTANCE, true, int(job.size))
	for i in job.towers.size():
		place_tower(slots()[i].slot_id, StringName(job.towers[i].type)).apply_level(int(job.towers[i].level))
	for id: String in job.get("cards", {}):
		set_card_level(StringName(id), int(job.cards[id]))
	var result := await _record(float(job.seconds))
	result.far = slots().map(func(slot: Slot) -> float: return snappedf(slot.global_position.distance_to(_dummies[0].global_position), 0.1))
	return result


## Runs the scene for seconds and returns the damage of each dummy per second, with the average
## wound and commander mark they carried.
func _record(seconds: float) -> Dictionary:
	await _wait(WARM_UP)
	for e in _dummies:
		e.health.hp = HUGE_HP
	_casts.clear()
	var frames := int(seconds * Engine.physics_ticks_per_second)
	var wound := 0.0
	var mark := 0.0
	for i in frames:
		await get_tree().physics_frame
		for e in _dummies:
			wound += e.wound_pct
			mark += e.mark_pct
	var damage := 0.0
	var first := 0.0
	for i in _dummies.size():
		var lost := float(HUGE_HP - _dummies[i].health.hp)
		damage += lost
		if i == 0:
			first = lost
	var samples := float(frames * _dummies.size())
	return {"dps": damage / seconds, "dps_first": first / seconds, "wound": wound / samples, "mark": mark / samples}


## size over 0 packs that many in a spiral, as a pull leaves them, instead of the usual one or five.
func _place_dummies(at: Vector3, crowd: bool, size := 0) -> void:
	clear_enemies()
	_dummies.clear()
	await _wait(0.1)
	var across := _out.cross(Vector3.UP)
	for i in (size if size > 0 else CLUSTER.size() if crowd else 1):
		var enemy := (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate() as Enemy
		var spot := Vector2.from_angle(i * 2.4) * 0.6 * sqrt(i) if size > 0 else CLUSTER[i]
		_waves()._place_spawned_unit(enemy, at + _out * spot.x + across * spot.y, 1, false)
		enemy.spawn_grace = false
		enemy.is_in_spawn_zone = false
		enemy.reward_scale = Vector4.ZERO
		enemy.health.max_hp = HUGE_HP
		enemy.health.hp = HUGE_HP
		# Held in place; the bench ticks its burn, wound and mark.
		enemy.set_physics_process(false)
		_dummies.append(enemy)
	await _wait(0.1)


func _physics_process(delta: float) -> void:
	for e in _dummies:
		if is_instance_valid(e):
			e._tick_status(delta)
	if not _drive or _hero == null:
		return
	var foe := _dummies[0].global_position
	_hero.health.hp = _hero.health.max_hp
	if not _hero.is_using_skill and not _hero.is_attacking:
		_hero.global_position = _home
	_hero.velocity = Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var motion := InputEventMouseMotion.new()
		motion.position = camera.unproject_position(foe)
		motion.global_position = motion.position
		get_viewport().push_input(motion)
	var dir: Vector3 = foe - _hero.global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else _out
	for slot in 3:
		if _hero.can_cast_skill(slot):
			_hero._try_skill(slot, dir, foe)
	_hero.aim_dir = dir
	_hero.aim_point = foe
	_hero._try_attack()


## {wave: {hp: {unit: max HP}, elite: {unit: max HP}, counts: {unit: n}, boss: [id, max HP]}}
func _read_hp(job: Dictionary) -> Dictionary:
	var waves := _waves()
	var out := {}
	for number: float in job.waves:
		var w := int(number)
		var entry := {"hp": {}, "elite": {}, "counts": {}}
		for unit: Dictionary in waves.generate_wave_composition(w, 1):
			var scene := unit.get("scene") as PackedScene
			if scene == null:
				continue
			for elite: bool in [false, true]:
				var enemy := scene.instantiate() as Enemy
				if enemy.is_boss():
					enemy.free()
					break
				waves._place_spawned_unit(enemy, waves.random_spawn_zone_point(w), w, elite)
				var id := String(enemy.data.id)
				entry["elite" if elite else "hp"][id] = enemy.health.max_hp
				if not elite:
					entry.counts[id] = int(entry.counts.get(id, 0)) + 1
				enemy.queue_free()
		if waves.is_boss_wave(w):
			wave = w
			spawn_boss()
			await _wait(0.1)
			for node in get_tree().get_nodes_in_group(&"enemy"):
				var boss := node as Enemy
				if boss != null and boss.is_boss() and not boss.is_queued_for_deletion():
					entry.boss = [String(boss.data.id), boss.health.max_hp, boss.health.hp]
			clear_enemies()
			await _wait(0.1)
		out[str(w)] = entry
	return {"waves": out}


func _wait(seconds: float) -> void:
	for i in int(ceilf(seconds * Engine.physics_ticks_per_second)):
		await get_tree().physics_frame


## The sword shape PR 380 writes into the material; set here so Blade Rain does not flood the log headless.
func _fix_ghost_sword() -> void:
	var material := load("res://art/materials/skill_ghost_sword.tres") as ShaderMaterial
	for pair: Array in [[&"blade_half", 0.14], [&"blade_end", 0.72], [&"guard_end", 0.77], [&"grip_half", 0.07],
			[&"grip_end", 0.92], [&"pommel_r", 0.045]]:
		material.set_shader_parameter(pair[0], pair[1])
