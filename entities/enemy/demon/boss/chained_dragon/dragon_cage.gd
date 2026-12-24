class_name DragonCage
extends Node3D
## The cage of the Chained Dragon's stakes: posts round a circle with chains between them. The commander inside is
## held: each time it pushes through between two standing stakes it is hit and dragged back. A broken stake leaves the
## way on both its sides open. It opens by itself after its time, or once the commander is out.

## Loaded with the cage and not with this script: that of the stake knows it, and the scene loses its script when that
## one loads first.
const STAKE_PATH := "res://entities/enemy/demon/boss/chained_dragon/dragon_chain.tscn"
const LINKS := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_links.tscn")
const CHAIN_HEIGHTS: Array[float] = [0.55, 1.15]
const PULL_SECONDS := 0.45
## Game seconds until it tries again on a commander its blow did not hurt.
const RETRY := 0.1
## A stake this far off its place would stand in rock or against the barrier: none goes there.
const OFF_PLACE := 0.8
## The chains flare as the cage shuts and then keep a faint glow: how long the flare takes to go, and that glow.
const FLARE_TIME := 0.8
const GLOW := 0.3

var _dragon: ChainedDragon
var _size := 3.0
var _left := 0.0
var _next_blow := 0.0
var _age := 0.0
var _spots: Array[Vector3] = []
var _stakes: Array[DemonProp] = []
## Stakes that can be walked past: those broken, and those that never stood.
var _gone: Array[bool] = []
## Stakes still to come out of the ground.
var _to_drive: Array[int] = []
## [links, first stake, second stake, whether it hangs loose]
var _chains: Array[Array] = []
var _stake_scene := load(STAKE_PATH) as PackedScene


func setup(p_dragon: ChainedDragon, size: float) -> void:
	_dragon = p_dragon
	_size = size
	_left = _dragon.own().cage_seconds


## Where the stakes of a cage would stand.
static func posts(middle: Vector3, size: float, count: int) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i in count:
		spots.append(middle + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count) * size)
	return spots


## Shuts it at once: it holds from now on, though its stakes come out of the ground one a tick.
func shut(count: int) -> void:
	var spots := posts(global_position * Vector3(1.0, 0.0, 1.0), _size, count)
	_spots = spots
	for i in count:
		_gone.append(DemonBoss._flat_length(_dragon.floor_spot(spots[i]) - spots[i]) > OFF_PLACE)
		_stakes.append(null)
		if not _gone[i]:
			_to_drive.append(i)


## Drives one stake and hangs the chains to those beside it that stand already.
func _drive(index: int) -> void:
	var stake := _stake_scene.instantiate() as DemonProp
	stake.hits_to_break = _dragon.own().stake_hits
	_dragon.place(stake, _spots[index])
	stake.broken.connect(_on_broken.bind(index))
	if stake is DragonStake:
		(stake as DragonStake).dragon = _dragon
	_stakes[index] = stake
	var count := _spots.size()
	_hang(posmod(index - 1, count), index)
	_hang(index, (index + 1) % count)
	_glow()


func _hang(first: int, second: int) -> void:
	if _gone[first] or _gone[second] or _stakes[first] == null or _stakes[second] == null:
		return
	for height in CHAIN_HEIGHTS:
		var links := LINKS.instantiate() as DragonLinks
		add_child(links)
		links.stout = 1.15
		links.span(_spots[first] + Vector3.UP * height, _spots[second] + Vector3.UP * height, 0.2)
		_chains.append([links, first, second, false])


func stakes() -> Array[DemonProp]:
	return _stakes.filter(func(stake: Variant) -> bool: return is_instance_valid(stake) and not (stake as DemonProp).is_dead)


func _on_broken(index: int) -> void:
	_gone[index] = true
	for chain in _chains:
		var links := chain[0] as DragonLinks
		if chain[3] or (chain[1] != index and chain[2] != index):
			continue
		chain[3] = true
		_drop(links, chain[2] if chain[1] == index else chain[1])
	if is_instance_valid(_dragon):
		var spots: Array[Vector3] = []
		for i in 7:
			spots.append(_spots[index] + Vector3.UP * (0.3 + 0.16 * i))
		_dragon.fling_links(spots, Vector3.UP * 3.0, 3.5)
		_dragon.feel(&"stake_broken", true)


## A chain that lost one of its stakes hangs from the other and lies on the ground, cold.
func _drop(links: DragonLinks, held: int) -> void:
	links.glow(0.0)
	if _gone[held]:
		links.visible = false
		return
	var from := _spots[held] + Vector3.UP * 0.8
	var out := (links._to - links._from) * Vector3(1.0, 0.0, 1.0)
	var away := (out if links._from.distance_to(from) < links._to.distance_to(from) else -out).rotated(Vector3.UP, randf_range(-0.5, 0.5))
	links.span(from, from * Vector3(1.0, 0.0, 1.0) + away * 0.7 + Vector3.UP * links.ground_height, 1.6)


func _glow() -> void:
	for chain in _chains:
		if not chain[3]:
			(chain[0] as DragonLinks).glow(lerpf(1.0, GLOW, minf(_age / FLARE_TIME, 1.0)))


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if not is_instance_valid(_dragon):
		open()
		return
	if not _to_drive.is_empty():
		_drive(_to_drive.pop_front())
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	if _age < FLARE_TIME:
		_age += delta
		_glow()
	_next_blow = maxf(0.0, _next_blow - delta)
	var who := _dragon.hero()
	if _left <= 0.0 or who == null:
		open()
		return
	var out := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	var past := out.length() - _size
	if past <= 0.0:
		return
	if past > _dragon.own().cage_slack or is_open_toward(out):
		open()
		return
	if _next_blow <= 0.0:
		_next_blow = _dragon.own().cage_interval if _hold(who, past) else RETRY


## Whether one of the two stakes the way leads between is broken.
func is_open_toward(way: Vector3) -> bool:
	var turn := fposmod(Vector3.FORWARD.signed_angle_to(way.normalized(), Vector3.UP), TAU) / TAU * _gone.size()
	var first := floori(turn) % _gone.size()
	return _gone[first] or _gone[(first + 1) % _gone.size()]


## Hits only the commander. True when it bled.
func _hold(who: Node3D, past: float) -> bool:
	if not _dragon.hit_hero(who, _dragon.own().cage_power):
		return false
	who.call(&"apply_pull", global_position, (past + 1.2) * 2.0 / PULL_SECONDS, PULL_SECONDS)
	return true


func open() -> void:
	if is_queued_for_deletion():
		return
	for stake in stakes():
		stake.cull(&"CAGE_OPEN")
	queue_free()
