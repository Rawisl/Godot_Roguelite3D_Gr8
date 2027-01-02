extends Node3D
## The hazards of the weathers with the real commander and real enemies: what they do to a unit's numbers, the bolts
## of the rain, the tornado of the sandstorm, the units lost in the fog and what is taken away afterwards.

const WEATHER := preload("res://art/weather/weather.tscn")
const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const BULWARK := preload("res://entities/enemy/bulwark.tscn")
const CENTIPEDE := preload("res://entities/enemy/skeletal_centipede.tscn")
const ARROW_TOWER := preload("res://entities/tower/arrow.tscn")
const FORTRESS := preload("res://entities/fortress/fortress.tscn")
const BURN_SWORD := preload("res://data/weapons/burn.tres")

var passes := 0
var fails := 0
var _weather: WeatherController
var _hazards: WeatherHazards
var _commander: CharacterBody3D
var _blinds := 0
var _warnings: Array[Dictionary] = []


func _ready() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400.0, 1.0, 400.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child(ground)
	_weather = WEATHER.instantiate() as WeatherController
	_weather.transition_override = 0.0
	add_child(_weather)
	_hazards = _weather.hazards
	# The commander only moves with a camera to steer by.
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 20.0, 12.0)
	add_child(camera)
	camera.look_at(Vector3.ZERO)
	_commander = COMMANDER.instantiate()
	add_child(_commander)
	EventBus.commander_blinded.connect(func(_seconds: float) -> void: _blinds += 1)
	EventBus.telegraph_started.connect(func(kind: StringName, at: Vector3, radius: float, duration: float) -> void:
		if kind == WeatherHazards.TELEGRAPH:
			_warnings.append({"at": at, "radius": radius, "duration": duration}))
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	await _frames(5)
	await _test_blood_moon()
	await _test_sand_and_rain_numbers()
	await _test_bolts()
	await _test_tornado()
	await _test_coop_server()
	await _test_coop_player()
	await _test_fog_and_cleanup()
	await _test_fog_fade()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("  [%s] %s" % ["PASS" if ok else "FAIL", label])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _set_weather(id: StringName, wave := 5) -> void:
	_weather.set_weather(id, true, wave)


## A boss of map 1, stood still like the Grunts.
func _boss(scene: PackedScene, at: Vector3) -> Enemy:
	return _unit(scene, at, 0)


func _grunt(at: Vector3, hp := 4000) -> Enemy:
	return _unit(GRUNT, at, hp)


func _unit(scene: PackedScene, at: Vector3, hp: int) -> Enemy:
	var grunt := scene.instantiate() as Enemy
	grunt.position = at
	add_child(grunt)
	grunt.set_physics_process(false)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	if hp > 0:
		grunt.health.max_hp = hp
		grunt.health.hp = hp
	return grunt


func _heal_commander(at: Vector3) -> void:
	_commander.global_position = at
	_commander.velocity = Vector3.ZERO
	_commander.health.hp = _commander.health.max_hp


## What one hit of 40 from the unit takes off the commander, and off a structure and the Fortress.
func _hits_of(source: Enemy) -> Array[int]:
	_heal_commander(Vector3.ZERO)
	# Less than the commander has: a hit that kills would leave it down for the cases after.
	_commander.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, source))
	var lost: int = _commander.health.max_hp - _commander.health.hp
	var tower := StructureDamage.apply(DamageInfo.new(100, Enums.DamageType.PHYSICAL, source), get_tree())
	var fortress := StructureDamage.apply_fortress(DamageInfo.new(100, Enums.DamageType.PHYSICAL, source), get_tree())
	return [lost, tower.amount, fortress.amount]


func _test_blood_moon() -> void:
	print("\n[CASE] blood moon")
	var grunt := _grunt(Vector3(6, 0, 0))
	var friend := _grunt(Vector3(8, 0, 0))
	friend.is_ally = true
	var speed: float = grunt._move_speed()
	var friend_speed: float = friend._move_speed()
	var hits := await _hits_after_grace(grunt)
	var bulwark := _boss(BULWARK, Vector3(-30, 0, 0))
	var centipede := _boss(CENTIPEDE, Vector3(-30, 0, 30))
	var bulwark_speed: float = bulwark._move_speed()
	var centipede_speed: float = centipede.call(&"_walk_speed")
	_set_weather(&"blood_moon")
	_check(bulwark_speed > 0.0 and is_equal_approx(bulwark._move_speed(), bulwark_speed * 1.25),
			"the Bulwark walks 1.25 times as fast (%.2f, was %.2f)" % [bulwark._move_speed(), bulwark_speed])
	var centipede_fast: float = centipede.call(&"_walk_speed")
	_check(centipede_speed > 0.0 and is_equal_approx(centipede_fast, centipede_speed * 1.25),
			"and so does the Centipede (%.2f, was %.2f)" % [centipede_fast, centipede_speed])
	bulwark.free()
	centipede.free()
	_check(is_equal_approx(grunt._move_speed(), speed * 1.25), "enemies walk 1.25 times as fast")
	_check(is_equal_approx(friend._move_speed(), friend_speed), "one that fights for the commander does not")
	var moon := await _hits_after_grace(grunt)
	for i in 3:
		_check(absi(moon[i] - roundi(hits[i] * 1.1)) <= 1,
				"a hit on the %s is 1.1 times as hard (%d, was %d)" % [["commander", "tower", "Fortress"][i], moon[i], hits[i]])
	await _frames(3)
	_check(_hazards.aura_count() == 1, "the enemy wears the aura, the friend does not (%d)" % _hazards.aura_count())
	_set_weather(WeatherController.CLEAR)
	_check(is_equal_approx(grunt._move_speed(), speed) and _hazards.aura_count() == 0, "and all is as before when it passes")
	grunt.free()
	friend.free()


func _hits_after_grace(source: Enemy) -> Array[int]:
	await _frames(90)
	return _hits_of(source)


## The HP a whole burn of the Burn sword takes off a unit.
func _burn_loss() -> int:
	var grunt := _grunt(Vector3(30, 0, 30))
	_commander._equipped_weapon_data = BURN_SWORD
	_commander.on_weapon_hit(grunt, DamageInfo.new(1, Enums.DamageType.PHYSICAL, _commander))
	for i in 200:
		grunt._tick_status(0.1)
	var lost: int = grunt.health.max_hp - grunt.health.hp
	grunt.free()
	return lost


func _test_sand_and_rain_numbers() -> void:
	print("\n[CASE] sandstorm speed and burn in the rain")
	var grunt := _grunt(Vector3(6, 0, 0))
	var speed: float = grunt._move_speed()
	_set_weather(&"sandstorm")
	_check(is_equal_approx(grunt._move_speed(), speed * 0.9), "enemies walk at 0.9 in the sandstorm")
	grunt.free()
	_set_weather(WeatherController.CLEAR)
	var dry := _burn_loss()
	_set_weather(&"rain")
	_hazards._bolt_left = 1000.0
	var wet := _burn_loss()
	_check(dry > 0 and absi(wet - roundi(dry * 0.5)) <= 1, "a whole burn takes half in the rain (%d, dry %d)" % [wet, dry])
	_set_weather(WeatherController.CLEAR)


## A bolt warned at once, with the commander placed offset from its middle.
func _warn(offset: Vector3) -> Vector3:
	_hazards.clear()
	_warnings.clear()
	_heal_commander(Vector3.ZERO)
	_hazards.strike_now()
	var at: Vector3 = _hazards.pending_bolts()[0]["at"]
	_heal_commander(at + offset)
	_hazards._bolt_left = 1000.0
	return at


func _test_bolts() -> void:
	print("\n[CASE] lightning")
	_set_weather(&"rain")
	_hazards.set_physics_process(false)
	_commander.set_physics_process(false)
	var data := _weather.get_stats()
	var share: int = roundi(_commander.health.max_hp * data.bolt_hp_share)
	_warn(Vector3.ZERO)
	_check(_warnings.size() == 1 and is_equal_approx(_warnings[0]["duration"], data.bolt_warning), "one warning before a bolt")
	_hazards._physics_process(data.bolt_warning - 0.1)
	_check(_commander.health.hp == _commander.health.max_hp, "nothing lands before the warning is over")
	_hazards._physics_process(0.2)
	var lost: int = _commander.health.max_hp - _commander.health.hp
	_check(absi(lost - share) <= 1 and _commander.is_stunned, "in the ring: %d HP and stunned" % lost)
	await _frames(1)
	_commander.is_stunned = false
	_warn(Vector3(data.bolt_radius + 1.0, 0, 0))
	_hazards._physics_process(data.bolt_warning + 0.1)
	_check(_commander.health.hp == _commander.health.max_hp, "out of the ring: nothing")
	_warn(Vector3.ZERO)
	_commander.grant_iframe(5.0)
	_hazards._physics_process(data.bolt_warning + 0.1)
	_check(_commander.health.hp == _commander.health.max_hp and not _commander.is_stunned, "a dodge takes neither HP nor footing")

	var at := _warn(Vector3(30, 0, 0))
	var grunt := _grunt(at)
	var fortress: Fortress = FORTRESS.instantiate()
	fortress.position = at
	add_child(fortress)
	var wall := fortress.health.hp
	await _frames(3)
	_hazards._physics_process(data.bolt_warning + 0.1)
	var taken: int = grunt.health.max_hp - grunt.health.hp
	_check(taken == roundi(_commander.health.max_hp * data.bolt_hp_share * data.bolt_enemy_mult) and taken < share,
			"a Grunt loses the fixed amount, less than the commander (%d)" % taken)
	_check(grunt.current_state == Enums.EnemyState.STAGGER, "and is stunned")
	_check(fortress.health.hp == wall, "the Fortress is never struck")
	grunt.free()
	fortress.free()

	at = _warn(Vector3(30, 0, 0))
	var boss := _boss(BULWARK, at)
	var twin := _boss(BULWARK, at + Vector3(20, 0, 0))
	await _frames(3)
	# A boss has defences of its own: the bolt is compared with the same raw hit on a second one, over HP the boss set
	# up itself.
	var fixed := roundi(_commander.health.max_hp * data.bolt_hp_share * data.bolt_enemy_mult)
	var twin_hp: int = twin.health.hp
	var direct := DamageInfo.new(fixed, Enums.DamageType.MAGIC, null)
	direct.is_area = true
	twin.take_damage(direct)
	var want: int = twin_hp - twin.health.hp
	var boss_hp: int = boss.health.hp
	_hazards._physics_process(data.bolt_warning + 0.1)
	var boss_taken: int = boss_hp - boss.health.hp
	_check(want > 0 and want <= fixed and boss_taken == want,
			"a boss takes the same fixed hit (%d HP of %d raw, direct %d)" % [boss_taken, fixed, want])
	_check(boss.current_state != Enums.EnemyState.STAGGER, "and is not stunned")
	boss.free()
	twin.free()

	_warn(Vector3.ZERO)
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	_check(_hazards.pending_bolts().is_empty(), "a change of state calls the bolt off")
	EventBus.state_changed.emit(&"COMBAT", &"PREP")

	_set_weather(&"rain", 7)
	var first := _warn(Vector3.ZERO)
	_set_weather(WeatherController.CLEAR)
	_set_weather(&"rain", 7)
	_check(_warn(Vector3.ZERO).is_equal_approx(first), "the same seed and place bring the bolt down the same")
	_set_weather(WeatherController.CLEAR)
	_hazards.set_physics_process(true)
	_commander.set_physics_process(true)


## A tornado at the origin going way, with the commander at at.
func _tornado(at: Vector3, way: Vector3) -> void:
	_set_weather(WeatherController.CLEAR)
	_set_weather(&"sandstorm")
	_heal_commander(at)
	# The dodge of the lightning case would otherwise still be running: its clock stood still with the commander.
	_commander._iframe_left = 0.0
	_hazards.steer_tornado(Vector3.ZERO, way)
	_hazards.turn_off_turning()
	_blinds = 0


func _from_tornado() -> float:
	var at := _hazards.tornado_position()
	return Vector2(_commander.global_position.x - at.x, _commander.global_position.z - at.z).length()


## Runs the commander along way for seconds, on top of the pull.
func _run(way: Vector3, seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		_commander.global_position += way / Engine.physics_ticks_per_second
		await get_tree().physics_frame


func _test_tornado() -> void:
	print("\n[CASE] tornado")
	_set_weather(&"sandstorm")
	var data := _weather.get_stats()
	var second := Engine.physics_ticks_per_second
	_tornado(Vector3(4, 0, 0), Vector3.ZERO)
	await _frames(second)
	_check(_from_tornado() < 3.5, "it pulls a commander standing still (%.1f m)" % _from_tornado())
	_tornado(Vector3(0.5, 0, 0), Vector3.ZERO)
	await _frames(int((data.tornado_blind_after + 2.0) * second))
	_check(_blinds == 1, "held long enough blinds once (%d)" % _blinds)
	_tornado(Vector3(0.5, 0, 0), Vector3.ZERO)
	await _frames(int((data.tornado_blind_after - 0.5) * second))
	_heal_commander(Vector3(20, 0, 0))
	await _frames(10)
	_heal_commander(Vector3(0.5, 0, 0))
	await _frames(second)
	_check(_blinds == 0, "leaving starts the count again")
	_tornado(Vector3.ZERO, Vector3(data.tornado_speed, 0, 0))
	await _run(Vector3(0, 0, 6.0 * 0.6), 6.0)
	_check(_blinds == 0 and _from_tornado() > data.tornado_pull_radius, "slowed and running across it gets out (%.1f m)" % _from_tornado())
	_tornado(Vector3.ZERO, Vector3(data.tornado_speed, 0, 0))
	await _run(Vector3(6.0, 0, 0), data.tornado_blind_after)
	_check(_blinds == 0 and _from_tornado() > data.tornado_hold_radius, "at full speed straight ahead of it too (%.1f m)" % _from_tornado())
	_tornado(Vector3(4, 0, 0), Vector3.ZERO)
	_commander.grant_iframe(3.0)
	await _frames(second)
	_check(absf(_from_tornado() - 4.0) < 0.3, "a dodge is not pulled")
	_set_weather(WeatherController.CLEAR)
	_check(not _hazards.has_tornado(), "it goes with its weather")


func _test_fog_and_cleanup() -> void:
	print("\n[CASE] fog and cleanup")
	_set_weather(WeatherController.CLEAR)
	_heal_commander(Vector3.ZERO)
	var far := _grunt(Vector3(_weather.clear_radius() + 6.0, 0, 0))
	var near := _grunt(Vector3(4, 0, 0))
	var meshes := far.find_children("*", "GeometryInstance3D", true, false)
	var layers: Array = meshes.map(func(mesh: GeometryInstance3D) -> int: return mesh.layers)
	var drawn := func() -> Array: return meshes.map(func(mesh: GeometryInstance3D) -> int: return mesh.layers)
	_set_weather(&"fog")
	await _frames(40)
	_check(far.in_dark and drawn.call().all(func(l: int) -> bool: return l == 0), "a unit far off is not drawn")
	_check(not near.in_dark, "a near one is")
	var boss := _boss(BULWARK, Vector3(-_weather.clear_radius() - 6.0, 0, 0))
	# A tower past the clear circle, with a unit of its own in range.
	var tower := ARROW_TOWER.instantiate() as Tower
	tower.position = Vector3(0, 0, _weather.clear_radius() + 12.0)
	add_child(tower)
	var lost := _grunt(tower.position + Vector3(4, 0, 0))
	await _frames(40)
	_check(not boss.in_dark, "a boss far off stays in sight")
	_check(lost.in_dark and tower._pick_target() == lost, "a tower still picks a unit the fog hides")
	tower.free()
	lost.free()
	boss.free()
	_set_weather(WeatherController.CLEAR)
	await _frames(40)
	_check(not far.in_dark and drawn.call() == layers, "and it comes back as it was when the fog lifts")
	_set_weather(&"fog")
	await _frames(40)
	EventBus.hazard_trial_entered.emit(5, [])
	_check(not far.in_dark and _hazards.pending_bolts().is_empty(), "the Hazard Trial takes the hazards away")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	await _frames(20)
	EventBus.run_ended.emit(&"ABANDONED", {})
	_check(not far.in_dark and not _hazards.has_tornado() and _hazards.aura_count() == 0, "and so does the end of the run")
	far.free()
	near.free()


#region A co-op run
## Stands in for what carries the server's word to the players.
class FakeLink:
	extends Node
	signal shown(what: Array)
	var told: Array[Array] = []

	func _init() -> void:
		shown.connect(func(what: Array) -> void: told.append(what))

	func named(word: String) -> Array:
		return told.filter(func(what: Array) -> bool: return what[0] == word)


func _hero(at: Vector3, flags := 0) -> CoopHeroProxy:
	var hero := CoopHeroProxy.new()
	add_child(hero)
	hero.global_position = at
	hero.flags = flags
	hero.health.max_hp = 200
	hero.health.hp = 200
	return hero


func _test_coop_server() -> void:
	print("\n[CASE] the weather on a co-op server")
	_hazards.set_physics_process(false)
	_commander.remove_from_group(&"commander")
	var link := FakeLink.new()
	add_child(link)
	CoopMode.start(CoopMode.Role.SERVER, link)
	_set_weather(&"rain")
	var data := _weather.get_stats()
	var heroes: Array[CoopHeroProxy] = [_hero(Vector3(-100, 0, 0)), _hero(Vector3(100, 0, 0))]
	var gone := _hero(Vector3(0, 0, 100), CoopProtocol.HERO_AWAY)
	var near := [0, 0, 0]
	for i in 40:
		_hazards._pending.clear()
		_hazards.strike_now()
		var at: Vector3 = _hazards.pending_bolts()[0]["at"]
		for who in 3:
			near[who] += int([heroes[0], heroes[1], gone][who].global_position.distance_to(at) <= data.bolt_near + 0.1)
	_check(near[0] > 5 and near[1] > 5 and near[2] == 0 and near[0] + near[1] == 40, "bolts come down near every player on the field, and near nobody else %s" % [near])
	_hazards._pending.clear()
	_hazards._bolt_left = 0.0
	_hazards._physics_process(0.01)
	_check(_hazards._bolt_left <= data.bolt_gap.y / 2.0, "two players hear twice as many")
	_hazards._pending.clear()
	_hazards._bolt_left = 1000.0
	_hazards.strike_now()
	var spot: Vector3 = _hazards.pending_bolts()[0]["at"]
	var grunt := _grunt(spot)
	await _frames(3)
	var drawn: int = _hazards._columns._there.size()
	var struck := []
	for hero in heroes:
		hero.struck.connect(func(_info: DamageInfo) -> void: struck.append(hero))
		hero.global_position = spot
	_hazards._physics_process(data.bolt_warning + 0.1)
	_check(link.named(WeatherHazards.BOLT) == [[WeatherHazards.BOLT, spot]] and _hazards._columns._there.size() == drawn, "a bolt is told once, and the server draws none")
	_check(grunt.health.max_hp - grunt.health.hp == roundi(200 * data.bolt_hp_share * data.bolt_enemy_mult), "it hurts the unit in its ring once")
	_check(struck.is_empty(), "and leaves the players to their own machines")
	var speed: float = grunt._move_speed()
	_set_weather(&"sandstorm")
	_check(is_equal_approx(grunt._move_speed(), speed * 0.9), "the weather slows the units of the server")
	grunt.free()

	_hazards.tornado_now()
	_hazards.turn_off_turning()
	var first: Array = link.named(WeatherHazards.TORNADO)[0]
	_check(_hazards.has_tornado() and _hazards._tornado == null and first[1] == _hazards.tornado_position() and first[3] == _weather.get_stats().tornado_time,
			"a tornado is told as it rises, and the server draws none")
	_hazards._turn_left = 0.0
	_hazards._physics_process(0.05)
	_check(link.named(WeatherHazards.TORNADO).size() == 2, "and told again at every turn")
	_set_weather(&"fog")
	var far := _grunt(Vector3(0, 0, 60))
	_hazards._physics_process(1.0)
	_check(not far.in_dark and not _hazards.has_tornado(), "the server hides nobody in the fog")
	far.free()
	for hero: Node in heroes + [gone]:
		hero.free()
	CoopMode.stop()
	link.free()
	_set_weather(WeatherController.CLEAR)
	_commander.add_to_group(&"commander")


func _test_coop_player() -> void:
	print("\n[CASE] the weather on a player's machine")
	CoopMode.start(CoopMode.Role.CLIENT)
	_hazards.show_bolt(Vector3.ZERO)
	_weather.follow_wave(0)
	_set_weather(&"rain")
	_commander.set_physics_process(false)
	_commander.is_stunned = false
	_commander._iframe_left = 0.0
	_heal_commander(Vector3.ZERO)
	var data := _weather.get_stats()
	_hazards._bolt_left = 0.0
	_warnings.clear()
	_hazards._physics_process(0.05)
	_check(_hazards.pending_bolts().is_empty() and _warnings.is_empty(), "it calls down no bolt of its own")
	var grunt := _grunt(Vector3(1, 0, 0))
	await _frames(3)
	_hazards.show_bolt(Vector3(data.bolt_radius + 1.0, 0, 0))
	_check(_commander.health.hp == _commander.health.max_hp, "a bolt beside the commander does nothing")
	_hazards.show_bolt(Vector3.ZERO)
	var lost: int = _commander.health.max_hp - _commander.health.hp
	_check(absi(lost - roundi(_commander.health.max_hp * data.bolt_hp_share)) <= 1, "one on it hits as in a run alone (%d)" % lost)
	_check(grunt.health.hp == grunt.health.max_hp, "and the unit beside it is the server's to hurt")
	grunt.free()
	_commander.set_physics_process(true)

	_set_weather(&"sandstorm")
	data = _weather.get_stats()
	_hazards._tornado_left = 0.0
	_hazards._physics_process(0.05)
	_check(not _hazards.has_tornado(), "it raises no tornado of its own")
	var way := Vector3(data.tornado_speed, 0, 0)
	_hazards.show_tornado(Vector3(20, 0, 0), way, 4.0)
	_hazards._physics_process(0.5)
	_check(_hazards._tornado != null and _hazards.tornado_position().is_equal_approx(Vector3(20, 0, 0) + way * 0.5), "the one it is told of goes the same way")
	_hazards.show_tornado(Vector3(25, 0, 0), -way, 3.0)
	_check(_hazards.tornado_position() == Vector3(25, 0, 0) and is_equal_approx(_hazards.tornado_time_left(), 3.0), "and turns when told")
	_hazards._physics_process(3.1)
	_check(not _hazards.has_tornado(), "until its time is up")
	_commander._iframe_left = 0.0
	_blinds = 0
	_heal_commander(Vector3(0.5, 0, 0))
	_hazards.show_tornado(Vector3.ZERO, Vector3.ZERO, 11.0)
	for i in int((data.tornado_blind_after + 0.3) / 0.05):
		_hazards._physics_process(0.05)
	_check(_blinds == 1, "held in it, the commander is blinded")
	CoopMode.stop()
	_set_weather(WeatherController.CLEAR)
	_hazards.set_physics_process(true)
#endregion


#region Fog fade
func _meshes(unit: Enemy) -> Array[Node]:
	return unit.find_children("*", "MeshInstance3D", true, false)


## What every mesh of the unit draws with: its layers, override, overlay and surface overrides.
func _looks(unit: Enemy) -> Array:
	return _meshes(unit).map(func(mesh: MeshInstance3D) -> Array:
		var surfaces: Array = range(mesh.get_surface_override_material_count()).map(
				func(i: int) -> Material: return mesh.get_surface_override_material(i))
		return [mesh.layers, mesh.material_override, mesh.material_overlay, surfaces])


## The opacity of each material that draws a mesh now; -1 for one that cannot fade.
func _opacities(unit: Enemy) -> Array[float]:
	var found: Array[float] = []
	for mesh: MeshInstance3D in _meshes(unit):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material is StandardMaterial3D:
				found.append((material as StandardMaterial3D).albedo_color.a)
			elif material is ShaderMaterial:
				var value: Variant = (material as ShaderMaterial).get_shader_parameter(&"dither_alpha")
				found.append(-1.0 if value == null else float(value))
	return found


## Meshes with a surface that keeps its shape solid while it fades: neither a dithering shader nor a blended material.
func _not_dithering(unit: Enemy) -> Array[String]:
	var found: Array[String] = []
	for mesh: MeshInstance3D in _meshes(unit):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			var standard := material as StandardMaterial3D
			if standard != null and standard.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				continue
			var shader_material := material as ShaderMaterial
			if shader_material == null or shader_material.get_shader_parameter(&"dither_alpha") == null:
				found.append(String(mesh.name))
	return found


func _test_fog_fade() -> void:
	print("\n[CASE] fading into the fog and back")
	_set_weather(WeatherController.CLEAR)
	var veil := FogVeil.new()
	add_child(veil)
	# Stepped by hand, so every moment of the fade can be looked at.
	veil.set_process(false)
	for kind_of: String in ["grunt", "captain", "assassin", "archer", "sniper", "suicide_squad", "knight", "undead", "brute", "rider"]:
		var scene: PackedScene = load("res://entities/enemy/%s.tscn" % kind_of)
		var unit := _unit(scene, Vector3(30, 0, 0), 500)
		await _frames(3)
		var kind: String = unit.data.display_name_key
		var before := _looks(unit)
		var whole := _opacities(unit)
		veil.hide_unit(unit)
		_check(veil.is_hiding(unit) and unit.in_dark, "%s: its bars go as it starts to fade" % kind)
		veil.step(veil.fade_time * 0.25)
		var part := _opacities(unit)
		var fading := not part.is_empty()
		for index in part.size():
			fading = fading and part[index] >= 0.0 and is_equal_approx(part[index], whole[index] * 0.75 if whole[index] >= 0.0 else 0.75)
		_check(fading, "%s: every surface fades together (%s from %s)" % [kind, part, whole])
		var solid := _not_dithering(unit)
		_check(solid.is_empty(), "%s: and breaks up, none only turned see-through in numbers %s" % [kind, solid])
		_check(_meshes(unit).any(func(mesh: MeshInstance3D) -> bool: return mesh.layers != 0), "%s: and is still drawn" % kind)
		veil.step(veil.fade_time * 0.25)
		veil.show_unit(unit)
		_check(is_equal_approx(veil.shown_of(unit), 0.5) and not veil.is_hiding(unit), "%s: turned round, it goes on from where it was" % kind)
		veil.hide_unit(unit)
		veil.step(veil.fade_time)
		_check(veil.shown_of(unit) == 0.0 and _meshes(unit).all(func(mesh: MeshInstance3D) -> bool: return mesh.layers == 0),
				"%s: gone, nothing of it is drawn" % kind)
		veil.show_unit(unit)
		veil.step(veil.fade_time * 0.25)
		_check(unit.in_dark and _meshes(unit).any(func(mesh: MeshInstance3D) -> bool: return mesh.layers != 0),
				"%s: coming back it is drawn, its bars not yet" % kind)
		veil.step(veil.fade_time * 0.5)
		_check(not unit.in_dark, "%s: the bars come back past the middle" % kind)
		veil.step(veil.fade_time)
		_check(_looks(unit) == before, "%s: whole again, it has its own materials back" % kind)
		unit.free()

	var marked := _grunt(Vector3(30, 0, 0), 500)
	await _frames(3)
	var outline: Material = UnitMarkers.OUTLINE_MATERIALS[0]
	UnitMarkers._set_overlay(marked.get_node(^"Model"), outline)
	var outlined := func() -> int: return _meshes(marked).filter(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay != null).size()
	var with_outline: int = outlined.call()
	veil.hide_unit(marked)
	veil.step(veil.fade_time * 0.5)
	_check(with_outline > 0 and outlined.call() == 0, "a straggler's outline does not stay round a fading body")
	# It moves on to an older tier half faded: what it is due then is what it gets back.
	UnitMarkers._set_overlay(marked.get_node(^"Model"), UnitMarkers.OUTLINE_MATERIALS[1])
	veil.step(veil.fade_time * 0.1)
	_check(outlined.call() == 0, "nor one laid on meanwhile")
	veil.show_unit(marked)
	veil.step(veil.fade_time)
	_check(outlined.call() == with_outline and _meshes(marked).all(func(mesh: MeshInstance3D) -> bool:
			return mesh.material_overlay == null or mesh.material_overlay == UnitMarkers.OUTLINE_MATERIALS[1]),
			"whole again it wears the outline it is due now")
	_check(not marked.is_in_group(&"occluder") and _meshes(marked).all(func(mesh: MeshInstance3D) -> bool:
			return not mesh.has_meta(OcclusionManager.ALPHA_META)), "the fade of what hides the camera leaves units alone")
	marked.free()

	var dying := _grunt(Vector3(30, 0, 0), 500)
	veil.hide_unit(dying)
	veil.step(veil.fade_time * 0.5)
	dying.health.take_damage(10000)
	veil.step(veil.fade_time * 0.25)
	dying.free()
	veil.step(veil.fade_time)
	_check(veil._veiled.is_empty(), "one killed and freed half faded leaves nothing behind")

	var crowd: Array[Enemy] = []
	for index in 30:
		crowd.append(_grunt(Vector3(30 + index % 6, 0, index / 6), 500))
	await _frames(3)
	var started := Time.get_ticks_usec()
	for unit in crowd:
		veil.hide_unit(unit)
	var taken := (Time.get_ticks_usec() - started) / 1000.0
	var begun := func() -> int: return crowd.filter(func(unit: Enemy) -> bool: return veil.shown_of(unit) < 1.0).size()
	var frames: Array[float] = []
	var first := 0
	for i in 10:
		started = Time.get_ticks_usec()
		veil.step(veil.fade_time * 0.05)
		frames.append((Time.get_ticks_usec() - started) / 1000.0)
		if i == 0:
			first = begun.call()
	# The middle one, so that a hiccup of the machine does not decide.
	var middle := func(times: Array[float]) -> float:
		var sorted := times.duplicate()
		sorted.sort()
		return sorted[sorted.size() / 2]
	var copying: float = middle.call(frames.slice(0, 5))
	var fading: float = middle.call(frames.slice(5))
	print("  FADE 30 units: %.2f ms to ask, then ms a frame %s" % [taken, frames.map(func(ms: float) -> String: return "%.1f" % ms)])
	_check(first == veil.copies_a_frame and begun.call() == 30, "thirty units start a few a frame (%d first)" % first)
	_check(copying < 12.0 and fading < 4.0, "and a frame of it is short (%.1f ms copying, %.1f ms after)" % [copying, fading])
	veil.restore_all()
	_check(crowd.all(func(unit: Enemy) -> bool: return not unit.in_dark), "all taken back at once")
	for unit in crowd:
		unit.free()
	veil.free()

	var far := _grunt(Vector3(_weather.clear_radius() + 6.0, 0, 0))
	await _frames(3)
	var before := _looks(far)
	_heal_commander(Vector3.ZERO)
	_set_weather(&"fog")
	await _frames(8)
	_check(_hazards.is_hiding(far) and far.find_children("*", "MeshInstance3D", true, false).any(
			func(mesh: MeshInstance3D) -> bool: return mesh.layers != 0), "in the game a unit far off fades, not blinks")
	_set_weather(WeatherController.CLEAR)
	await _frames(40)
	_check(not far.in_dark and _looks(far) == before, "the fog lifting half way, it fades back")
	_set_weather(&"fog")
	await _frames(8)
	var newly := _grunt(Vector3(-_weather.clear_radius() - 8.0, 0, 0))
	EventBus.enemy_spawned.emit(newly)
	_check(newly.in_dark and _hazards._veil.shown_of(newly) == 0.0 and newly.find_children("*", "MeshInstance3D", true, false).all(
			func(mesh: MeshInstance3D) -> bool: return mesh.layers == 0), "one that spawns out of sight is never seen")
	var close := _grunt(Vector3(4, 0, 0))
	EventBus.enemy_spawned.emit(close)
	_check(not close.in_dark and _hazards._veil.shown_of(close) == 1.0, "one that spawns near is")
	close.free()
	newly.free()
	EventBus.hazard_trial_entered.emit(5, [])
	_check(not far.in_dark and _looks(far) == before, "the Hazard Trial half way gives it back at once")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	_set_weather(WeatherController.CLEAR)
	await _frames(40)
	far.free()
#endregion
