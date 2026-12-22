extends Node
## Turns ordinary waves of the underground map into cocoons: at the wave's start part of its queued
## units is taken off the demon gate's queue and shared between two or three broods, dropped anywhere
## in a zone far from the wall and well apart from each other. How much leaves the gate differs from
## wave to wave, and some waves send no cocoon at all. The wave still counts every unit: it clears
## when every source is gone and every unit they let out is dead.

const BROOD := preload("res://levels/cave/brood.tscn")
const BROOD_DATA := preload("res://levels/cave/brood_data.tres")
const BroodScript := preload("res://levels/cave/brood.gd")
const Events := preload("res://levels/cave/cave_events.gd")
const BOMBER := preload("res://levels/cave/enemies/units/bomber.tscn")
const BAT := preload("res://levels/cave/enemies/units/bat.tscn")
const CIRCLE := preload("res://levels/arena/spawn_circle/spawn_circle.tscn")
## The wave the cocoons first fall on is rolled for each run between these; they are always met there.
const FIRST_WAVE_MIN := 4
const FIRST_WAVE_MAX := 6
## How many fall, as [count, weight]: before THREE_FROM_WAVE and from it on.
const THREE_FROM_WAVE := 7
const EARLY_COUNTS: Array[Vector2] = [Vector2(1.0, 40.0), Vector2(2.0, 60.0)]
const LATE_COUNTS: Array[Vector2] = [Vector2(1.0, 15.0), Vector2(2.0, 45.0), Vector2(3.0, 40.0)]
## [share of the wave that walks in from the demon gate, weight]. A share of 1 means no cocoon.
const GATE_SHARES: Array[Vector2] = [Vector2(1.0, 35.0), Vector2(0.5, 30.0), Vector2(1.0 / 3.0, 22.0),
		Vector2(0.25, 13.0)]
## The share of the first cocoon wave, so the cocoons are always met there.
const FIRST_SHARE := 0.5
## Where cocoons may land, as (x, z): 34 to 58 metres out from the wall's face.
const ZONE := Rect2(16.0, -21.0, 24.0, 42.0)
## The demon gate's mouth, kept clear of cocoons.
const GATE_MOUTH := Rect2(30.0, -9.0, 20.0, 18.0)
## How far inside the rock's edge a cocoon lands.
const EDGE_MARGIN := 4.5
## Metres between cocoons, at least: too far to burst two before they hatch. Three have a little less
## room to stand in.
const APART := 22.0
const APART_OF_THREE := 20.0
const SceneryScript := preload("res://levels/cave/cave_scenery.gd")
## cocoon_hp: a flat part, a share of the HP held, and the bounds of the two together.
const HP_BASE := 80.0
const HP_PER_HELD := 0.25
const HP_MIN := 140
const HP_MAX := 500
## Game seconds between the units one rift lets out.
const RIFT_INTERVAL := 1.2
## Seconds the first cocoon of a wave to split hangs, and how much longer each next one does, rolled
## between these: apart, so the rifts open one after another instead of pouring out together.
const HATCH_FIRST := Vector2(9.0, 16.0)
const HATCH_GAP := Vector2(5.0, 9.0)

var _broods: Array[Enemy] = []
## Bombers of a rush still to come, the wave they belong to, and the seconds to the next.
var _bombs := 0
var _bomb_wave := 0
var _bomb_clock := 0.0
## Spots of the rush's bombers and of what a rift lets out, drawn from the run's seed (CONTRIBUTING 4).
var _spot_rng: RandomNumberGenerator
var _gold_of: Dictionary = {}
## Enemy scene -> its base HP, for what a cocoon holding it is worth.
var _hp_of: Dictionary = {}


func _ready() -> void:
	EventBus.wave_started.connect(_on_wave_started)


func _on_wave_started(wave: int, is_boss: bool) -> void:
	if not is_boss:
		# The queue and its counts are settled once start_combat has returned.
		_seed_wave.call_deferred(wave)


func _seed_wave(wave: int) -> void:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves == null:
		return
	var event := Events.of_wave(wave)
	if event != &"":
		Events.announce(event)
	if event == Events.BOMBS:
		_bombs = Events.BOMB_COUNT
		_bomb_wave = wave
		_bomb_clock = Events.BOMB_DELAY
	var first := first_wave(waves.run_seed)
	if wave < first:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([waves.run_seed, "brood", wave])
	var gate_share := FIRST_SHARE if wave == first else _roll_share(rng)
	var crowded := event == Events.BURST or event == Events.DENSE
	if crowded:
		gate_share = GATE_SHARES[-1].x
	if gate_share >= 1.0:
		return
	var taken := _take_from_queue(waves, wave, gate_share)
	if taken.is_empty():
		return
	var count := mini(3 if crowded else roll_count(rng, wave), taken.size())
	var places := pick_places(rng, count)
	var hatch := hatch_times(rng, count)
	if event == Events.BURST:
		hatch.fill(Events.BURST_HATCH)
	for i in count:
		var share: Array[PackedScene] = []
		for k in range(i, taken.size(), count):
			share.append(taken[k])
		_drop(waves, wave, share, places[i], hatch[i])


## A cocoon's HP before the wave's own scaling: the more it carries, the tougher its shell. held is
## the base HP of everything inside.
static func cocoon_hp(held: int) -> int:
	return clampi(roundi(HP_BASE + held * HP_PER_HELD), HP_MIN, HP_MAX)


## The wave this run's cocoons start on.
static func first_wave(run_seed: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "first_brood"])
	return rng.randi_range(FIRST_WAVE_MIN, FIRST_WAVE_MAX)


static func _roll_share(rng: RandomNumberGenerator) -> float:
	return _pick(rng, GATE_SHARES)


static func roll_count(rng: RandomNumberGenerator, wave: int) -> int:
	return int(_pick(rng, LATE_COUNTS if wave >= THREE_FROM_WAVE else EARLY_COUNTS))


## One of the [value, weight] entries, by weight.
static func _pick(rng: RandomNumberGenerator, entries: Array[Vector2]) -> float:
	var total := 0.0
	for entry in entries:
		total += entry.y
	var roll := rng.randf() * total
	for entry in entries:
		roll -= entry.y
		if roll <= 0.0:
			return entry.x
	return entries[0].x


## Random spots in the zone, APART metres from each other: whole sets are rolled until one keeps
## the spacing. Should that keep failing, the spacing shrinks a metre at a time, so there is always an
## answer.
static func pick_places(rng: RandomNumberGenerator, count: int) -> Array[Vector3]:
	var rock := Geometry2D.offset_polygon(PackedVector2Array(SceneryScript.OUTLINE), -EDGE_MARGIN)
	var apart := APART_OF_THREE if count > 2 else APART
	var places: Array[Vector3] = []
	var sets := 0
	while places.size() < count:
		places.clear()
		for tries in 24:
			var flat := Vector2(rng.randf_range(ZONE.position.x, ZONE.end.x), rng.randf_range(ZONE.position.y, ZONE.end.y))
			if GATE_MOUTH.has_point(flat):
				continue
			if not rock.any(func(part: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(flat, part)):
				continue
			var at := Vector3(flat.x, 0.0, flat.y)
			if places.all(func(other: Vector3) -> bool: return other.distance_to(at) >= apart):
				places.append(at)
				if places.size() == count:
					break
		sets += 1
		if sets % 50 == 0:
			apart = maxf(apart - 1.0, 0.0)
	return places


## The hatch time of each of count cocoons, in a rolled order.
static func hatch_times(rng: RandomNumberGenerator, count: int) -> Array:
	var times: Array = [rng.randf_range(HATCH_FIRST.x, HATCH_FIRST.y)]
	for i in range(1, count):
		times.append(times[i - 1] + rng.randf_range(HATCH_GAP.x, HATCH_GAP.y))
	for i in range(times.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var swapped: float = times[i]
		times[i] = times[other]
		times[other] = swapped
	return times


## The wave's units that go to the broods; gate_share of them stay queued for the gate.
func _take_from_queue(waves: WaveManager, wave: int, gate_share: float) -> Array[PackedScene]:
	waves._sync_spawn_waves(wave)
	var taken: Array[PackedScene] = []
	var kept: Array[PackedScene] = []
	var kept_waves: Array[int] = []
	var kept_starts: Array[bool] = []
	var seen := 0
	for i in waves.spawn_queue.size():
		var mine: bool = waves._spawn_waves[i] == wave
		if mine:
			seen += 1
		# Every unit that carries the running total past a whole number stays at the gate.
		# Bats fly in from the gate: a cocoon holds none.
		if mine and waves.spawn_queue[i] != BAT \
				and floori(seen * gate_share + 0.001) == floori((seen - 1) * gate_share + 0.001):
			taken.append(waves.spawn_queue[i])
			continue
		kept.append(waves.spawn_queue[i])
		kept_waves.append(waves._spawn_waves[i])
		kept_starts.append(waves._spawn_group_starts[i] if i < waves._spawn_group_starts.size() else true)
	waves.spawn_queue.assign(kept)
	waves._spawn_waves.assign(kept_waves)
	waves._spawn_group_starts.assign(kept_starts)
	waves._spawn_delays.resize(mini(waves._spawn_delays.size(), kept.size()))
	waves.total_wave_enemies -= taken.size()
	return taken


func _drop(waves: WaveManager, wave: int, share: Array[PackedScene], at: Vector3, hatch_after: float) -> void:
	var brood := BROOD.instantiate() as BroodScript
	brood.data = BROOD_DATA.duplicate()
	brood.share = share
	brood.cocoon_seconds = hatch_after
	var held := 0
	for scene in share:
		if not _gold_of.has(scene):
			var probe := scene.instantiate() as Enemy
			_gold_of[scene] = probe.data.gold_reward if probe.data != null else 0
			_hp_of[scene] = probe.data.base_hp if probe.data != null else 0
			probe.free()
		held += int(_hp_of[scene])
	brood.data.base_hp = cocoon_hp(held)
	brood.gold_of = _gold_of
	waves.apply_wave_scale_to(brood, wave)
	brood.position = at
	var holder: Node = waves.enemy_container if is_instance_valid(waves.enemy_container) else waves
	holder.add_child(brood)
	waves.register_wave_unit(brood)
	_broods.append(brood)
	EventBus.enemy_spawned.emit(brood)
	EventBus.enemy_count_changed.emit(waves.enemies_alive, waves.spawn_queue.size(), waves.total_wave_enemies)

	var circle := CIRCLE.instantiate() as SpawnCircle
	circle.radius = 2.6
	add_child(circle)
	circle.global_position = at
	circle.warn(true)
	get_tree().create_timer(BroodScript.FALL_SECONDS, false).timeout.connect(func() -> void:
		circle.warn(false)
		get_tree().create_timer(circle.fade_time, false).timeout.connect(circle.queue_free))


## The bombers of a rush, one after another out of the demon gate.
func _rush(waves: WaveManager, delta: float) -> void:
	_bomb_clock -= delta * TimeManager.arena_scale
	if _bomb_clock > 0.0:
		return
	_bomb_clock = Events.BOMB_GAP
	_bombs -= 1
	var enemy := BOMBER.instantiate() as Enemy
	enemy.reward_scale = Vector4.ZERO
	waves.total_wave_enemies += 1
	var at := waves.spawn_point + Vector3(_roll(waves, -2.0, 2.0), 0.0, _roll(waves, -5.0, 5.0))
	waves._flag_spawned[_bomb_wave] = waves._flag_spawned.get(_bomb_wave, 0) + 1
	waves._place_spawned_unit(enemy, at, _bomb_wave, false)


func _physics_process(delta: float) -> void:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if _bombs > 0 and waves != null:
		_rush(waves, delta)
	if _broods.is_empty():
		return
	for i in range(_broods.size() - 1, -1, -1):
		if not is_instance_valid(_broods[i]) or _broods[i].is_dead:
			_broods.remove_at(i)
			continue
		var brood := _broods[i] as BroodScript
		if waves == null or brood.stage != BroodScript.Stage.RIFT:
			continue
		brood.spawn_clock += delta * TimeManager.arena_scale
		if brood.spawn_clock < RIFT_INTERVAL:
			continue
		if brood.share.is_empty():
			brood.collapse()
		elif waves.enemies_alive < GameConfig.max_alive:
			brood.spawn_clock = 0.0
			_let_out(waves, brood)


func _let_out(waves: WaveManager, brood: BroodScript) -> void:
	var enemy := (brood.share.pop_front() as PackedScene).instantiate() as Enemy
	var wave := brood.spawn_wave
	waves._flag_spawned[wave] = waves._flag_spawned.get(wave, 0) + 1
	enemy.reward_scale = waves.get_reward_scale(wave)
	waves.total_wave_enemies += 1
	var at := brood.global_position + Vector3(-2.2, 0.0, _roll(waves, -1.6, 1.6))
	waves._place_spawned_unit(enemy, at, wave, waves._elite_slots.get(wave, []).has(waves._flag_spawned[wave]))


func _roll(waves: WaveManager, from: float, to: float) -> float:
	if _spot_rng == null:
		_spot_rng = RandomNumberGenerator.new()
		_spot_rng.seed = hash([waves.run_seed, "brood_spots"])
	return _spot_rng.randf_range(from, to)
