extends Node
## Runner for the inferno's siege engines (levels/inferno/siege_director.gd), in the real inferno
## run: wagons take part of a wave off the queue, let it out on the way, pay out when broken early
## and stay ramming the gate when not; the two stone throwers are mended in time, aimed and fired by the
## commander until they break, and seized by the demons' sappers.
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time.

const RUN := preload("res://levels/inferno/inferno_run.tscn")
const Director := preload("res://levels/inferno/siege_director.gd")
const Wagon := preload("res://levels/inferno/siege_wagon.gd")
const Catapult := preload("res://levels/inferno/siege_catapult.gd")
const Decor := preload("res://levels/inferno/inferno_decor.gd")

var passes := 0
var fails := 0
var run: Node
var waves: WaveManager
var director: Node
## Ids of the sounds asked for since the run started.
var heard := {}


func _ready() -> void:
	print("\n=======================================================")
	print("              INFERNO SIEGE RUNNER TEST                ")
	print("=======================================================")
	# A headless window is square; the framing is checked on the 16:9 the game is made for.
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	EventBus.sfx_requested.connect(func(id: StringName, _at: Vector3, _priority: int) -> void: heard[id] = true)
	run = RUN.instantiate()
	add_child(run)
	await _frames(20)
	# The camera's glides run on the wall clock, which a fixed frame rate leaves behind.
	(get_tree().get_first_node_in_group(&"camera_rig") as CameraRig).reduced_motion = true
	waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	director = run.find_child("SiegeDirector", true, false)
	check(waves != null and director != null, "The inferno run has a wave manager and a siege director")
	test_rolls()
	test_sites()
	test_throwers_at_start()
	await test_wagon()
	await test_wagon_at_gate()
	await test_engine_repaired()
	await test_engine_taken()
	await test_hitboxes()
	test_sounds()
	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	get_tree().quit(0 if fails == 0 else 1)


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		print("  [FAIL] %s" % what)


func _frames(count: int) -> void:
	for i in count:
		# A window out of focus pauses the run; the runner goes on.
		get_tree().paused = false
		await get_tree().physics_frame


func _seconds(seconds: float) -> void:
	await _frames(ceili(seconds * Engine.physics_ticks_per_second))


## Clears the field and starts wave as the run would, with the fortress whole and both throwers
## broken until mended_from.
func _start(wave: int, mended_from := 3) -> void:
	get_tree().call_group(&"enemy", &"queue_free")
	for child in director.get_parent().find_children("*", "CharacterBody3D", true, false):
		if child is Enemy:
			child.queue_free()
	for entry: Dictionary in director._wagons:
		director._drop_circle(entry)
	director._wagons.clear()
	director._crew.clear()
	director._target = null
	for engine: Catapult in director._engines:
		engine._leave()
		engine.stage = Catapult.Stage.BROKEN
		engine.ready_wave = mended_from
		engine.progress = 0.0
		engine.hull = null
	waves.spawn_queue.clear()
	waves._spawn_waves.clear()
	waves._spawn_group_starts.clear()
	waves._spawn_delays.clear()
	waves._wave_units.clear()
	waves.enemies_alive = 0
	waves.total_wave_enemies = 0
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	fortress.health.hp = fortress.health.max_hp
	await _frames(3)
	# The commander outlasts whatever the last group left round him.
	var hero := get_tree().get_first_node_in_group(&"commander")
	while hero.is_dead:
		await _seconds(1.0)
	hero.health.max_hp = 1000000
	hero.health.hp = 1000000
	var state := get_tree().get_first_node_in_group(&"run_state") as RunState
	waves.wave_state = Enums.WaveState.PREP
	waves._latest_started_wave = wave - 1
	waves.current_wave = wave
	state.waves_cleared = wave - 1
	waves.start_guided_wave()
	await _frames(3)


## A press of the interact key, as the keyboard sends it.
func _interact() -> void:
	# The playtest run's notice that nothing is saved takes the keys until it is closed.
	ScreenManager.close_all_dialogs()
	await _frames(2)
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = &"interact"
		event.pressed = pressed
		Input.parse_input_event(event)
	await _frames(3)


func _wagons() -> Array:
	return director._wagons.map(func(entry: Dictionary) -> Node: return entry.wagon)


## Sends the waiting wagons off at once.
func _hurry_wagons() -> void:
	for entry: Dictionary in director._wagons:
		entry.wait = 0.0


func test_hitboxes() -> void:
	print("\n[GROUP 7] Hitboxes")
	await _start(Director.first_wagon_wave(waves.run_seed))
	var engine := director._engines[0] as Catapult
	var hero := get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
	if _wagons().is_empty():
		check(false, "A wagon to drop a stone by")
		return
	var wagon := _wagons()[0] as Wagon
	_hurry_wagons()
	await _frames(3)
	wagon.health.max_hp = 1000000
	wagon.health.hp = 1000000
	var nose := wagon.global_position + wagon.heading() * 4.8
	nose.y = 0.0
	engine._strike_enemies(nose)
	check(wagon.health.hp < 1000000, "A stone that reaches one end of a wagon hurts it (4.8 m from its middle)")
	var hp: int = wagon.health.hp
	engine._strike_enemies(nose + wagon.heading() * 2.0)
	check(wagon.health.hp == hp, "One that falls clear of it does not")
	get_tree().call_group(&"enemy", &"queue_free")
	engine.stage = Catapult.Stage.READY
	engine.work(Catapult.REPAIR_SECONDS, 3)
	director._hand_over(engine)
	await _frames(3)
	var stopped: Array[float] = []
	var reached := 0
	for i in 8:
		var from := Vector2.from_angle(TAU * i / 8.0) * 6.0
		hero.global_position = engine.global_position + Vector3(from.x, 0.1, from.y)
		await _frames(2)
		hero.move_and_collide(Vector3(-from.x, 0.0, -from.y))
		var away := hero.global_position - engine.global_position
		stopped.append(Vector2(away.x, away.z).length())
		var to: Vector3 = engine.hull.get_flat_hit_point(hero.global_position) - hero.global_position
		if Vector2(to.x, to.z).length() <= hero._hit_range(1):
			reached += 1
	check(stopped.min() >= Catapult.BODY_RADIUS, "Nothing walks into the machine (nearest %.1f m)" % stopped.min())
	check(reached == 8, "The commander's blade reaches the demons' one from every side (%d of 8)" % reached)


func test_sounds() -> void:
	print("\n[GROUP 8] Sounds")
	var library := load("res://audio/sfx_library.tres") as SfxLibrary
	var known := {}
	for entry in library.entries:
		if entry != null and entry.stream != null:
			known[entry.id] = true
	var siege := heard.keys().filter(func(id: StringName) -> bool: return String(id).begins_with("siege_"))
	for id: StringName in [&"siege_take", &"siege_leave", &"siege_launch", &"siege_impact", &"siege_wind",
			&"siege_ready", &"siege_break", &"siege_mended", &"siege_hammer", &"siege_roll", &"siege_ram"]:
		check(siege.has(id) and known.has(id), "%s is played and has a sound" % id)


func test_rolls() -> void:
	print("\n[GROUP 1] Rolls")
	var wagons := {}
	var engines := {}
	var shares := {}
	var rng := RandomNumberGenerator.new()
	for i in 300:
		wagons[Director.first_wagon_wave(i)] = true
		engines[Director.first_catapult_wave(i)] = true
		rng.seed = i
		shares[Director.roll_riders(rng)] = true
	check(wagons.size() == 2 and wagons.has(4) and wagons.has(6), "Wagons first come on wave 4 or 6, never a boss wave")
	check(engines.size() == 3 and engines.keys().min() == 7 and engines.keys().max() == 9, "The thrower comes on wave 7 to 9")
	check(shares.size() == 4, "A wave sends a half, a third, a quarter or none of itself by wagon")
	check(Wagon.wagon_hp(0) == 500 and Wagon.wagon_hp(800) == 740 and Wagon.wagon_hp(99999) == 1500,
			"A wagon is tougher the more it carries")


func test_sites() -> void:
	print("\n[GROUP 2] Thrower sites")
	var map := get_viewport().world_3d.navigation_map
	for site: Vector3 in Decor.CATAPULT_SITES:
		var near := NavigationServer3D.map_get_closest_point(map, site)
		var off := Vector2(near.x - site.x, near.z - site.z).length()
		check(off > 1.2 and off < 2.6, "The footing at %s is left out of the walkable ground (%.1f m)" % [site, off])
		for side: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]:
			var spot := site + side * Director.SPOT_RADIUS
			var at := NavigationServer3D.map_get_closest_point(map, spot)
			check(Vector2(at.x - spot.x, at.z - spot.z).length() < 0.3, "A sapper can stand at %s" % spot)


func test_throwers_at_start() -> void:
	print("\n[GROUP 2b] The throwers as the run finds them")
	check(director._engines.size() == 2 and director._engines.all(func(e: Catapult) -> bool:
		return e.stage == Catapult.Stage.BROKEN and e.ready_wave == Catapult.FIRST_READY_WAVE and e.visible),
			"Two stand on the field from the start, broken")


func test_wagon() -> void:
	print("\n[GROUP 3] A wagon on the road")
	var first := Director.first_wagon_wave(waves.run_seed)
	await _start(first)
	var wagons := _wagons()
	check(wagons.size() == 1, "The first wagon wave has one wagon")
	if wagons.is_empty():
		return
	var wagon := wagons[0] as Wagon
	var held := wagon.share.size()
	check(held > 0 and waves.enemies_alive >= 1, "It carries %d of the wave and counts in it" % held)
	check(not wagon.visible and not wagon.is_in_group(&"enemy"), "It waits out of sight before setting off")
	_hurry_wagons()
	await _frames(3)
	check(wagon.visible and wagon.is_in_group(&"enemy") and wagon.can_be_targeted(), "It sets off and can be hit")
	check(director._engines.all(func(e: Catapult) -> bool: return e.stage == Catapult.Stage.READY),
			"Past their wave the throwers are mended")
	var hero := get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
	hero.global_position = wagon.global_position + wagon.heading() * 2.5 + Vector3(0.0, 0.1, 0.3)
	var from := wagon.global_position
	await _seconds(1.0)
	var aside := wagon.to_local(hero.global_position)
	check(absf(aside.z) > 1.8 or absf(aside.x) > 3.0, "It shoves the commander out of its way")
	hero.global_position = Vector3(-14.0, 0.1, 0.0)
	await _seconds(7.0)
	check(wagon.global_position.distance_to(from) > 8.0, "It rolls down its trench")
	check(wagon.share.size() < held, "It lets units out on the way")
	var shoved := wagon.global_position
	wagon.apply_knockback(Vector3(20.0, 0.0, 0.0))
	wagon.apply_displacement(Vector3.RIGHT, 5.0)
	check(wagon.global_position.distance_to(shoved) < 0.1 and not wagon.apply_stun(3.0), "Nothing shoves or stuns it")
	var state := get_tree().get_first_node_in_group(&"run_state") as RunState
	var total := waves.total_wave_enemies
	wagon.take_damage(DamageInfo.new(999999, Enums.DamageType.PHYSICAL,
			get_tree().get_first_node_in_group(&"commander")))
	await _frames(3)
	check(wagon.is_dead and wagon.share.is_empty(), "Broken early, the units inside are gone with it")
	check(not waves._wave_units.has(wagon) and waves.total_wave_enemies == total, "And only the wagon leaves the wave")


func test_wagon_at_gate() -> void:
	print("\n[GROUP 4] A wagon at the gate")
	await _start(Director.first_wagon_wave(waves.run_seed))
	if _wagons().is_empty():
		check(false, "A wagon to drive to the gate")
		return
	var wagon := _wagons()[0] as Wagon
	_hurry_wagons()
	await _frames(3)
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	wagon.travelled = wagon.lane.curve.get_baked_length() - Wagon.END_GAP - 0.2
	wagon.share.resize(3)
	# The towers shoot at it where it stands; this group wants it to stay.
	wagon.health.max_hp = 1000000
	wagon.health.hp = 1000000
	var total := waves.total_wave_enemies
	var hp: int = fortress.health.hp
	await _seconds(0.5)
	# What a blow costs after the Fortress's own guard.
	var blow: int = hp - fortress.health.hp
	check(wagon.arrived and blow > 0, "It rams the Fortress on arrival (%d damage)" % blow)
	check(absf(wagon.global_position.z) > 1.8, "It stands to its trench's side of the gate (z %.1f)" % wagon.global_position.z)
	check(wagon.share.is_empty() and waves.total_wave_enemies == total + 3, "Everything left jumps out at once")
	check(wagon._count.visible and wagon._count.text.begins_with("HÚC"), "It counts down to the next blow")
	hp = fortress.health.hp
	await _seconds(Wagon.RAM_EVERY * 2.0)
	check(hp - fortress.health.hp >= blow * 2 and waves._wave_units.has(wagon),
			"It stays and keeps ramming (%d more)" % (hp - fortress.health.hp))
	wagon.take_damage(DamageInfo.new(9999999, Enums.DamageType.PHYSICAL,
			get_tree().get_first_node_in_group(&"commander")))
	await _frames(3)
	hp = fortress.health.hp
	await _seconds(Wagon.RAM_EVERY + 1.0)
	check(not waves._wave_units.has(wagon) and not is_instance_valid(wagon), "Broken, it leaves the wave and is gone")


func test_engine_repaired() -> void:
	print("\n[GROUP 5] A broken thrower the demons mend")
	var wave := Director.first_catapult_wave(waves.run_seed)
	await _start(wave, 999)
	var engine := director._target as Catapult
	check(engine != null and engine.stage == Catapult.Stage.BROKEN, "Sappers are sent to a broken one on the first wave")
	if engine == null:
		return
	var crew: Array = director._crew.duplicate()
	check(crew.size() == Director.SAPPERS, "Sappers come out of the wave")
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	hero.global_position = Vector3(-14.0, 0.1, 0.0)
	var waited := 0.0
	while engine.progress < 0.2 and waited < 60.0:
		await _seconds(1.0)
		waited += 1.0
	check(engine.progress >= 0.2, "They walk in from the spawn and work (%d%% after %d s)" % [int(engine.progress * 100.0), int(waited)])
	engine.progress = 0.99
	await _seconds(3.0)
	var hull := engine.hull
	check(engine.stage == Catapult.Stage.THEIRS and hull != null and waves._wave_units.has(hull) and hull.can_be_targeted(),
			"Finished, it is theirs, hittable and part of the wave")
	check(director._target == null and crew.all(func(s: Variant) -> bool:
		return not is_instance_valid(s) or not s.taunt_anchor in director._spots), "The sappers go back to the fight")
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	var hp: int = fortress.health.hp
	await _seconds(Catapult.THEIR_INTERVAL + Catapult.TURN + Catapult.SWING + Catapult.FLIGHT + 0.5)
	check(fortress.health.hp < hp, "It stones the Fortress")
	hull.take_damage(DamageInfo.new(999999, Enums.DamageType.PHYSICAL, hero))
	await _frames(5)
	# The wave clock may have started another wave while they walked.
	check(engine.stage == Catapult.Stage.BROKEN and engine.ready_wave == engine.wave + Catapult.REPAIR_WAVES + 1
			and not waves._wave_units.has(hull), "Its hull broken, it is a wreck again and leaves the wave")
	check(not engine.begin_wave(engine.ready_wave - 1) and engine.begin_wave(engine.ready_wave)
			and engine.stage == Catapult.Stage.READY, "It is mended after two whole waves")


func test_engine_taken() -> void:
	print("\n[GROUP 6] A ready thrower defended and used")
	await _start(Director.first_catapult_wave(waves.run_seed))
	var engine := director._target as Catapult
	if engine == null:
		check(false, "A thrower the sappers go for")
		return
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	hero.global_position = Vector3(-14.0, 0.1, 0.0)
	# Some of them get up once after dying, so they are struck until they are all down.
	for i in 40:
		if director._target == null:
			break
		for sapper: Variant in director._crew:
			if is_instance_valid(sapper) and not sapper.is_dead:
				sapper.spawn_grace = false
				sapper.take_damage(DamageInfo.new(999999, Enums.DamageType.PHYSICAL, hero))
		await _seconds(0.25)
	check(director._target == null and engine.stage == Catapult.Stage.READY, "Stopped on the way, they leave it ready")
	waves.spawn_queue.clear()
	waves._spawn_waves.clear()
	director._wagons.clear()
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.queue_free()
	hero.global_position = engine.global_position + Vector3(3.0, 0.1, 0.0)
	await _seconds(4.0)
	check(engine.stage == Catapult.Stage.READY and not engine.manned and engine.can_interact(),
			"Standing by it takes nothing: it waits for the interact key")
	var input: CommanderInput
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	for child in hero.get_children():
		if child is CommanderInput:
			input = child
	check(not input.attack_override.is_valid(), "Before that the attack key is still the commander's")
	await _interact()
	check(engine.stage == Catapult.Stage.OURS and engine.manned and engine.stones == Catapult.OUR_STONES
			and input.attack_override.is_valid(), "The interact key takes the arm, and the attack key with it")
	await _interact()
	check(engine.stage == Catapult.Stage.READY and not engine.manned and not input.attack_override.is_valid(),
			"A second press gives both back")
	await _interact()
	var far := Vector2(engine.aim.x - engine.global_position.x, engine.aim.z - engine.global_position.z).length()
	check(far >= Catapult.MIN_RANGE - 0.1 and far <= Catapult.MAX_RANGE + 0.1,
			"The mark is within its reach (%.1f m)" % far)
	check(Catapult.MAX_RANGE <= 24.0 and engine._reach.visible, "A dashed line on the ground marks the farthest it goes")
	var camera := get_viewport().get_camera_3d()
	var screen := get_viewport().get_visible_rect()
	var out := engine.reach_edge(32).filter(func(point: Vector3) -> bool:
		return not screen.has_point(camera.unproject_position(point)))
	check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL and out.is_empty(),
			"The top-down camera pulls out until the whole reach is on screen (%.0f m tall on %s, %d points off)"
			% [camera.size, screen.size, out.size()])
	check(engine._dots.visible and engine._mark.visible and engine._mark.global_position.distance_to(engine.aim) < 0.3,
			"The arc and the mark show where the stone will land")
	await _seconds(4.0)
	check(engine.stones == Catapult.OUR_STONES, "It never fires by itself")
	var foe := (load("res://entities/enemy/enemy.tscn") as PackedScene).instantiate() as Enemy
	foe.data = (load("res://levels/inferno/siege_wagon_data.tres") as EnemyData).duplicate()
	foe.data.base_hp = 100000
	foe.position = Vector3(engine.aim.x, 0.1, engine.aim.z)
	director.get_parent().add_child(foe)
	foe.spawn_grace = false
	foe.is_in_spawn_zone = false
	foe.set_physics_process(false)
	await _frames(2)
	input.register_press(&"attack")
	input.register_press(&"attack")
	check(engine.stones == Catapult.OUR_STONES - 1, "One press looses one stone and it reloads before the next")
	await _seconds(Catapult.SWING + 1.6 + 0.3)
	check(foe.health.hp < foe.health.max_hp, "The stone comes down on the mark")
	hero.global_position = engine.global_position + Vector3(Catapult.USE_RADIUS + 4.0, 0.1, 0.0)
	await _frames(5)
	check(not engine.manned and not input.attack_override.is_valid() and not engine._mark.visible
			and engine.stage == Catapult.Stage.READY, "Walking off gives the attack key back")
	await _frames(5)
	var usual: float = rig.bounds.camera_size_frontline
	check(is_equal_approx(get_viewport().get_camera_3d().size, usual) and not engine._reach.visible,
			"And the camera comes back to the commander")
	input.register_press(&"attack")
	check(engine.stones == Catapult.OUR_STONES - 1, "And it fires no more from afar")
	hero.global_position = engine.global_position + Vector3(3.0, 0.1, 0.0)
	await _seconds(Catapult.RELOAD)
	check(not engine.manned, "Walking back takes nothing by itself")
	await _interact()
	check(engine.manned and engine.stones == Catapult.OUR_STONES - 1, "The stones left are still in it")
	engine.work(0.1, 2)
	await _frames(2)
	check(not engine.manned and engine.stage == Catapult.Stage.READY and not input.attack_override.is_valid()
			and not engine.can_interact(), "Sappers at it throw the commander off")
	await _seconds(0.6)
	engine.progress = 0.0
	await _interact()
	engine.stones = 1
	input.register_press(&"attack")
	await _seconds(Catapult.SWING + 1.6)
	check(not input.attack_override.is_valid(), "The last stone gone, the attack key is the commander's")
	check(engine.stage == Catapult.Stage.BROKEN and engine.visible, "Out of stones it stays, broken")
	engine.stage = Catapult.Stage.BROKEN
	engine.progress = Catapult.KEEP_FROM - 0.05
	engine.give_up()
	check(engine.stage == Catapult.Stage.BROKEN, "Sappers killed early leave a broken one broken")
	engine.progress = Catapult.KEEP_FROM + 0.05
	engine.give_up()
	check(engine.stage == Catapult.Stage.READY, "Sappers killed late leave it mended for us")
