extends Node
## The soul lamps and the dark shells of the dark point on the real level:
## - a pair of lamps stands halfway along every lane, one on each side of it, and shares its fire and its burst
## - a soul is seen to fly to whatever is given it
## - a demon of the waves wears a shell that takes damage before its HP; bosses, raised units and the altar do not
## - only the light of a burning lamp takes the shell off, from units that walk in and from those already there
## - black spots are picked up by walking over them, up to a limit, and go into a lamp without waste
## - a lamp burns only while its lane has a unit; what is left lasts over waves and not over runs
## - a shell a lamp burns off is seen to tear, and the demon stops short
## - the commander can burst a lamp with enough fire: damage and a stun for all in its light, and the fire is gone
## - a Mana Leech drinks from a lamp once
## - the light of a burning lamp slows enemies, but no boss
## - souls given to the rubble of a tower bring it back as it fell
## - all lights of the map fit the shader
## - in WAVE ??? lamps and shells are gone

const OFFERLING := preload("res://entities/enemy/demon/offerling.tscn")
const LEECH := preload("res://entities/enemy/demon/mana_leech.tscn")
const GIANT := preload("res://entities/enemy/demon/pile_giant.tscn")
const ALTAR := preload("res://entities/enemy/demon/living_altar.tscn")
const BOSS := preload("res://entities/enemy/demon/boss/black_dragon/black_dragon.tscn")
const ARROW := preload("res://entities/tower/arrow.tscn")
const FAR := Vector3(0.0, 0.0, -48.0)

var passes := 0
var fails := 0
var _level: Node3D
var _commander: CharacterBody3D
var _rule: DarknessRule
var _rules: DemonRules
var _lamps: SoulLamps
var _data: DarknessData
var _heard := Vector2i(-1, -1)


func _ready() -> void:
	TimeManager.reset()
	_level = (load("res://levels/dark_point/dark_point_level.tscn") as PackedScene).instantiate()
	add_child(_level)
	_commander = preload("res://entities/commander/commander.tscn").instantiate()
	_commander.position = (_level.get_node(^"Markers/DeployPoint") as Node3D).position
	add_child(_commander)
	_commander.set_physics_process(false)
	_rule = DarknessRule.find(get_tree())
	_rules = DemonRules.find(get_tree())
	_lamps = SoulLamps.find(get_tree())
	_data = _lamps.data
	EventBus.soul_sparks_changed.connect(func(carried: int, most: int) -> void: _heard = Vector2i(carried, most))
	await _frames(5)
	# The navigation of the map is there a few frames later than the map.
	await _frames(10)
	test_places()
	await test_pair()
	await test_shell()
	await test_who_wears_one()
	await test_other_lights()
	await test_lamp_light()
	await test_calls_and_carried_flame()
	await test_pick_up()
	await test_feed()
	await test_burning_down()
	await test_waves_and_runs()
	await test_tear()
	await test_burst()
	await test_slow()
	await test_leech()
	await test_revival()
	await test_tower_reach()
	await test_lit_map()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	TimeManager.reset()
	get_tree().quit(0 if fails == 0 else 1)


#region Helpers
func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
		return
	fails += 1
	printerr("[FAIL] %s" % label)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _seconds(count: float) -> void:
	await get_tree().create_timer(count).timeout


func _lamp(number: int) -> SoulLamp:
	return _lamps.lamps()[number - 1]


func _lane(number: int) -> Path3D:
	return _level.get_node("LaneCurve%d" % number) as Path3D


func _stand(scene: PackedScene, at: Vector3, lane := 0) -> Enemy:
	var unit := scene.instantiate() as Enemy
	unit.position = at
	unit.lane_path = _lane(lane) if lane > 0 else null
	add_child(unit)
	unit.spawn_grace = false
	unit.set_physics_process(false)
	await _frames(3)
	return unit


func _put_commander(at: Vector3) -> void:
	_commander.global_position = at + Vector3.UP * 0.05
	await _frames(4)


func _put_out() -> void:
	for lamp in _lamps.lamps():
		lamp.take_fire(lamp.fuel)


func _remove(nodes: Array[Node]) -> void:
	for node in nodes:
		node.queue_free()
	await _frames(3)
#endregion


func test_places() -> void:
	assert_true(_lamps.lamps().size() == 8, "eight lamps stand on the map")
	var map := _level.get_world_3d().navigation_map
	for number in range(1, 5):
		var curve := _lane(number).curve
		var pair := _lamps.lamps().filter(func(lamp: SoulLamp) -> bool: return lamp.lane == StringName("LaneCurve%d" % number))
		assert_true(pair.size() == 2 and pair[0].twin == pair[1] and pair[1].twin == pair[0], "lane %d has a pair of them" % number)
		var sides: Array[float] = []
		var near := true
		var reached := true
		for lamp: SoulLamp in pair:
			var along := curve.get_closest_offset(lamp.global_position)
			var on_lane := curve.sample_baked(along)
			var way := (curve.sample_baked(along + 0.5) - on_lane).normalized()
			sides.append(signf(way.cross(Vector3.UP).dot(lamp.global_position - on_lane)))
			near = near and absf(along / curve.get_baked_length() - 0.46) < 0.05 and absf(on_lane.distance_to(lamp.global_position) - 6.2) < 0.4
			var beside := NavigationServer3D.map_get_closest_point(map, lamp.global_position.move_toward(on_lane, _data.feed_reach - 0.4))
			reached = reached and Vector2(beside.x - lamp.global_position.x, beside.z - lamp.global_position.z).length() <= _data.feed_reach
		assert_true(near and sides[0] == -sides[1], "halfway along it, one on each side")
		assert_true(reached, "both within reach of a commander on foot")


## One soul lights both, for the price of one.
func test_pair() -> void:
	await _put_commander(Vector3(0, 0, -9))
	var lamp := _lamp(1)
	var twin := lamp.twin
	_lamps._carry(3)
	await _frames(3)
	await _put_commander(lamp.global_position + Vector3(2.0, 0, 0))
	var flew := get_tree().root.find_children("*", "SoulWisp", true, false).size()
	await _seconds(_data.feed_interval * 3 + 0.3)
	assert_true(_lamps.carried == 0 and is_equal_approx(lamp.fuel, 3 * _data.spot_burn) and is_equal_approx(twin.fuel, lamp.fuel), "three souls burn as long in both lamps")
	assert_true(flew >= 2, "a soul is seen to fly to each (%d)" % flew)
	assert_true(not _lamp(3).is_burning(), "and in no other pair")
	await _seconds(0.8)
	assert_true(get_tree().root.find_children("*", "SoulWisp", true, false).is_empty(), "none is left in the air")
	lamp.add_fire(_data.lamp_most)
	assert_true(is_equal_approx(lamp.fuel, 60.0) and is_equal_approx(_data.spot_burn * 16, 60.0) and _data.carry_most == 16, "16 souls, all the commander carries, fill a pair for 60 s")
	await _seconds(1.2)
	assert_true(is_equal_approx(lamp.light_reach(), 20.0) and is_equal_approx(twin.light_reach(), 20.0), "and each lights 20 m")
	var between := await _stand(OFFERLING, (lamp.global_position + twin.global_position) * 0.5)
	var beyond := await _stand(OFFERLING, twin.global_position + (twin.global_position - lamp.global_position).normalized() * 15.0)
	await _frames(4)
	await get_tree().process_frame
	assert_true(lamp.burst() and not twin.is_burning(), "one bursts both")
	assert_true(absf(between.burn_per_tick * _data.burst_burn_seconds - between.health.max_hp * 0.3) < 1.0, "what stands in both lights burns once")
	assert_true(beyond.burn_timer > 0.0, "what only the other one lights burns too")
	await _remove([between, beyond])
	_put_out()
	await _seconds(_data.lamp_fade + 0.2)


func test_shell() -> void:
	var unit := await _stand(OFFERLING, FAR)
	var full := unit.health.max_hp
	var shell := roundi(full * _data.shell_share)
	assert_true(shell > 0 and unit.health.shell == shell, "a demon comes in a shell of a share of its max HP")
	var dealt := unit.take_damage(DamageInfo.new(shell - 1))
	assert_true(dealt == shell - 1 and unit.health.hp == full and unit.health.shell == 1, "a hit on the shell counts whole and takes no HP")
	dealt = unit.take_damage(DamageInfo.new(3))
	assert_true(dealt == 3 and unit.health.hp == full - 2 and unit.health.shell == 0, "what the shell does not take goes to the HP")
	assert_true(unit.current_state == Enums.EnemyState.STAGGER and is_equal_approx(unit.stagger_timer, _data.shell_flinch), "a shell worn through makes it stop short too")
	await _seconds(0.6)
	assert_true(unit.health.shell == 0 and unit.find_children("DarkShell*", "", true, false).is_empty(), "a broken shell is gone and stays gone")
	await _remove([unit])
	unit = await _stand(OFFERLING, FAR)
	unit.health.take_damage(DamageInfo.true_damage(2))
	assert_true(unit.health.hp == unit.health.max_hp - 2 and unit.health.shell == shell, "true damage goes past the shell")
	await _remove([unit])
	unit = OFFERLING.instantiate() as Enemy
	unit.position = FAR
	add_child(unit)
	unit.apply_wave_scale(3.0, 1.0, 1.0)
	await _frames(3)
	assert_true(unit.health.max_hp > full and unit.health.shell == roundi(unit.health.max_hp * _data.shell_share), "the shell grows with the wave's HP")
	await _remove([unit])


func test_who_wears_one() -> void:
	for scene: PackedScene in [GIANT, ALTAR, BOSS]:
		var unit := await _stand(scene, FAR)
		assert_true(unit.health.shell == 0, "%s wears no shell" % unit.name)
		await _remove([unit])
	var bare: Array[StringName] = []
	const GAME := preload("res://levels/dark_point/dark_point_game.gd")
	for id in GAME.WAVES.enemy_ids:
		if not GAME.DEMONS.has(id) or bare.has(id):
			continue
		var unit := GAME.DEMONS[id].instantiate() as DemonEnemy
		if not unit.demon().dark_shell:
			bare.append(id)
		unit.free()
	assert_true(bare.is_empty(), "every demon a wave sends wears one %s" % [bare])


func test_other_lights() -> void:
	await _put_commander(FAR + Vector3(4, 0, 0))
	var by_hero := await _stand(OFFERLING, FAR)
	var at_home := await _stand(OFFERLING, Vector3(0, 0, -10))
	var tower := ARROW.instantiate() as Tower
	tower.position = Vector3(48, 0, 0)
	add_child(tower)
	tower.set_physics_process(false)
	var by_tower := await _stand(OFFERLING, Vector3(44, 0, 0))
	await _frames(4)
	for unit: Enemy in [by_hero, at_home, by_tower]:
		assert_true(not unit.in_dark and unit.health.shell > 0, "the light of the commander, the barrier or a tower shows a demon and leaves its shell on")
	var smoke := by_hero.find_child("DarkShell", true, false) as Node3D
	assert_true(smoke != null and smoke.visible, "its smoke shows in the light")
	await _put_commander(Vector3(0, 0, 10))
	assert_true(by_hero.in_dark and not smoke.visible, "and not in the dark")
	await _remove([by_hero, at_home, by_tower, tower])


func test_lamp_light() -> void:
	await _put_commander(Vector3(0, 0, -9))
	var lamp := _lamp(1)
	var inside := lamp.global_position + lamp.global_position.normalized() * 12.0
	var there := await _stand(OFFERLING, inside)
	var outside := await _stand(OFFERLING, lamp.global_position + lamp.global_position.normalized() * (_data.lamp_light + 3.0))
	assert_true(there.in_dark and there.health.shell > 0, "a lamp without fire lights nothing")
	lamp.add_fire(30.0)
	await _seconds(0.9)
	assert_true(not there.in_dark and there.health.shell == 0, "a lamp that catches takes the shell off those already round it")
	assert_true(outside.in_dark and outside.health.shell > 0, "and not off one beyond its light")
	outside.global_position = inside + Vector3(1, 0, 0)
	await _frames(5)
	assert_true(outside.health.shell == 0, "one that walks in loses it")
	lamp.take_fire(30.0)
	await _seconds(_data.lamp_fade * 0.25)
	var zone := lamp.get_node(^"LightZone") as LightZone
	assert_true(zone.radius > _data.lamp_rest and zone.radius < 14.0, "out of fire, its light draws in")
	assert_true(not zone.burns_shells, "and burns no more shells")
	await _seconds(_data.lamp_fade * 0.75 + 0.3)
	assert_true(is_equal_approx(zone.radius, _data.lamp_rest), "until only its little flame is left")
	assert_true(there.in_dark and not lamp.is_burning(), "then it is dark again")
	var late := await _stand(OFFERLING, inside)
	assert_true(late.health.shell > 0 and there.health.shell == 0, "a late one keeps its shell, a lost one does not grow back")
	await _remove([there, outside, late])


func test_calls_and_carried_flame() -> void:
	var lamp := _lamp(1)
	await _put_commander(Vector3(0, 0, -9))
	_lamps._carry(0)
	await _seconds(0.8)
	var ring := lamp.find_child("Call", true, false) as Node3D
	var fire := lamp.find_child("Flame", true, false) as Node3D
	var light := lamp.get_node(^"LightZone") as LightZone
	var flame := _lamps.find_child("CarriedFlame", true, false) as CarriedFlame
	assert_true(ring.visible and is_equal_approx(lamp._calling, lamp.call_idle), "a lamp without fire calls for it")
	assert_true(fire.visible and is_equal_approx(light.radius, _data.lamp_rest) and not light.burns_shells, "its little flame lights a little ground and burns no shell")
	assert_true(not flame.visible, "with no spots there is no carried flame")
	_lamps._carry(1)
	await _seconds(0.8)
	var small := flame.size()
	assert_true(flame.visible and is_equal_approx(lamp._calling, lamp.call_ready), "with a spot a flame follows the commander and the lamp calls louder")
	assert_true(flame.global_position.distance_to(_commander.global_position) < 2.5, "it stays by the commander")
	_lamps._carry(_data.carry_most)
	assert_true(flame.size() > small, "it grows with the spots")
	var little := fire.scale.x
	lamp.add_fire(5.0)
	await _seconds(1.0)
	var low := Vector2(light.radius, fire.scale.x)
	assert_true(low.x > _data.lamp_rest and low.y > little, "fed, its flame and its light grow")
	lamp.add_fire(_data.lamp_most)
	await _seconds(1.2)
	assert_true(is_equal_approx(light.radius, 20.0) and fire.scale.x > low.y, "up to 20 m with all it holds")
	assert_true(not ring.visible, "a burning lamp does not call")
	lamp.take_fire(_data.lamp_most - 5.0)
	await _seconds(1.5)
	assert_true(absf(light.radius - low.x) < 0.2, "and shrink again as it burns down")
	lamp.add_fire(15.0)
	await _seconds(0.8)
	lamp.take_fire(20.0)
	await _seconds(_data.lamp_fade * 0.5)
	var late := await _stand(OFFERLING, lamp.global_position + lamp.global_position.normalized() * 4.0)
	assert_true(late.health.shell > 0, "the last light leaves a shell on")
	lamp.add_fire(20.0)
	await _seconds(0.8)
	assert_true(late.health.shell == 0 and is_equal_approx(light.radius, lamp.light_reach()), "fed again in time, that light grows back and burns it off")
	await _remove([late])
	_lamps._carry(0)
	_put_out()
	await _seconds(_data.lamp_fade + 0.2)


func test_pick_up() -> void:
	await _put_commander(FAR)
	for i in _data.carry_most + 2:
		_rules.drop_spot(FAR + Vector3(0.05 * i, 0, 0))
	_rules.drop_spot(FAR + Vector3(_data.pick_reach + 1.0, 0, 0))
	await _frames(3)
	await get_tree().process_frame
	assert_true(_lamps.carried == _data.carry_most, "the commander picks up spots it stands on, up to the limit")
	assert_true(_rules.spot_count() == 3, "the rest stay on the ground")
	assert_true(_heard == Vector2i(_data.carry_most, _data.carry_most), "the HUD is told")
	var counter := SparkCounter.new()
	add_child(counter)
	assert_true((counter.find_children("*", "Label", true, false)[0] as Label).text == "%d/%d" % [_data.carry_most, _data.carry_most], "and shows it")
	counter.free()
	while _rules.spot_count() > 0:
		_rules.take_spot(_rules.nearest_spot(FAR, 1000.0))


func test_feed() -> void:
	var lamp := _lamp(2)
	_lamps.carried = 5
	await _put_commander(lamp.global_position + Vector3(2.0, 0, 0))
	await _seconds(_data.feed_interval * _data.carry_most + 0.6)
	assert_true(_lamps.carried == 0 and is_equal_approx(lamp.fuel, 5 * _data.spot_burn), "standing at a lamp gives it every spot carried")
	_lamps.carried = _data.carry_most
	await _seconds(_data.feed_interval * _data.carry_most + 0.6)
	var fitted := roundi(_data.lamp_most / _data.spot_burn) - 5
	assert_true(fitted == 11 and absf(lamp.fuel - _data.lamp_most) < 0.01 and _lamps.carried == _data.carry_most - fitted, "a full lamp takes no more, the rest stay with the commander")
	_put_out()
	_lamps.carried = 0


func test_burning_down() -> void:
	await _put_commander(Vector3(0, 0, -9))
	for number: int in [1, 3, 5, 7]:
		_lamp(number).add_fire(20.0)
	await _seconds(0.6)
	assert_true(_lamps.lamps().all(func(lamp: SoulLamp) -> bool: return is_equal_approx(lamp.fuel, 20.0)), "with no unit on the lanes no lamp burns down")
	var unit := await _stand(OFFERLING, FAR, 1)
	await _seconds(1.0)
	assert_true(_lamp(1).fuel < 19.6 and _lamp(1).fuel > 18.0, "a unit of lane 1 burns its pair down, no faster than one lamp")
	assert_true(is_equal_approx(_lamp(2).fuel, _lamp(1).fuel) and is_equal_approx(_lamp(3).fuel, 20.0) and is_equal_approx(_lamp(8).fuel, 20.0), "and no other")
	await _remove([unit])


func test_waves_and_runs() -> void:
	_lamps.carried = 4
	var left := _lamp(3).fuel
	EventBus.wave_cleared.emit(1)
	EventBus.wave_started.emit(2, false)
	await _seconds(0.4)
	assert_true(_lamps.carried == 4 and is_equal_approx(_lamp(3).fuel, left), "fire and spots carried last into the next wave")
	EventBus.run_started.emit()
	assert_true(_lamps.carried == 0 and _lamps.lamps().all(func(lamp: SoulLamp) -> bool: return not lamp.is_burning()), "a new run starts with none")


func test_tear() -> void:
	await _put_commander(Vector3(0, 0, -9))
	var lamp := _lamp(1)
	lamp.add_fire(20.0)
	await _seconds(0.8)
	var out := lamp.global_position.normalized()
	var unit := await _stand(OFFERLING, lamp.global_position + out * (_data.lamp_light + 3.0))
	var smoke := unit.find_child("DarkShell", true, false) as Node3D
	assert_true(unit.in_dark and smoke != null, "a demon waits in the dark in its shell")
	unit.global_position = lamp.global_position + out * 12.0
	await _frames(4)
	assert_true(is_instance_valid(smoke) and smoke.is_visible_in_tree() and smoke.scale.y > 0.0, "its shell is seen to tear as it walks into the light")
	assert_true(unit.current_state == Enums.EnemyState.STAGGER and unit.stagger_timer <= _data.shell_flinch, "and it stops short")
	assert_true(unit.apply_stun(1.0), "a stun can still follow")
	await _seconds(0.6)
	assert_true(not is_instance_valid(smoke), "the torn shell is gone")
	await _remove([unit])
	_put_out()


func test_burst() -> void:
	var lamp := _lamp(1)
	var out := lamp.global_position.normalized()
	await _put_commander(lamp.global_position + Vector3(2.0, 0, 0))
	lamp.add_fire(_data.lamp_most)
	await _seconds(0.8)
	assert_true(not lamp.can_burst(), "with no enemy in its light a lamp does not burst")
	var near := await _stand(OFFERLING, lamp.global_position + out * 12.0)
	var far := await _stand(OFFERLING, lamp.global_position + out * (_data.lamp_light + 4.0))
	var boss := await _stand(BOSS, lamp.global_position + out * 8.0)
	await _frames(4)
	assert_true(lamp.can_burst(), "with one it can")
	await _put_commander(lamp.global_position + Vector3(_data.feed_reach + 2.0, 0, 0))
	await get_tree().process_frame
	assert_true(not lamp.can_burst() and not lamp.burst(), "but not from afar")
	await _put_commander(lamp.global_position + Vector3(2.0, 0, 0))
	await get_tree().process_frame
	var boss_hp := boss.health.hp
	near.has_ward = true
	near.effect_ward_left = 5.0
	var press := InputEventAction.new()
	press.action = SoulLamp.ACTION
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	assert_true(not lamp.is_burning(), "the interact key bursts it, and all its fire is gone")
	assert_true(near.health.max_hp - near.health.hp <= 1, "the burst takes no HP at once (%d)" % (near.health.max_hp - near.health.hp))
	assert_true(near.current_state == Enums.EnemyState.STAGGER and near.stagger_timer > _data.burst_stun - 0.2 and is_equal_approx(_data.burst_stun, 4.0), "and stuns for four seconds, past the longest any other stun lasts")
	assert_true(near.burn_timer > 0.0 and absf(near.burn_per_tick * _data.burst_burn_seconds - near.health.max_hp * 0.3) < 1.0, "and 30% of max HP burns off")
	assert_true(not near.has_ward and not near.is_effect_warded(), "its shields are gone at once")
	await _seconds(0.5)
	var fire := near.get_node_or_null(^"SoulBurn") as SoulBurn
	assert_true(fire != null and fire.visible, "in blue fire, seen on the demon")
	near.set_physics_process(true)
	await _seconds(_data.burst_burn_seconds + 0.4)
	near.set_physics_process(false)
	var lost := near.health.max_hp - near.health.hp
	assert_true(absi(lost - roundi(near.health.max_hp * 0.3)) <= 3, "the fire takes about 30%% of max HP in all (%d of %d)" % [lost, near.health.max_hp])
	assert_true(near.health.hit_by_commander, "it counts as the commander's hit")
	assert_true(far.health.hp == far.health.max_hp and far.health.shell > 0, "nothing beyond the light is touched")
	var boss_lost := boss_hp - boss.health.hp
	assert_true(is_equal_approx(_data.burst_boss_share, 0.03) and absi(boss_lost - roundi(boss.health.max_hp * 0.03)) <= 1,
		"a boss loses 3%% of max HP at once (%d of %d)" % [boss_lost, boss.health.max_hp])
	assert_true(boss.current_state != Enums.EnemyState.STAGGER and boss.burn_timer <= 0.0, "and is neither stunned nor set on fire")
	lamp.add_fire(_data.burst_least - 1.0)
	await _seconds(0.8)
	assert_true(not lamp.can_burst(), "a lamp with little fire does not burst")
	lamp.add_fire(_data.lamp_most * 0.5 - lamp.fuel)
	near.burn_timer = 0.0
	assert_true(lamp.burst() and absf(near.burn_per_tick * _data.burst_burn_seconds - near.health.max_hp * 0.15) < 1.0, "half the fire, half the burn")
	await _remove([near, far, boss])
	_put_out()


func test_slow() -> void:
	var lamp := _lamp(1)
	var out := lamp.global_position.normalized()
	await _put_commander(Vector3(0, 0, -9))
	var unit := await _stand(OFFERLING, lamp.global_position + out * 2.0)
	var boss := await _stand(BOSS, lamp.global_position + out * 6.0)
	await _seconds(0.6)
	assert_true(is_equal_approx(unit.get_slow_factor(), 1.0), "the little flame of a lamp without fire slows nobody")
	lamp.add_fire(_data.lamp_most)
	await _seconds(1.2)
	assert_true(is_equal_approx(unit.get_slow_factor(), 0.85), "the light of its fire slows an enemy by 15%% (%.2f)" % unit.get_slow_factor())
	assert_true(is_equal_approx(boss.get_slow_factor(), 1.0), "but no boss")
	await _remove([unit, boss])
	_put_out()


func test_revival() -> void:
	var slot := (_level.get_node(^"Slots") as SlotManager).get_all_slots()[2] as Slot
	var tower := ARROW.instantiate() as Tower
	tower.level = 2
	slot.place_tower(tower)
	await _frames(3)
	var whole := tower.health.max_hp
	slot.ruin()
	await _frames(3)
	assert_true(slot.state == Enums.SlotState.RUINED and _lamps._revivals.has(slot.slot_id), "a fallen tower waits for souls")
	var ground := slot.global_position * Vector3(1, 0, 1)
	await _put_commander(ground + Vector3(_data.revive_reach + 1.0, 0, 0))
	_lamps.carried = 5
	await _seconds(0.5)
	assert_true(_lamps.carried == 5, "from afar it gets none")
	await _put_commander(ground + Vector3(_data.revive_reach - 1.0, 0, 0))
	await _seconds(_data.feed_interval * 5 + 0.5)
	var revival: TowerRevival = _lamps._revivals[slot.slot_id]
	assert_true(_lamps.carried == 0 and revival.souls == 5, "the commander beside it gives what it carries, by itself")
	await _put_commander(Vector3(0, 0, -9))
	EventBus.wave_cleared.emit(1)
	await _frames(3)
	assert_true(revival.souls == 5, "and the rubble keeps it")
	revival.souls = _data.revive_souls - 2
	_lamps.carried = 5
	await _put_commander(ground + Vector3(_data.revive_reach - 1.0, 0, 0))
	await _seconds(_data.feed_interval * 5 + 0.5)
	assert_true(_data.revive_souls == 32 and slot.state == Enums.SlotState.OCCUPIED and _lamps.carried == 3, "with 32 souls it stands again and takes no more")
	assert_true(slot.tower != null and slot.tower.level == 2 and slot.tower.health.hp == whole and slot.tower.data.id == &"arrow",
			"the same tower, at its level and with all its HP")
	assert_true(_lamps._revivals.is_empty(), "nothing is left to feed")
	_lamps.carried = 0
	slot.ruin()
	await _frames(3)
	assert_true(_lamps._revivals.has(slot.slot_id) and _lamps._revivals[slot.slot_id].souls == 0, "it can fall and come back again")
	EventBus.run_started.emit()
	assert_true(_lamps._revivals.is_empty(), "a new run forgets it")
	slot.set_state(Enums.SlotState.EMPTY)
	await _frames(3)


func test_leech() -> void:
	var lamp := _lamp(1)
	lamp.add_fire(20.0)
	var leech := await _stand(LEECH, lamp.global_position + Vector3(_data.leech_reach - 0.5, 0, 0))
	await _seconds(1.0)
	assert_true(is_equal_approx(lamp.fuel, 20.0 - _data.leech_drink), "a leech at a lamp drinks its share, once")
	await _remove([leech])
	_put_out()


func test_tower_reach() -> void:
	var towers: Array[Node] = []
	for slot in (_level.get_node(^"Slots") as SlotManager).get_all_slots():
		var tower := ARROW.instantiate() as Tower
		tower.position = slot.global_position
		add_child(tower)
		tower.set_physics_process(false)
		towers.append(tower)
	var reach := (towers[0] as Tower).get_attack_range()
	for lamp in _lamps.lamps():
		lamp.add_fire(20.0)
	await _frames(4)
	assert_true(is_equal_approx((towers[0] as Tower).get_attack_range(), reach) and reach > _data.tower_light, "a tower reaches as far as its level says, past its own light")
	assert_true(_rule._zones.size() == 20 and _rule._zones.size() <= DarknessRule.MAX_LIGHTS, "with every tower and lamp the %d lights fit the shader" % _rule._zones.size())
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	camera.position = Vector3(0, 10, 200)
	camera.look_at(Vector3(0, 0, 400))
	var shown: Array[int] = []
	for view in 2:
		await _frames(2)
		await get_tree().process_frame
		shown.append((_rule.overlay.material_override as ShaderMaterial).get_shader_parameter(&"light_count"))
		camera.position = _lamp(1).global_position + Vector3(0, 12, 0.1)
		camera.look_at(_lamp(1).global_position)
	await get_tree().process_frame
	shown.append((_rule.overlay.material_override as ShaderMaterial).get_shader_parameter(&"light_count"))
	assert_true(shown[0] == 0 and shown[2] > 0 and shown[2] < 20, "only the lights in the picture are drawn (%s)" % [shown])
	camera.free()
	await _remove(towers)


func test_lit_map() -> void:
	var unit := await _stand(OFFERLING, FAR)
	assert_true(unit.health.shell > 0 and _lamp(1).is_burning(), "before WAVE ??? there are shells and fire")
	EventBus.hidden_wave_started.emit(0.0)
	await _frames(4)
	var late := await _stand(OFFERLING, FAR + Vector3(3, 0, 0))
	assert_true(unit.health.shell == 0 and late.health.shell == 0, "WAVE ??? leaves no shell")
	_lamps.carried = 3
	await _put_commander(_lamp(1).global_position + Vector3(2, 0, 0))
	await _seconds(0.4)
	assert_true(_lamps.carried == 3 and _lamps.lamps().all(func(lamp: SoulLamp) -> bool: return not lamp.is_burning()), "and the lamps rest")
