extends Node
## The inferno's own ways of bringing a wave. Siege wagons: at a wave's start part of its queued units
## is taken off the spawn queue into one or two wagons that roll down the trenches. Stone throwers:
## two stand on the field for good, and on some waves a few of the units go to work one into the
## demons' hands. Wagons and a seized thrower count in the wave, which clears when they are gone and
## every unit is dead.
## On a co-op client it only puts up the throwers and the marked spots of wagons (follow): the server sends the rest.

const WagonScript := preload("res://levels/inferno/siege_wagon.gd")
const CatapultScript := preload("res://levels/inferno/siege_catapult.gd")
const WAGON := preload("res://levels/inferno/siege_wagon.tscn")
const WAGON_DATA := preload("res://levels/inferno/siege_wagon_data.tres")
const HULL := preload("res://levels/inferno/siege_hull.tscn")
const CATAPULT_DATA := preload("res://levels/inferno/siege_catapult_data.tres")
const CIRCLE := preload("res://levels/arena/spawn_circle/spawn_circle.tscn")
const Decor := preload("res://levels/inferno/inferno_decor.gd")

## The wave the wagons first come on and the thrower is first fought over, rolled for each run.
const FIRST_WAGON := Vector2i(3, 4)
const FIRST_CATAPULT := Vector2i(5, 6)
## [share of the wave that rides, weight]. 0 means no wagon.
const RIDERS: Array[Vector2] = [Vector2(0.0, 30.0), Vector2(0.5, 30.0), Vector2(1.0 / 3.0, 25.0), Vector2(0.25, 15.0)]
const FIRST_RIDERS := 0.5
const TWO_FROM_WAVE := 8
const TWO_CHANCE := 0.4
## Game seconds after the wave starts that a wagon sets off, and how much later a second one does.
const SET_OFF := Vector2(2.0, 8.0)
const SECOND_AFTER := Vector2(6.0, 12.0)
## Game seconds between the units a wagon lets out.
const RELEASE_EVERY := 3.5
## Game seconds before a wagon sets off that its spot is marked.
const WARN_LEAD := 2.0
const CATAPULT_CHANCE := 0.45
const SAPPERS := 4
## Sappers walk the lane like anyone until they are this near their thrower, then make for it.
const CALL_DISTANCE := 22.0
## Base health from which a unit is too big to ride in a wagon.
const TOO_BIG := 400
## Units that must not come down one trench in pairs (_on_enemy_spawned).
const APART: Array[StringName] = [&"crimson_elemental"]
## Metres from the thrower a sapper works at it from, and where round it they stand.
const WORK_RADIUS := 5.0
const SPOT_RADIUS := 2.9

## What a sapper "attacks" to stand hammering beside a thrower: it takes no damage.
class WorkSpot extends Node3D:
	func take_damage(_damage_input: Variant, _damage_type: Variant = null) -> int:
		return 0


## Wagons on the field or waiting to set off: {wagon, wait, lane, circle}.
var _wagons: Array[Dictionary] = []
## Co-op client: the circles that mark where wagons wait, by their place on the ground.
var _circles: Dictionary[Vector2, SpawnCircle] = {}
var _engines: Array[CatapultScript] = []
## The thrower the sappers are after, and they themselves.
var _target: CatapultScript
var _crew: Array = []
var _spots: Array[WorkSpot] = []
var _last_engine_wave := -10
## Enemy scene -> {hp, gold, fighter}, read once from the scene.
var _known: Dictionary = {}
var _spot_rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(CoopField.SIEGE)
	if CoopMode.is_client():
		set_physics_process(false)
	else:
		EventBus.wave_started.connect(_on_wave_started)
		EventBus.enemy_spawned.connect(_on_enemy_spawned)
	for site: Vector3 in Decor.CATAPULT_SITES:
		var engine := CatapultScript.new()
		engine.position = site
		engine.ready_wave = CatapultScript.FIRST_READY_WAVES[_engines.size()]
		add_child(engine)
		_engines.append(engine)
	for i in SAPPERS:
		var spot := WorkSpot.new()
		add_child(spot)
		_spots.append(spot)


## Two of the same strong one down one trench fight as one: the second takes the other trench. Those
## named here never ride a wagon or go out as sappers either, which would set them down side by side.
func _on_enemy_spawned(node: Node) -> void:
	var unit := node as Enemy
	if unit == null or unit.data == null or not unit.data.id in APART \
			or not WaveManager.is_in_zone(unit.spawn_zone_area, unit.global_position):
		return
	var side := signf(unit.global_position.z)
	if not _has_kin(unit, side) or _has_kin(unit, -side):
		return
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves == null:
		return
	# Its own wave's trenches: the next wave may already be out, and on others.
	for zone in waves.get_wave_zones(unit.spawn_wave):
		if signf(zone.global_position.z) == -side:
			# The trenches mirror each other.
			unit.global_position.z = -unit.global_position.z
			unit.spawn_zone_area = zone
			unit.lane_path = waves.get_zone_lane_curve(zone)
			return


## True when another living unit of the same kind is on that side of the field.
func _has_kin(unit: Enemy, side: float) -> bool:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var other := node as Enemy
		if other != null and other != unit and not other.is_dead and not other.in_hazard_room and other.data != null \
				and other.data.id == unit.data.id and signf(other.global_position.z) == side:
			return true
	return false


func _on_wave_started(wave: int, is_boss: bool) -> void:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var mended := false
	for engine in _engines:
		if waves != null:
			engine.hp_mult = waves.get_wave_mults(wave).x
		mended = engine.begin_wave(wave) or mended
	if mended:
		EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"inferno.event.catapult_ready", {})
	if not is_boss:
		# The queue and its counts are settled once start_combat has returned.
		seed_wave.call_deferred(wave)


## bosses is the run's own boss waves (WaveManager.get_boss_schedule).
static func first_wagon_wave(run_seed: int, bosses: Dictionary[int, StringName]) -> int:
	return _roll_in(run_seed, "first_wagon", FIRST_WAGON, bosses)


static func first_catapult_wave(run_seed: int, bosses: Dictionary[int, StringName]) -> int:
	return _roll_in(run_seed, "first_catapult", FIRST_CATAPULT, bosses)


static func _roll_in(run_seed: int, key: String, span: Vector2i, bosses: Dictionary[int, StringName]) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, key])
	var wave := rng.randi_range(span.x, span.y)
	# Nothing of ours comes on a boss wave.
	while bosses.has(wave):
		wave += 1
	return wave


static func roll_riders(rng: RandomNumberGenerator) -> float:
	var total := 0.0
	for entry in RIDERS:
		total += entry.y
	var roll := rng.randf() * total
	for entry in RIDERS:
		roll -= entry.y
		if roll <= 0.0:
			return entry.x
	return 0.0


func seed_wave(wave: int) -> void:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([waves.run_seed, "siege", wave])
	_spot_rng.seed = hash([waves.run_seed, "siege_spots", wave])
	_seed_engine(waves, wave, rng)
	_seed_wagons(waves, wave, rng)
	# The wave's elites are the last of its units to come out, and those would now be a wagon's riders, gone with it
	# if it is broken on the way. They are picked again among the units that still walk in.
	waves.repick_elite_slots(wave)
	# Units left the queue and wagons joined the wave: the counter on screen has not heard.
	EventBus.enemy_count_changed.emit(waves.enemies_alive, waves.spawn_queue.size(), waves.total_wave_enemies)


func _seed_wagons(waves: WaveManager, wave: int, rng: RandomNumberGenerator) -> void:
	var first := first_wagon_wave(waves.run_seed, waves.get_boss_schedule())
	if wave < first:
		return
	var share := FIRST_RIDERS if wave == first else roll_riders(rng)
	var lanes := _wave_lanes(waves, wave)
	if share <= 0.0 or lanes.is_empty():
		return
	# Every unit that carries the running total past a whole number rides, unless it is too big to.
	var riders := _take(waves, wave, func(seen: int, scene: PackedScene) -> bool:
		return floori(seen * share + 0.001) != floori((seen - 1) * share + 0.001) and _about(scene).hp < TOO_BIG and not _about(scene).kin)
	if riders.is_empty():
		return
	var count := 2 if wave >= TWO_FROM_WAVE and riders.size() > 3 and rng.randf() < TWO_CHANCE else 1
	var lane := rng.randi_range(0, lanes.size() - 1)
	var wait := rng.randf_range(SET_OFF.x, SET_OFF.y)
	for i in count:
		var mine: Array[PackedScene] = []
		for k in range(i, riders.size(), count):
			mine.append(riders[k])
		_add_wagon(waves, wave, mine, lanes[(lane + i) % lanes.size()], wait)
		wait += rng.randf_range(SECOND_AFTER.x, SECOND_AFTER.y)


## A wagon counts in the wave from the start and waits out of sight until it sets off.
func _add_wagon(waves: WaveManager, wave: int, riders: Array[PackedScene], lane: Path3D, wait: float) -> void:
	var wagon := WAGON.instantiate() as WagonScript
	wagon.data = WAGON_DATA.duplicate()
	wagon.share = riders
	wagon.lane = lane
	var held := 0
	var gold := {}
	for scene in riders:
		held += int(_about(scene).hp)
		gold[scene] = _about(scene).gold
	wagon.gold_of = gold
	wagon.data.base_hp = WagonScript.wagon_hp(held)
	waves.apply_wave_scale_to(wagon, wave)
	_holder(waves).add_child(wagon)
	waves.register_wave_unit(wagon)
	_park(wagon, true)
	wagon.docked.connect(_on_docked.bind(wagon))
	_wagons.append({"wagon": wagon, "wait": wait, "lane": lane, "circle": null})


func _park(wagon: WagonScript, parked: bool) -> void:
	wagon.visible = not parked
	wagon.process_mode = Node.PROCESS_MODE_DISABLED if parked else Node.PROCESS_MODE_INHERIT
	if parked:
		wagon.remove_from_group(&"enemy")
	else:
		wagon.add_to_group(&"enemy")


## Marks the spot shortly before, and waits while another wagon is still near the start of the lane.
func _wait_to_set_off(entry: Dictionary, delta: float) -> void:
	var wagon := entry.wagon as WagonScript
	entry.wait = float(entry.wait) - delta
	if float(entry.wait) <= WARN_LEAD and entry.circle == null:
		entry.circle = _mark_spot(wagon.global_position)
	if float(entry.wait) > 0.0:
		return
	for other in _wagons:
		var ahead := other.wagon as WagonScript
		if other != entry and is_instance_valid(ahead) and ahead.visible and other.lane == entry.lane \
				and ahead.travelled < WagonScript.FOLLOW_GAP:
			return
	_drop_circle(entry)
	_set_off(wagon)


func _mark_spot(at: Vector3) -> SpawnCircle:
	var circle := CIRCLE.instantiate() as SpawnCircle
	circle.radius = 2.8
	add_child(circle)
	circle.global_position = at
	circle.warn(true)
	return circle


#region Co-op
## Server: where the circles of the wagons yet to set off stand.
func pack() -> PackedVector2Array:
	var places := PackedVector2Array()
	for entry in _wagons:
		if is_instance_valid(entry.circle):
			var at := (entry.circle as Node3D).global_position
			places.append(Vector2(at.x, at.z))
	return places


## Client: those circles and no others.
func follow(places: PackedVector2Array) -> void:
	for place: Vector2 in _circles.keys():
		if not place in places:
			_circles[place].queue_free()
			_circles.erase(place)
	for place in places:
		if not _circles.has(place):
			_circles[place] = _mark_spot(Vector3(place.x, 0.0, place.y))


## Server: every player's machine shows the jump of a unit let out. Not a Unit in the arguments: it may be gone by now.
func _tell_hop(unit: Variant, from: Vector3) -> void:
	if not is_instance_valid(unit):
		return
	var word: Variant = CoopMode.word_of_unit(unit)
	if word != null:
		CoopMode.tell(["hop", word, from])
#endregion


func _drop_circle(entry: Dictionary) -> void:
	if is_instance_valid(entry.circle):
		entry.circle.queue_free()
	entry.circle = null


func _set_off(wagon: WagonScript) -> void:
	_park(wagon, false)
	EventBus.enemy_spawned.emit(wagon)


func _on_docked(wagon: WagonScript) -> void:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves == null:
		return
	# Everything left jumps down at the gate at once.
	while not wagon.share.is_empty():
		_let_out(waves, wagon, wagon.share.pop_front())
	EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"inferno.event.wagon_gate", {})


func _let_out(waves: WaveManager, wagon: WagonScript, scene: PackedScene) -> void:
	var back := -wagon.heading()
	var aside := back.cross(Vector3.UP) * _spot_rng.randf_range(-1.5, 1.5)
	var unit := waves.spawn_held_unit(scene, wagon.global_position + back * 3.4 + aside, wagon.spawn_wave)
	unit.lane_path = wagon.lane
	var from := wagon.global_position + back * 2.0 + Vector3.UP * 1.4
	show_hop(unit, from)
	# The unit has no number before the end of this frame (CoopServer): the word waits for it.
	if CoopMode.is_server():
		_tell_hop.call_deferred(unit, from)


## The unit's body jumps from the wagon's back to where it was put.
static func show_hop(unit: Enemy, from: Vector3) -> void:
	var body := unit.get_node_or_null(^"Model") as Node3D
	if body == null:
		return
	var offset := from - unit.global_position
	var rest := body.position
	body.create_tween().tween_method(func(t: float) -> void:
		body.position = rest + unit.global_basis.inverse() * (offset * (1.0 - t) + Vector3.UP * sin(t * PI) * 0.9),
			0.0, 1.0, 0.45)


func _seed_engine(waves: WaveManager, wave: int, rng: RandomNumberGenerator) -> void:
	var first := first_catapult_wave(waves.run_seed, waves.get_boss_schedule())
	var due := wave >= first and wave - _last_engine_wave >= 2 and rng.randf() < CATAPULT_CHANCE
	var theirs := _engines.any(func(engine: CatapultScript) -> bool: return engine.stage == CatapultScript.Stage.THEIRS)
	if _target != null or theirs or not (wave == first or due):
		return
	# A broken one first: the demons mend it. Else they go to seize a ready one.
	var open := _engines.filter(func(engine: CatapultScript) -> bool: return engine.stage == CatapultScript.Stage.BROKEN)
	if open.is_empty():
		open = _engines.filter(func(engine: CatapultScript) -> bool: return engine.stage == CatapultScript.Stage.READY)
	if open.is_empty():
		return
	var crew := {"left": SAPPERS}
	var sappers := _take(waves, wave, func(_seen: int, scene: PackedScene) -> bool:
		if crew.left <= 0 or not _about(scene).fighter:
			return false
		crew.left -= 1
		return true)
	if sappers.is_empty():
		return
	_last_engine_wave = wave
	var from: Array[Vector3] = []
	for scene in sappers:
		from.append(waves.random_spawn_zone_point(wave))
	_send_sappers(waves, wave, open[rng.randi_range(0, open.size() - 1)], sappers, from)


## Puts the sappers on the field at from and sets them on engine.
func _send_sappers(waves: WaveManager, wave: int, engine: CatapultScript, sappers: Array[PackedScene],
		from: Array[Vector3]) -> void:
	_target = engine
	for i in _spots.size():
		var around := Vector2.from_angle(TAU * (i + 0.5) / _spots.size()) * SPOT_RADIUS
		_spots[i].global_position = _target.global_position + Vector3(around.x, 0.0, around.y)
	_crew.clear()
	for i in sappers.size():
		_crew.append(waves.spawn_held_unit(sappers[i], from[i], wave))
	EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"inferno.event.catapult", {})


## The sappers finished: the thrower can now be shot at, and counts in the wave.
func _hand_over(engine: CatapultScript) -> void:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves == null:
		return
	var hull := HULL.instantiate() as Enemy
	hull.data = CATAPULT_DATA.duplicate()
	waves.apply_wave_scale_to(hull, engine.wave)
	hull.position = engine.position
	_holder(waves).add_child(hull)
	waves.register_wave_unit(hull)
	engine.hull = hull
	EventBus.enemy_spawned.emit(hull)
	EventBus.enemy_count_changed.emit(waves.enemies_alive, waves.spawn_queue.size(), waves.total_wave_enemies)
	EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"inferno.event.catapult_fire", {})


## The sappers, their work over one way or the other, go back to the fight.
func _disband() -> void:
	for sapper: Variant in _crew:
		if is_instance_valid(sapper) and not sapper.is_dead and sapper.taunt_anchor in _spots:
			sapper.release_hold()
	_crew.clear()
	_target = null


## Takes the wave's queued units that rides says yes to off the spawn queue. It is asked with the
## unit's number among the wave's (from 1) and its scene.
func _take(waves: WaveManager, wave: int, rides: Callable) -> Array[PackedScene]:
	var queued := waves.queued_units(wave)
	var picks: Array[int] = []
	for i in queued.size():
		if rides.call(i + 1, queued[i]):
			picks.append(i)
	return waves.take_queued_units(wave, picks)


func _about(scene: PackedScene) -> Dictionary:
	if not _known.has(scene):
		var probe := scene.instantiate() as Enemy
		var data := probe.data
		# A unit with business of its own (a beetle's ball, a slime's partners) would walk off the job.
		_known[scene] = {"hp": data.base_hp if data != null else 0, "gold": data.gold_reward if data != null else 0,
				"kin": data != null and data.id in APART,
				"fighter": data != null and not data.is_ranged and not data.is_flying and not data.explode_on_contact
				and not data.id in APART and not probe.has_method(&"keeps_own_business")}
		probe.free()
	return _known[scene]


func _holder(waves: WaveManager) -> Node:
	return waves.enemy_container if is_instance_valid(waves.enemy_container) else waves


## The trenches this wave comes down: a wagon keeps to them, so none rolls in where no warning is lit.
func _wave_lanes(waves: WaveManager, wave: int) -> Array[Path3D]:
	var lanes: Array[Path3D] = []
	for zone in waves.get_wave_zones(wave):
		var lane := waves.get_zone_lane_curve(zone)
		if lane != null and not lane in lanes:
			lanes.append(lane)
	return lanes


func _lanes() -> Array[Path3D]:
	var lanes: Array[Path3D] = []
	for node in get_tree().get_nodes_in_group(&"lane_curve"):
		if node is Path3D:
			lanes.append(node)
	return lanes


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	for i in range(_wagons.size() - 1, -1, -1):
		var entry := _wagons[i]
		if not is_instance_valid(entry.wagon) or (entry.wagon as Enemy).is_dead:
			_drop_circle(entry)
			_wagons.remove_at(i)
			continue
		var wagon := entry.wagon as WagonScript
		if wagon.process_mode == Node.PROCESS_MODE_DISABLED:
			_wait_to_set_off(entry, delta)
			continue
		if waves == null or wagon.arrived or wagon.share.is_empty() or wagon.release_clock < RELEASE_EVERY:
			continue
		if waves.enemies_alive < GameConfig.max_alive:
			wagon.release_clock = 0.0
			_let_out(waves, wagon, wagon.share.pop_front())
	_work_engine(delta)


func _work_engine(delta: float) -> void:
	if _target == null:
		return
	# Theirs already: a commander working it is thrown off when they reach it.
	if _target.stage == CatapultScript.Stage.THEIRS:
		_disband()
		return
	var alive := 0
	var at_work := 0
	for i in _crew.size():
		var sapper: Variant = _crew[i]
		if not is_instance_valid(sapper) or sapper.is_dead or sapper.is_frenzied:
			continue
		alive += 1
		var away: Vector3 = sapper.global_position - _target.global_position
		var distance := Vector2(away.x, away.z).length()
		if distance > CALL_DISTANCE:
			continue
		# A Battle Cry draws one off for a while; the work calls it back after.
		if sapper.taunt_timer <= 0.0:
			sapper.apply_commander_taunt(_spots[i], 6.0)
		if distance <= WORK_RADIUS:
			at_work += 1
	if alive == 0:
		_target.give_up()
		_disband()
		return
	_target.work(delta, at_work)
	if _target.stage == CatapultScript.Stage.THEIRS:
		_hand_over(_target)
		_disband()
