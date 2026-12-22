extends DemonBossTest
## The Chained Dragon left to its own mind on the real level, some 40 game seconds in each stage against a commander
## that keeps moving, with a few demons round it: every move comes up over the three stages and nearly all in each (a
## stage has time for about two picks a move, so chance may leave one out), it never leaves the floor or
## enters the barrier, and on the chain it never leaves the chain.

const HOME_DEG := 79.0
const DEMONS := preload("res://levels/dark_point/dark_point_game.gd").DEMONS
const SECONDS := 42.0
## The last stage has more to show.
const LAST_SECONDS := 56.0
## Game seconds between two demons that come by, as they do in a wave.
const ESCORT_EVERY := 7.0
## Metres a second the commander strolls at.
const STROLL := 3.0

var _wanted := Vector3.ZERO
var _walk := RandomNumberGenerator.new()
## Every move asked for, and whether it came up in any stage.
var _came_up: Dictionary[StringName, bool] = {}


func run() -> void:
	_walk.seed = 3
	await test_stage(1, 0.95, 1.0, [&"chain_lunge", &"chain_sweep", &"binding_breath", &"chain_stakes", &"chain_hook", &"demon_chains"])
	await test_stage(2, 0.6, 1.0, [&"chain_sweep", &"binding_breath", &"chain_stakes", &"chain_hook", &"rush", &"demon_chains"])
	await test_stage(3, 0.3, 0.08, [&"dive", &"binding_breath", &"chain_hook", &"rush", &"free_roar", &"chain_stakes", &"chain_sweep", &"demon_chains"])
	var never := _came_up.keys().filter(func(id: StringName) -> bool: return not _came_up[id])
	assert_true(never.is_empty(), "every move comes up in the fight (missing %s)" % [never])


func _demon(point: Vector3) -> void:
	var unit := (DEMONS[&"life_trader"] as PackedScene).instantiate() as Enemy
	unit.position = point
	level.add_child(unit)
	unit.apply_wave_scale(1.0, 1.0, 1.0, 5)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.change_state(Enums.EnemyState.ADVANCE)


## A walk from point to point of the crossway, never far from the dragon.
func _stroll(boss: ChainedDragon) -> void:
	var here := commander.global_position * Vector3(1.0, 0.0, 1.0)
	if flat(here, _wanted) < 0.4 or flat(_wanted, boss.global_position) > 13.0:
		var out := Vector3.FORWARD.rotated(Vector3.UP, _walk.randf() * TAU) * _walk.randf_range(3.0, 10.0)
		_wanted = boss.floor_spot(boss.global_position + out)
	if commander.status.strength(StatusComponent.STUN) > 0.0:
		return
	var to := (_wanted - here).limit_length(STROLL * get_physics_process_delta_time())
	commander.global_position += to


func test_stage(stage: int, share: float, last_share: float, wanted: Array[StringName]) -> void:
	await put_commander(at(30.0, HOME_DEG))
	_wanted = commander.global_position
	for i in 3:
		_demon(at(33.0, HOME_DEG + 4.0 + i * 4.0))
	var boss := spawn_boss(&"chained_dragon", at(31.0, HOME_DEG + 14.0), false) as ChainedDragon
	set_hp_share(boss, share)
	var used := {}
	var seen := {"near": INF, "off": 0.0, "chain": 0.0, "up": 0, "down": 0, "was": false, "hurt": 0, "planted": 0, "still": false}
	boss.move_started.connect(func(id: StringName) -> void: used[id] = used.get(id, 0) + 1)
	var clock := [0.0]
	var next_escort := [ESCORT_EVERY]
	var seconds := LAST_SECONDS if stage == 3 else SECONDS
	await until(func() -> bool:
		clock[0] += get_physics_process_delta_time()
		_stroll(boss)
		if clock[0] > next_escort[0]:
			next_escort[0] += ESCORT_EVERY
			_demon(boss.floor_spot(boss.global_position - boss._facing() * 5.0))
		seen.hurt += commander.health.max_hp - commander.health.hp
		commander.health.hp = commander.health.max_hp
		seen.near = minf(seen.near, flat(boss.global_position, Vector3.ZERO))
		seen.off = maxf(seen.off, flat(boss.global_position, boss.floor_spot(boss.global_position)))
		if boss.airborne != seen.was:
			seen["up" if boss.airborne else "down"] += 1
			seen.was = boss.airborne
		var tether := boss.tether()
		if tether != null and tether.planted:
			seen.chain = maxf(seen.chain, flat(boss.global_position, tether.global_position))
			seen.planted += 0 if seen.still else 1
		seen.still = tether != null and tether.planted
		if clock[0] > seconds * 0.8 and last_share < 1.0 and boss.get_hp_fraction() > last_share:
			set_hp_share(boss, last_share)
		return false, seconds)
	print("alone: stage %d %s, moves %s" % [stage, seen, used])
	var missing := wanted.filter(func(id: StringName) -> bool: return not used.has(id))
	for id in wanted:
		_came_up[id] = _came_up.get(id, false) or used.has(id)
	assert_true(boss.stage == stage and missing.size() <= 1, "stage %d: its moves come up by themselves (missing %s)" % [stage, missing])
	assert_true(seen.near > 7.5 and seen.off < 1.0, "stage %d: it never leaves the floor or enters the barrier" % stage)
	assert_true(seen.hurt > 0, "stage %d: a commander that only strolls bleeds" % stage)
	if stage == 1:
		assert_true(seen.planted >= 1 and seen.chain <= boss.own().chain_length + 0.02, "on the chain it stays on the chain (%.2f m)" % seen.chain)
	assert_true(used.get(&"break_leg_chain", 0) == (1 if stage >= 2 else 0) and used.get(&"break_wing_chain", 0) == (1 if stage >= 3 else 0),
			"stage %d: each chain broke once" % stage)
	if stage == 3:
		assert_true(seen.up >= 1 and seen.down >= 1 and used.get(&"free_roar", 0) == 1, "it rises, comes down, and roars once")
	await clean()
