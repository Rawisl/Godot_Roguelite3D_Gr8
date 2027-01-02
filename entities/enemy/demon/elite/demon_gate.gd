class_name DemonGate
extends Node3D
## One of the two wide gates of a Portal Warden, its face across the lane. Demons go from the first to the second;
## the commander goes through either and comes out of the other on the far side. Shows in the dark.

const GROUP := &"demon_gate"
const HEIGHT := 4.2
const SHUT_TIME := 0.35
## Metres before and behind its face it takes a body in, and how far past the other's it puts it.
const DEPTH := 0.7
const PAST := 1.5
## Game seconds before the same body is taken again.
const PASS_REST := 1.0
const FLOOR := 0.05

## The gate a demon comes out of; null for the far one.
var leads_to: DemonGate
## The other of the pair.
var other: DemonGate
var _width := 6.0
var _rise := 1.0
var _life := 10.0
var _age := 0.0
var _shut := -1.0
var _rest: Dictionary[int, float] = {}

@onready var _face := %Face as MeshInstance3D


## way: along the lane, toward the barrier.
func open(way: Vector3, width: float, rise: float, life: float, look: DemonFxLook) -> void:
	CoopMode.repeat(self, &"open", [way, width, rise, life, look])
	add_to_group(GROUP)
	add_to_group(DarkVeil.SHOWN_GROUP)
	rotation.y = atan2(way.x, way.z)
	_width = width
	_rise = maxf(rise, 0.05)
	_life = life
	(_face.mesh as QuadMesh).size = Vector2(width / 0.8, HEIGHT / 0.86)
	_face.position.y = HEIGHT * 0.5 + FLOOR
	look.paint(_face)
	_show()


func lead_to(far: DemonGate) -> void:
	CoopMode.repeat(self, &"lead_to", [far])
	leads_to = far
	other = far
	far.other = self


func is_open() -> bool:
	return _age >= _rise and _shut < 0.0


func shut() -> void:
	if _shut < 0.0:
		CoopMode.repeat(self, &"shut", [])
		_shut = 0.0
		remove_from_group(GROUP)


## Seconds it has stood.
func age() -> float:
	return _age


## A copy made after the others takes up where the server's is (CoopThings).
func catch_up(age_there: float) -> void:
	_age = maxf(_age, age_there)
	_show()


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _shut >= 0.0:
		_shut += delta
		if _shut >= SHUT_TIME:
			queue_free()
			return
	elif _age >= _rise + _life:
		shut()
	_show()
	for id in _rest.keys():
		_rest[id] -= delta
		if _rest[id] <= 0.0:
			_rest.erase(id)
	if is_open() and is_instance_valid(other) and other.is_open():
		_take_in()


## In a co-op run each machine takes its own commander through, and the server the units.
func _take_in() -> void:
	if not CoopMode.is_server():
		for node in get_tree().get_nodes_in_group(&"commander"):
			_take_commander(node as CharacterBody3D)
	if leads_to == null or CoopMode.is_client():
		return
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as DemonEnemy
		if unit == null or unit is DemonProp or unit.is_boss() or unit.is_dead or not _holds(unit) or unit.is_hidden_from_towers() \
				or unit.is_in_group(DemonRules.LIVING_ALTAR):
			continue
		_pass(unit, 1.0)
		unit.arrive()


func _take_commander(who: CharacterBody3D) -> void:
	if who == null or who.get(&"is_dead") == true or not _holds(who):
		return
	# On a player's machine the server keeps a held commander where its holder is.
	if CoopMode.is_client() and who.call(&"is_grabbed"):
		return
	# Out on the side it was going to.
	_pass(who, 1.0 if to_local(who.global_position).z <= 0.0 else -1.0)


func _holds(body: Node3D) -> bool:
	if _rest.has(body.get_instance_id()):
		return false
	var at := to_local(body.global_position)
	return absf(at.x) <= _width * 0.5 and absf(at.z) <= DEPTH


func _pass(body: Node3D, side: float) -> void:
	var at := to_local(body.global_position)
	var out := other.to_global(Vector3(at.x * 0.8, 0.0, side * PAST))
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		out = NavigationServer3D.map_get_closest_point(map, out)
	_rest[body.get_instance_id()] = PASS_REST
	other._rest[body.get_instance_id()] = PASS_REST
	body.global_position = Vector3(out.x, body.global_position.y, out.z)
	EventBus.sfx_requested.emit(&"film_ripple_enemy", out, -1)


func _show() -> void:
	var share := minf(_age / _rise, 1.0) * (1.0 - clampf(_shut / SHUT_TIME, 0.0, 1.0))
	ShaderParams.set_param(_face, &"share", share)
	ShaderParams.set_param(_face, &"clock", _age)
	ShaderParams.set_param(_face, &"fade", minf(share * 5.0, 1.0))
	ShaderParams.set_param(_face, &"pulse", clampf((_age - _rise) / 0.8, 0.0, 1.0))
