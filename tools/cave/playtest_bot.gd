extends Node
## Plays a mode for tools/cave/playtest.gd and tools/inferno/playtest.gd.

## Game seconds a wave is left to walk before it is killed off.
const WALK_SECONDS := 55.0
const BOSS_SECONDS := 45.0
## Game seconds between two moves of the commander to another monster.
const HERO_HOP := 5.0

var first := 1
var last := 30
## The run scene played; tools/inferno/playtest.gd sets its own.
var scene := "res://levels/cave/cave_game.tscn"
var _waves: WaveManager
var _stuck: Array[String] = []
var _skills_seen: Dictionary = {}
var _ended := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		first = int(args[0])
	if args.size() > 1:
		last = int(args[1])
	EventBus.stuck_event_logged.connect(func(tier: int, type: StringName, at: Vector3, wave: int) -> void:
		_stuck.append("w%d tier%d %s at (%.0f, %.0f)" % [wave, tier, type, at.x, at.z]))
	EventBus.hidden_victory_shown.connect(func(_snapshot: Variant) -> void:
		print("fake victory: closing it")
		EventBus.hidden_victory_closed.emit.call_deferred())
	EventBus.run_ended.connect(func(end_type: StringName, summary: Dictionary) -> void:
		_ended = "%s mode=%s cleared=%d" % [end_type, summary.get("mode"), int(summary.get("waves_cleared", 0))])
	_play.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
		get_tree().paused = false
		_hold_up()


func _hold_up() -> void:
	for group in [&"fortress", &"commander"]:
		var node := get_tree().get_first_node_in_group(group)
		if node == null:
			continue
		var health: Variant = node.get(&"health")
		if health is HealthComponent and health.hp > 0:
			health.hp = health.max_hp


func _living() -> Array[Enemy]:
	var found: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy != null and not enemy.is_dead and not enemy.is_queued_for_deletion():
			found.append(enemy)
	return found


func _play() -> void:
	SyncService.api = preload("res://tests/cheat_main.gd").OfflineApi.new()
	GameState.current = GameState.AppState.RUN
	get_tree().change_scene_to_file(scene)
	while get_tree().current_scene == null or get_tree().current_scene.scene_file_path != scene:
		await get_tree().process_frame
	await _frames(30)
	SaveManager.can_write = false
	_waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_waves.enable_winning_outro = false
	_waves.wave_clock_enabled = false
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	var xp := _waves.get_xp_tracker()
	if xp != null:
		xp.level_cap = 1
	print("mode %s, wave script waves %d" % [run_state.mode.id, _waves.wave_script.get_last_wave()])
	if first > 1:
		_waves.current_wave = first
		_waves.start_prep()
	for wave in range(first, last + 1):
		await _wave(wave)
	if last >= GameConfig.victory_wave:
		# The hidden boss comes after the last wave; the run ends when it falls.
		for i in 40:
			if _ended != "":
				break
			await _frames(120)
			_kill_all()
		print("end of run: %s" % (_ended if _ended != "" else "NOT REACHED"))
	print("skills used: %s" % str(_skills_seen))
	print("stuck events: %d" % _stuck.size())
	for line in _stuck:
		print("  " + line)
	print("PLAYTEST DONE")
	get_tree().quit()


func _wave(wave: int) -> void:
	if _waves.current_wave <= wave and _waves.wave_state == Enums.WaveState.PREP:
		_waves.current_wave = wave
		_waves.start_combat()
	var boss := _waves.is_boss_wave(wave)
	var came: Dictionary = {}
	var moved: Dictionary = {}
	var seconds := BOSS_SECONDS if boss else WALK_SECONDS
	var clock := 0.0
	var hop := 0.0
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	var home := hero.global_position
	while clock < seconds:
		await _frames(10)
		clock += 10.0 / 60.0
		hop += 10.0 / 60.0
		var living := _living()
		for enemy in living:
			var id := enemy.get_instance_id()
			if not came.has(id):
				came[id] = enemy.data.id
				moved[id] = [enemy.global_position, clock]
			elif enemy.global_position.distance_to(moved[id][0]) > 1.5:
				moved[id] = [enemy.global_position, clock]
			var skill: Variant = enemy.get(&"move") if enemy.get(&"skill") == null else enemy.get(&"skill")
			if skill is StringName and skill != &"":
				_skills_seen["%s:%s" % [enemy.data.id, skill]] = true
		# Stand by one monster after another, so their fight with the commander is played too.
		if hop >= HERO_HOP:
			hop = 0.0
			if not living.is_empty() and clock < seconds - 15.0:
				var pick: Enemy = living[randi() % living.size()]
				hero.global_position = pick.global_position + Vector3(-2.0, 0.3, 0.5)
				hero.global_position.y = home.y
				if pick.has_method(&"is_after_hero") and randf() < 0.7:
					pick.apply_commander_taunt(hero, 4.0)
			else:
				hero.global_position = home
	# Anything that has stood somewhere in the open for twenty seconds without a fight.
	var idle: PackedStringArray = []
	for enemy in _living():
		var id := enemy.get_instance_id()
		if not moved.has(id) or clock - float(moved[id][1]) < 20.0 or enemy.is_boss():
			continue
		if enemy.current_state == Enums.EnemyState.ATTACK or enemy.current_state == Enums.EnemyState.WAIT \
				or enemy.global_position.x < -6.0 or enemy.data.id == &"cave_brood":
			continue
		idle.append("%s(%.0f,%.0f %s)" % [enemy.data.id, enemy.global_position.x, enemy.global_position.z,
				Enums.EnemyState.keys()[enemy.current_state]])
	var counts: Dictionary = {}
	for type: StringName in came.values():
		counts[type] = int(counts.get(type, 0)) + 1
	var queued := _waves.spawn_queue.size()
	for i in 30:
		# The last wave's win leaves the run, and the wave manager with it.
		if not is_instance_valid(_waves) or (_living().is_empty() and _waves.spawn_queue.is_empty()):
			break
		_kill_all()
		await _frames(45)
	if not is_instance_valid(_waves):
		return
	print("wave %2d%s %s queued=%d left=%d cleared=%d%s" % [wave, " BOSS" if boss else "", counts, queued,
			_living().size(), _waves.waves_cleared, "" if idle.is_empty() else "  IDLE " + ", ".join(idle)])


func _kill_all() -> void:
	for enemy in _living():
		enemy.spawn_grace = false
		enemy.take_damage(DamageInfo.new(10000000, Enums.DamageType.PHYSICAL))
