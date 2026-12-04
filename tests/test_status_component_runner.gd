extends Node3D
## W12-NG8: Stun, Slow and tower fire slow (CMB-12..17, TWR-19, EN-28, HUD-38; tests ST1-ST6).
## Frost, Burn and Stomp Stun (ST7) stay in their own runners.

const COMMANDER_SCENE := preload("res://entities/commander/commander.tscn")
const POOL_SCENE := preload("res://entities/enemy/poison_pool.tscn")
const CENTIPEDE_DATA: CentipedeBossData = preload("res://data/bosses/skeletal_centipede_boss.tres")
const ARROW_TOWER := preload("res://entities/tower/arrow.tscn")
const CANNON_TOWER := preload("res://entities/tower/cannon.tscn")
const BARRICADE_TOWER := preload("res://entities/tower/barricade.tscn")
const HEAL_STATION := preload("res://entities/tower/heal_station.tscn")
const SHOT_SCENE := preload("res://entities/projectile/enemy_projectile.tscn")
const SNIPER: EnemyData = preload("res://data/enemies/sniper.tres")
const STATUS_ROW := preload("res://ui/hud/parts/status_row.tscn")

var passes := 0
var fails := 0
var _events: Array = []
var _run_state: RunState
var _commander: CharacterBody3D


func _ready() -> void:
	EventBus.status_effect_changed.connect(
		func(kind: StringName, id: StringName, effect: StringName, active: bool, duration: float) -> void:
			_events.append([kind, id, effect, active, duration]))
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	_run_state = RunState.new()
	add_child(_run_state)
	_commander = COMMANDER_SCENE.instantiate()
	add_child(_commander)
	_commander.set_physics_process(false)
	for child in _commander.get_children():
		child.set_physics_process(false)
	await get_tree().process_frame

	test_component_rules()
	await test_poison_pool()
	test_stun()
	test_not_cleared()
	test_hazard_isolation()
	await test_sniper_shots()
	test_tower_cooldown_and_removal()
	await test_hud_and_clock()

	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _reset() -> void:
	_commander.status.clear()
	_commander.health.restore_state(100.0, 100, 0.0)
	_events.clear()


func _tick(seconds: float) -> void:
	_commander._update_cooldowns_and_timers(seconds)


func test_component_rules() -> void:
	var s := StatusComponent.new(StatusComponent.TARGET_COMMANDER)
	_events.clear()
	s.apply(&"SLOW", 0.4, 2.0, 3.0)
	s.tick(1.0)
	s.apply(&"SLOW", 0.2, 0.5, 3.0)
	assert_true(s.strength(&"SLOW") == 0.4 and is_equal_approx(s.time_left(&"SLOW"), 1.0), "weaker, shorter hit keeps strength and time")
	s.apply(&"SLOW", 0.6, 2.5, 3.0)
	assert_true(s.strength(&"SLOW") == 0.6 and s.time_left(&"SLOW") == 2.5, "strongest strength wins and the longer time refreshes")
	s.apply(&"SLOW", 0.4, 99.0, 3.0)
	assert_true(s.time_left(&"SLOW") == 3.0, "time is clamped to the maximum")
	_events.clear()
	s.tick(3.1)
	assert_true(not s.has(&"SLOW") and _events == [[&"COMMANDER", &"", &"SLOW", false, 0.0]], "ending announces once")


func test_poison_pool() -> void:
	_reset()
	var base: float = _commander.get_stat(&"move_speed", 6.0)
	var pool := POOL_SCENE.instantiate() as PoisonPool
	pool.setup(self, 1, CENTIPEDE_DATA)
	add_child(pool)
	pool.set_physics_process(false)
	pool.global_position = _commander.global_position
	await get_tree().physics_frame
	await get_tree().physics_frame
	pool._hurt_targets()
	assert_true(_commander.status.has(&"SLOW") and is_equal_approx(_commander.get_move_speed(), base * 0.6), "ST1: standing in the pool slows by 40%")
	_tick(1.0)
	pool._hurt_targets()
	pool._hurt_targets()
	assert_true(_commander.status.time_left(&"SLOW") == 3.0 and is_equal_approx(_commander.get_move_speed(), base * 0.6), "ST1: staying only refreshes, no stacking")
	pool.free()
	_tick(2.9)
	assert_true(_commander.status.has(&"SLOW"), "ST1: the slow lasts after leaving")
	_tick(0.2)
	assert_true(not _commander.status.has(&"SLOW") and is_equal_approx(_commander.get_move_speed(), base), "ST1: gone within 3 s of leaving")


func test_stun() -> void:
	_reset()
	_events.clear()
	assert_true(_commander.apply_stun(5.0) and _commander.status.time_left(&"STUN") == 1.5, "ST3: stun capped at 1.5 s")
	assert_true(_events.back() == [&"COMMANDER", &"", &"STUN", true, 1.5], "ST6: stun start is announced")
	_tick(1.6)
	assert_true(not _commander.is_stunned and _events.back()[3] == false, "ST6: stun end is announced")
	assert_true(not _commander.apply_stun(1.0), "ST3: refused during immunity")
	_tick(2.9)
	assert_true(not _commander.apply_stun(1.0), "ST3: immunity lasts 3 s")
	_tick(0.2)
	assert_true(_commander.apply_stun(1.0), "ST3: stun works after immunity")


func test_not_cleared() -> void:
	_reset()
	_commander.apply_slow_status()
	_commander.apply_stun(1.5)
	_commander.is_dodging = true
	_commander.is_dodging = false
	_commander._on_mode_changed(&"COMMANDER")
	assert_true(_commander.status.has(&"SLOW") and _commander.is_stunned, "ST4: mode switch clears nothing")
	_commander.status.clear()
	assert_true(not _commander.apply_slow_status() and not _commander.apply_stun(1.0), "ST4: Commander mode takes no new effect")
	_commander._on_mode_changed(&"FRONTLINE")
	_commander.apply_slow_status()
	_commander.health.heal(50)
	_commander._apply_weapon(&"swift")
	assert_true(_commander.status.has(&"SLOW"), "ST4: healing and weapon swap keep the slow")
	_commander._apply_weapon(&"sword_base")


func _enter_room() -> void:
	EventBus.hazard_trial_entered.emit(1, [&"grunt"])


func _leave_room() -> void:
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)


func test_hazard_isolation() -> void:
	_reset()
	_enter_room()
	_commander.apply_slow_status()
	_commander.apply_stun(1.5)
	_events.clear()
	_leave_room()
	assert_true(not _commander.status.has(&"SLOW") and not _commander.is_stunned, "HZ: room effects do not leave the room")
	assert_true(_events.filter(func(e: Array) -> bool: return not e[3]).size() == 2, "HZ: leaving announces both ends")
	_commander.apply_slow_status()
	_tick(1.0)
	_enter_room()
	assert_true(_commander.status.has(&"SLOW"), "HZ: the room copy starts with the entry effects")
	_tick(5.0)
	_leave_room()
	assert_true(is_equal_approx(_commander.status.time_left(&"SLOW"), 2.0), "HZ: the entry time comes back unchanged")
	_commander.status.clear()
	_commander.apply_stun(0.5)
	_tick(0.6)
	_enter_room()
	_tick(10.0)
	_leave_room()
	assert_true(_commander.status.immunity_left(&"STUN") > 2.0, "HZ: stun immunity is restored too")


func _tower(scene: PackedScene, at: Vector3) -> Tower:
	var tower := scene.instantiate() as Tower
	tower.position = at
	add_child(tower)
	tower.slot_id = &"test_slot"
	tower.set_physics_process(false)
	return tower


## A shot as the Sniper makes it, put on the target.
func _shoot(target: Node, data: EnemyData = SNIPER) -> void:
	var shot := SHOT_SCENE.instantiate() as Projectile
	add_child(shot)
	shot.set_physics_process(false)
	shot.tower_fire_slow_pct = data.tower_fire_slow_pct
	shot.tower_fire_slow_duration = data.tower_fire_slow_duration
	shot.source_is_enemy = true
	shot._apply_hit(target)
	shot.free()


func test_sniper_shots() -> void:
	assert_true(is_equal_approx(SNIPER.tower_fire_slow_pct, 0.3) and SNIPER.tower_fire_slow_duration == 5.0, "ST5: Sniper data is 30% for 5 s")
	# The whole path once: the Sniper fires and the arrow flies into the tower.
	var arrow := _tower(ARROW_TOWER, Vector3(20.0, 0.0, 0.0))
	var sniper := (load("res://entities/enemy/sniper.tscn") as PackedScene).instantiate() as Archer
	sniper.position = Vector3(20.0, 0.0, 10.0)
	add_child(sniper)
	sniper.set_physics_process(false)
	sniper.spawn_grace = false
	sniper.is_in_spawn_zone = false
	sniper.current_target = arrow
	sniper._execute_attack_action()
	for i in 90:
		if arrow.status.has(&"FIRE_SLOW"):
			break
		await get_tree().physics_frame
	assert_true(arrow.status.has(&"FIRE_SLOW") and is_equal_approx(arrow.get_fire_rate_mult(), 0.7), "ST5: a real Sniper arrow slows the Arrow tower")
	sniper.free()

	var cannon := _tower(CANNON_TOWER, Vector3(30.0, 0.0, 0.0))
	_events.clear()
	_shoot(cannon)
	assert_true(_events == [[&"TOWER", &"test_slot", &"FIRE_SLOW", true, 5.0]], "ST6: tower effect carries the slot id")
	cannon.status.tick(3.0)
	_shoot(cannon)
	assert_true(cannon.status.time_left(&"FIRE_SLOW") == 5.0 and is_equal_approx(cannon.get_fire_rate_mult(), 0.7), "ST5: a new hit only refreshes")

	for scene: PackedScene in [BARRICADE_TOWER, HEAL_STATION]:
		var other: Node = scene.instantiate()
		add_child(other)
		_events.clear()
		_shoot(other)
		assert_true(_events.is_empty(), "ST5: %s only loses HP" % other.name)
		other.free()
	_reset()
	_shoot(_commander)
	assert_true(_events.is_empty(), "ST5: the commander takes no effect")
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	assert_true(fortress == null or not fortress.has_method(&"apply_fire_slow"), "ST5: the Fortress cannot take it")
	var plain := _tower(ARROW_TOWER, Vector3(40.0, 0.0, 0.0))
	_shoot(plain, load("res://data/enemies/archer.tres"))
	assert_true(not plain.status.has(&"FIRE_SLOW"), "ST5: an Archer arrow slows nothing")
	arrow.free()
	cannon.free()
	plain.free()


func test_tower_cooldown_and_removal() -> void:
	var tower := _tower(ARROW_TOWER, Vector3(50.0, 0.0, 0.0))
	tower._cooldown = 1.0
	tower._physics_process(0.5)
	assert_true(is_equal_approx(tower._cooldown, 0.5), "cooldown runs at full speed")
	tower.apply_fire_slow(0.3, 5.0)
	tower._cooldown = 1.0
	tower._physics_process(0.5)
	assert_true(is_equal_approx(tower._cooldown, 0.65), "ST5: slowed cooldown is 1 / (rate x 0.7)")
	var mark := tower.get_node_or_null("FireSlowMark") as Node3D
	assert_true(mark != null and mark.visible, "the slowed tower shows a mark")
	var marks := tower.get_children().filter(func(c: Node) -> bool: return String(c.name).contains("SlowMark"))
	assert_true(marks.size() == 1, "the slowed tower has exactly one slow mark")
	tower._physics_process(5.0)
	assert_true(tower.get_fire_rate_mult() == 1.0 and not mark.visible, "ST5: it ends after 5 s")
	tower.apply_fire_slow(0.3, 5.0)
	_events.clear()
	tower.take_damage(DamageInfo.new(99999, Enums.DamageType.TRUE))
	assert_true(not tower.status.has(&"FIRE_SLOW") and _events.size() == 1 and not _events[0][3], "a ruined tower loses the effect")
	assert_true(not tower.apply_fire_slow(0.3, 5.0), "a ruined tower takes none")
	tower.free()
	var sold := _tower(ARROW_TOWER, Vector3(60.0, 0.0, 0.0))
	sold.apply_fire_slow(0.3, 5.0)
	_events.clear()
	sold.free()
	assert_true(_events.size() == 1 and not _events[0][3], "a sold or reclaimed tower ends the effect")


func test_hud_and_clock() -> void:
	_reset()
	var row := STATUS_ROW.instantiate()
	add_child(row)
	var slow: StatusIcon = row.get_node("%SlowIcon")
	var stun: StatusIcon = row.get_node("%StunIcon")
	assert_true(not slow.visible and not stun.visible, "HUD: no icon without effects")
	_commander.apply_slow_status()
	assert_true(slow.visible and slow.ratio == 1.0 and not stun.visible, "HUD: Slow icon appears")
	slow._process(1.5)
	assert_true(is_equal_approx(slow.ratio, 0.5), "HUD: the fan counts down")
	get_tree().paused = true
	slow._process(1.0)
	assert_true(is_equal_approx(slow.ratio, 0.5), "ST6: the countdown stands while paused")
	get_tree().paused = false
	_commander.status.clear()
	assert_true(not slow.visible, "HUD: the icon leaves when the effect ends")

	# Game time: the commander's own physics step stands during a pause.
	_commander.set_physics_process(true)
	_commander.apply_slow_status()
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_commander.process_mode = Node.PROCESS_MODE_PAUSABLE
	for i in 10:
		await get_tree().physics_frame
	assert_true(_commander.status.time_left(&"SLOW") == 3.0, "ST6: effect time stands while paused")
	get_tree().paused = false
	for i in 10:
		await get_tree().physics_frame
	assert_true(_commander.status.time_left(&"SLOW") < 3.0, "ST6: effect time runs again")
	_commander.set_physics_process(false)
	row.free()
