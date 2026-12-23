class_name DragonCage
extends Node3D
## The cage of the Chained Dragon's stakes: posts round a circle with chains between them. The commander inside is
## held: each time it pushes through between two standing stakes it is hit and dragged back. A broken stake leaves the
## way on both its sides open. It opens by itself after its time, or once the commander is out.

const STAKE := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_chain.tscn")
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
var _stakes: Array[DemonProp] = []
## Stakes that can be walked past: those broken, and those that never stood.
var _gone: Array[bool] = []
## [links, first stake, second stake]
var _chains: Array[Array] = []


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


func shut(count: int) -> void:
	var spots := posts(global_position * Vector3(1.0, 0.0, 1.0), _size, count)
	for i in count:
		_gone.append(DemonBoss._flat_length(_dragon.floor_spot(spots[i]) - spots[i]) > OFF_PLACE)
		if _gone[i]:
			_stakes.append(null)
			continue
		var stake := STAKE.instantiate() as DemonProp
		stake.hits_to_break = _dragon.own().stake_hits
		_dragon.place(stake, spots[i])
		stake.broken.connect(_on_broken.bind(i))
		_stakes.append(stake)
	for i in count:
		var next := (i + 1) % count
		if _stakes[i] == null or _stakes[next] == null:
			continue
		for height in CHAIN_HEIGHTS:
			var links := LINKS.instantiate() as DragonLinks
			add_child(links)
			links.span(spots[i] + Vector3.UP * height, spots[next] + Vector3.UP * height, 0.2)
			_chains.append([links, i, next])
	_glow()


func stakes() -> Array[DemonProp]:
	return _stakes.filter(func(stake: Variant) -> bool: return is_instance_valid(stake) and not (stake as DemonProp).is_dead)


func _on_broken(index: int) -> void:
	_gone[index] = true
	for chain in _chains:
		var links := chain[0] as DragonLinks
		if links.visible and (chain[1] == index or chain[2] == index):
			links.visible = false
			if is_instance_valid(_dragon):
				_dragon.fling_links(links.pieces(4), Vector3.UP * 2.0, 2.0)


func _glow() -> void:
	for chain in _chains:
		(chain[0] as DragonLinks).glow(lerpf(1.0, GLOW, minf(_age / FLARE_TIME, 1.0)))


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if not is_instance_valid(_dragon):
		open()
		return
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
