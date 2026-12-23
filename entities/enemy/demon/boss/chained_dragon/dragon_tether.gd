class_name DragonTether
extends Node3D
## The anchor the Chained Dragon hangs on until its leg chain breaks. It is hauled along until the target is near,
## then driven into the ground: from there the dragon walks no farther than the chain and strikes no farther than its
## own neck beyond that. When the target stays out of that, the anchor is torn out and hauled after it.

const LINKS := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_links.tscn")
## Where the chains hold, in the dragon's own space and in the anchor's.
const ANKLES: Array[Vector3] = [Vector3(1.9, 0.6, -2.4), Vector3(-1.9, 0.6, -2.4)]
const RING_HEIGHT := 1.35
## Metres past the chain at which the dragon was carried off, not walked: the anchor goes with it.
const TORN_AWAY := 1.5
const HAUL_TILT_DEG := 38.0
const HAUL_HEIGHT := 0.25
## Metres a second the anchor slides up when it was left far behind.
const HAUL_SPEED := 6.0
## Pieces each chain breaks into.
const WRECKED := 9
## Metres and radians a second a chain that is about to break shakes by, and how hot it gets by straining alone.
const SHAKE := 0.07
const SHAKE_SPEED := 45.0
const STRAIN_HEAT := 0.5

var planted := false
## Game seconds the target has been out of reach.
var strain := 0.0
## Whether it has been driven in once: the first walk in is no slower than any other.
var was_planted := false
## How near the chain is to breaking, 0 to 1: it glows and shakes. Only a picture.
var wrench := 0.0

var _dragon: ChainedDragon
var _links: Array[DragonLinks] = []
var _clock := 0.0

@onready var _model := $Model as Node3D


func setup(p_dragon: ChainedDragon) -> void:
	_dragon = p_dragon


func _ready() -> void:
	for ankle in ANKLES:
		var links := LINKS.instantiate() as DragonLinks
		add_child(links)
		_links.append(links)


## One tick between two moves. target is null while the dragon hunts nobody.
func tend(target: Node3D, delta: float) -> void:
	if planted and _gap(_dragon.feet()) > _dragon.own().chain_length + TORN_AWAY:
		uproot()
	if not planted:
		_trail(delta)
		if target != null and _dragon.gap_to(target) <= _dragon.own().plant_gap:
			plant()
		return
	if target == null or not _is_lost(target):
		strain = 0.0
		return
	strain += delta
	if strain >= _dragon.own().drag_after:
		uproot()


## Out of reach, or in reach but round a corner the chain does not go.
func _is_lost(target: Node3D) -> bool:
	return not reaches(target) or (_dragon.held_back and _dragon.gap_to(target) > _dragon.own().plant_gap)


func plant() -> void:
	planted = true
	was_planted = true
	strain = 0.0
	var spot := _dragon.floor_spot(global_position)
	global_position = spot
	_dragon.burst(DemonArea.circle(spot, 0.9))
	EventBus.sfx_requested.emit(&"enemy_siege", spot, -1)


func uproot() -> void:
	planted = false
	strain = 0.0


## The leg chain breaks: the anchor bursts and is gone.
func snap() -> void:
	_dragon.burst(DemonArea.circle(global_position * Vector3(1.0, 0.0, 1.0), 1.4))
	for links in _links:
		_dragon.fling_links(links.pieces(WRECKED), Vector3.UP * 4.0, 4.5)
	queue_free()


func _trail(delta: float) -> void:
	var behind := (global_position - _dragon.global_position) * Vector3(1.0, 0.0, 1.0)
	var excess := behind.length() - _dragon.own().trail_length
	if excess <= 0.0:
		return
	if behind.length() <= _dragon.own().chain_length + TORN_AWAY:
		excess = minf(excess, HAUL_SPEED * delta)
	global_position -= behind.normalized() * excess


## Metres round the anchor its blows reach.
func reach() -> float:
	return _dragon.own().chain_length + _dragon.own().strike_reach


func reaches(target: Node3D) -> bool:
	return _gap(_dragon.aim_point(target)) <= reach()


## Metres left at a point before the edge of its reach.
func room(at: Vector3) -> float:
	return maxf(0.0, reach() - _gap(at))


## Metres from a point that way to the circle so far round the anchor.
func along(from: Vector3, way: Vector3, radius: float) -> float:
	var out := (from - global_position) * Vector3(1.0, 0.0, 1.0)
	var ahead := out.dot(way)
	var under := ahead * ahead - out.length_squared() + radius * radius
	return maxf(0.0, sqrt(maxf(under, 0.0)) - ahead)


## The same point, drawn in to the circle so far round the anchor.
func within(at: Vector3, radius: float) -> Vector3:
	var out := (at - global_position) * Vector3(1.0, 0.0, 1.0)
	if out.length() <= radius:
		return at
	var edge := global_position + out.normalized() * radius
	return Vector3(edge.x, at.y, edge.z)


func _gap(at: Vector3) -> float:
	return DemonBoss._flat_length(at - global_position)


func _process(delta: float) -> void:
	if not is_instance_valid(_dragon):
		queue_free()
		return
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	var share := minf(1.0, delta * 10.0)
	var toward := (_dragon.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	if toward.length_squared() > 0.01:
		rotation.y = atan2(toward.x, toward.z)
	_model.rotation.x = lerpf(_model.rotation.x, 0.0 if planted else deg_to_rad(HAUL_TILT_DEG), share)
	_model.position.y = lerpf(_model.position.y, 0.0 if planted else HAUL_HEIGHT, share)
	var slack := clampf((_dragon.own().chain_length - toward.length()) * 0.35, 0.0, 1.2) if planted else 0.15
	var ring := _model.global_transform * (Vector3.UP * RING_HEIGHT)
	ring.y += sin(_clock * SHAKE_SPEED) * SHAKE * wrench
	var heat := maxf(wrench, clampf(strain / maxf(_dragon.own().drag_after, 0.01), 0.0, 1.0) * STRAIN_HEAT)
	for i in ANKLES.size():
		_links[i].span(ring, _dragon.joint(ANKLES[i]), slack * (1.0 - wrench))
		_links[i].glow(heat)
