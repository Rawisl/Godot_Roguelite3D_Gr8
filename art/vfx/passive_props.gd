class_name PassiveProps
extends Node3D
## The things a passive card keeps in the world, so one look tells which card is held and how far it is: pieces that
## turn round the commander (ice shards, souls), swords fanned behind it and in flight, two orbs that join into a halo, a thin ring on
## the floor at a card's reach, and ghost swords stuck in enemies. All the pieces of a kind are one draw call (PassiveBatch),
## however many there are. PassiveCardFx makes one. Time is game time.

enum Shape { SHARD, SOUL }

const ICE := preload("res://art/materials/passive_ice_shard.tres")
const SOUL := preload("res://art/materials/passive_soul_body.tres")
const MAGIC := preload("res://art/materials/passive_magic_sword.tres")
const GHOST := preload("res://art/materials/passive_spirit_sword.tres")
const ORB_PHYSICAL := preload("res://art/materials/passive_orb_physical.tres")
const ORB_MAGIC := preload("res://art/materials/passive_orb_magic.tres")
const HALO := preload("res://art/materials/passive_halo.tres")
## Inner edge of a reach ring as a share of its radius: only a band is drawn, never the whole disc.
const RING_INNER := 0.78
const HALO_INNER := 0.5
## Seconds a ghost sword takes to drive in, and to break up.
const STICK_TIME := 0.07
const BREAK_TIME := 0.3

@export var orbit_radius := 1.0
@export var orbit_height := 1.2
@export var orbit_speed := 1.6
@export var shard_size := 0.85
@export var soul_size := 1.4
## The fan of swords: metres behind the back, height, degrees between two, and how long the small, middle and big are.
@export var fan_back := 0.5
@export var fan_height := 1.25
@export var fan_step_deg := 36.0
@export var fan_lengths: Array[float] = [1.25, 1.65, 2.3]
## Seconds a sword of the fan takes to tip over into its flight, the seconds it flies on after its hit, and the metres
## between it and each of the fading copies behind it.
@export var launch_time := 0.12
@export var fly_on_time := 0.2
@export var ghost_gap := 0.55
@export var orb_size := 0.24
@export var halo_radius := 0.95
@export var sword_length := 1.8
## Seconds a piece takes to grow in, and the ghost swords to pull out and stab.
@export var grow_time := 0.22
@export var burst_time := 0.24

var caster: Node3D
var _time := 0.0
## Turning pieces by card: {batch, sizes, lit, shape}.
var _orbits: Dictionary[StringName, Dictionary] = {}
var _rings: Dictionary[StringName, MeshInstance3D] = {}
var _fan: PassiveBatch
## The cards the fan and the orbs belong to.
var _fan_card: StringName
var _orbs_card: StringName
var _fan_sizes: Array[float] = [0.0, 0.0, 0.0]
var _fan_lit: Array[bool] = [false, false, false]
var _fan_places: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF]
## Swords in flight: {node (its place, for the trail), bolt (untyped: freed at its hit), away (from the bolt to where it
## left), dir, speed, length, age, past (seconds since the bolt was gone, -1 before)}.
var _flights: Array[Dictionary] = []
var _flight_batch: PassiveBatch
var _orbs: Array[MeshInstance3D] = []
var _halo: MeshInstance3D
var _orb_state := {"physical": 0.0, "magic": 0.0, "joined": false, "resting": false}
## What the orbs show, running after _orb_state.
var _filled := [0.0, 0.0]
var _join := 0.0
## Ghost swords: {enemy (untyped: may be freed), local (where it sits in the enemy), world (where it was when it came loose),
## state (Sword), age, wait, seed}.
var _swords: Array[Dictionary] = []
var _sword_batch: PassiveBatch
enum Sword { STUCK, BURSTING, FALLING }


func _ready() -> void:
	top_level = true


func _piece(mesh: Mesh, material: Material, parent: Node = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Kept out of the body's hit flash and ice.
	node.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	parent.add_child(node)
	return node


## count pieces of shape turn round the commander for card, the first lit of them shown.
func orbit(card: StringName, shape: Shape, count: int, lit: int) -> void:
	var entry: Dictionary = _orbits.get(card, {})
	if entry.is_empty():
		var sizes: Array[float] = []
		sizes.resize(count)
		entry = {"batch": PassiveBatch.make(self, PassiveShapes.shard() if shape == Shape.SHARD else PassiveShapes.soul(),
				ICE if shape == Shape.SHARD else SOUL), "sizes": sizes, "shape": shape}
		_orbits[card] = entry
	entry.lit = lit


## Where the i-th piece of card is now; the middle of the commander without one.
func piece_at(card: StringName, i: int) -> Vector3:
	if _orbits.has(card) and i >= 0 and i < _orbits[card].sizes.size():
		return _orbit_place(_orbits[card], i, caster.global_position).origin
	return caster.global_position + Vector3.UP * orbit_height


## A thin ring on the floor radius metres round the commander, in material.
func floor_ring(card: StringName, radius: float, material: ShaderMaterial) -> void:
	if not _rings.has(card):
		_rings[card] = _piece(PassiveShapes.ring(RING_INNER), material.duplicate())
	_rings[card].scale = Vector3(radius, 1.0, radius)


## The three magic swords behind the commander: small, middle, big; there says which it has.
func fan(card: StringName, there: Array[bool]) -> void:
	_fan_card = card
	if _fan == null:
		_fan = PassiveBatch.make(self, PassiveShapes.sword(), MAGIC)
	_fan_lit = there.duplicate()


## The size-th sword of the fan flies with bolt, length metres long. Returns the node at its middle.
func fly_sword(size: int, bolt: PassiveBolt, length: float) -> Node3D:
	if _flight_batch == null:
		_flight_batch = PassiveBatch.make(self, PassiveShapes.sword(), MAGIC)
	var from := _fan_places[size]
	if not from.is_finite():
		from = caster.global_position + Vector3.UP * fan_height
	var node := Node3D.new()
	add_child(node)
	node.global_position = from
	_flights.append({"node": node, "bolt": bolt, "away": from - bolt.global_position, "at": bolt.global_position, "dir": bolt.dir,
			"speed": bolt.speed, "length": length, "age": 0.0, "past": -1.0})
	return node


func _draw_flights(delta: float) -> void:
	if _flight_batch == null:
		return
	_flight_batch.start(_time)
	for i in range(_flights.size() - 1, -1, -1):
		var flight := _flights[i]
		flight.age = float(flight.age) + delta
		var bolt = flight.bolt
		if is_instance_valid(bolt) and not bolt.is_queued_for_deletion():
			flight.at = bolt.global_position
			flight.dir = bolt.dir
		else:
			flight.past = maxf(float(flight.past), 0.0) + delta
			flight.at += (flight.dir as Vector3) * float(flight.speed) * delta
		var gone := clampf(float(flight.past) / maxf(fly_on_time, 0.01), 0.0, 1.0)
		if gone >= 1.0:
			(flight.node as Node3D).queue_free()
			_flights.remove_at(i)
			continue
		var tipped := 1.0 - pow(1.0 - clampf(float(flight.age) / maxf(launch_time, 0.01), 0.0, 1.0), 3.0)
		var dir: Vector3 = flight.dir
		var length: float = flight.length
		var middle: Vector3 = flight.at + (flight.away as Vector3) * (1.0 - tipped)
		# From standing in the fan to lying along its flight, turning once on itself.
		var flat := Basis(dir.cross(Vector3.UP).normalized(), dir, Vector3.UP)
		var pose := Basis(Quaternion(Basis(flat.x, Vector3.UP, -dir)).slerp(Quaternion(flat), tipped)) \
				* Basis(Vector3.UP, TAU * minf(float(flight.age) * 3.0, 1.0))
		(flight.node as Node3D).global_position = middle
		for ghost in 3:
			var behind := middle - dir * ghost_gap * ghost * tipped
			if ghost > 0 and tipped < 0.5:
				break
			_flight_batch.add(Transform3D(pose.scaled_local(Vector3.ONE * length * (1.0 - 0.12 * ghost)), behind - pose.y * length * 0.5),
					Color(maxf(gone, 0.32 * ghost), 0.23 * i, 0.0, 0.0))
	_flight_batch.finish()
	if _flights.is_empty():
		_flight_batch.queue_free()
		_flight_batch = null


## The orbs of the elemental card: how full each is (0 to 1), whether they are joined and whether they rest.
func orbs(card: StringName, physical: float, magic: float, joined: bool, resting: bool) -> void:
	_orbs_card = card
	if _orbs.is_empty():
		for material: Material in [ORB_PHYSICAL, ORB_MAGIC]:
			_orbs.append(_piece(PassiveShapes.ball(), material.duplicate()))
		_halo = _piece(PassiveShapes.standing_ring(HALO_INNER), HALO.duplicate())
	_orb_state = {"physical": physical, "magic": magic, "joined": joined, "resting": resting}


## Takes everything card keeps round the commander away.
func clear(card: StringName) -> void:
	if _orbits.has(card):
		_orbits[card].batch.queue_free()
		_orbits.erase(card)
	if _rings.has(card):
		_rings[card].queue_free()
		_rings.erase(card)
	var own: Array[MeshInstance3D] = []
	if card == _fan_card and _fan != null:
		_fan.queue_free()
		_fan = null
		_fan_sizes = [0.0, 0.0, 0.0]
		_fan_places = [Vector3.INF, Vector3.INF, Vector3.INF]
	if card == _orbs_card and not _orbs.is_empty():
		own.append_array(_orbs)
		own.append(_halo)
		_orbs.clear()
		_join = 0.0
	for node in own:
		node.queue_free()


#region Ghost swords
## Sticks the index-th ghost sword in enemy: it drives in from outside.
func stick_sword(enemy: Node3D, index: int) -> void:
	if _sword_batch == null:
		_sword_batch = PassiveBatch.make(self, PassiveShapes.sword(), GHOST)
	_swords.append({"enemy": enemy, "local": _stuck_at(index), "world": enemy.global_transform * _stuck_at(index), "state": Sword.STUCK,
			"age": 0.0, "wait": 0.0, "seed": 0.31 * index})


## The swords of a sheaf lean out of the body, points in its middle, hilts up and out where they are seen.
func _stuck_at(index: int) -> Transform3D:
	var turn := TAU * index / 3.0 + 0.5
	var lean := Basis(Vector3(cos(turn), 0.0, -sin(turn)), -2.45)
	var middle := Vector3.UP * 0.95
	return Transform3D(lean.scaled_local(Vector3.ONE * sword_length), middle - lean.y * sword_length * 1.0)


## The swords pull out of enemy and stab in crosswise, one just behind the other, then break up.
func burst_swords(enemy: Node3D) -> void:
	_loosen(enemy, Sword.BURSTING)


## The swords break up with nothing done. enemy may have been freed already.
func drop_swords(enemy: Variant) -> void:
	if is_instance_valid(enemy):
		_loosen(enemy, Sword.FALLING)


func _loosen(enemy: Node3D, state: Sword) -> void:
	var nth := 0
	for sword in _swords:
		if int(sword.state) != Sword.STUCK or not is_instance_valid(sword.enemy) or sword.enemy != enemy:
			continue
		sword.state = state
		sword.age = 0.0
		sword.wait = 0.02 * nth
		nth += 1


func _draw_swords(delta: float) -> void:
	if _sword_batch == null:
		return
	_sword_batch.start(_time)
	for i in range(_swords.size() - 1, -1, -1):
		var sword := _swords[i]
		sword.age = float(sword.age) + delta
		var age := float(sword.age)
		# Untyped: the enemy may have been freed since; its swords then break up where they were.
		var enemy = sword.enemy
		if int(sword.state) == Sword.STUCK:
			if is_instance_valid(enemy) and enemy.is_inside_tree():
				sword.world = enemy.global_transform * (sword.local as Transform3D)
			else:
				sword.state = Sword.FALLING
				sword.age = 0.0
				age = 0.0
		var place: Transform3D = sword.world
		var way := place.basis.y.normalized()
		var gone := 0.0
		match int(sword.state):
			Sword.STUCK:
				var left := 1.0 - minf(age / STICK_TIME, 1.0)
				place.origin -= way * 0.9 * left * left
			Sword.BURSTING:
				var out := burst_time * 0.5
				var stab := burst_time * 0.25
				var pulled := clampf(age / out, 0.0, 1.0)
				var home := clampf((age - out - float(sword.wait)) / stab, 0.0, 1.0)
				place.origin += way * lerpf(-0.8 * (1.0 - pow(1.0 - pulled, 2.0)), 1.1, home * home)
				place.basis = place.basis.scaled_local(Vector3.ONE * (1.0 + 0.2 * pulled))
				gone = clampf((age - out - stab - float(sword.wait)) / BREAK_TIME, 0.0, 1.0)
			Sword.FALLING:
				gone = clampf(age / BREAK_TIME, 0.0, 1.0)
		if gone >= 1.0:
			_swords.remove_at(i)
			continue
		_sword_batch.add(place, Color(gone, sword.seed, 0.0, 0.0))
	_sword_batch.finish()
	if _swords.is_empty():
		_sword_batch.queue_free()
		_sword_batch = null
#endregion


func _process(delta: float) -> void:
	if caster == null or not is_instance_valid(caster):
		return
	_time += delta
	_draw_swords(delta)
	_draw_flights(delta)
	var at := caster.global_position
	for entry: Dictionary in _orbits.values():
		_turn(entry, at, delta)
	for ring: MeshInstance3D in _rings.values():
		ring.global_position = at + Vector3.UP * 0.06
		_tell_time(ring)
	var facing: Vector3 = caster.call(&"model_facing") if caster.has_method(&"model_facing") else -caster.global_basis.z
	facing.y = 0.0
	facing = facing.normalized() if not facing.is_zero_approx() else Vector3.FORWARD
	_place_fan(at, facing, delta)
	_place_orbs(at, facing, delta)


func _tell_time(node: MeshInstance3D) -> void:
	ShaderParams.set_param(node, &"game_time", _time)


## The next size of a piece on its way from now to size: it grows in and shrinks away.
func _grown(now: float, size: float, delta: float) -> float:
	return move_toward(now, size, delta * maxf(size, 0.6) / maxf(grow_time, 0.01))


## Where the i-th of the turning pieces of entry is, one metre big.
func _orbit_place(entry: Dictionary, i: int, at: Vector3) -> Transform3D:
	var turn := _time * orbit_speed + TAU * i / (entry.sizes as Array).size()
	var out := Vector3(cos(turn), 0.0, sin(turn))
	var ahead := Vector3(-sin(turn), 0.0, cos(turn))
	var beat := _time * 2.4 + i * 2.1
	# A shard stands and leans into its flight, turning on itself; a soul looks where it flies.
	var pose := Basis(out, -0.35) * Basis(Vector3.UP, _time * 1.3 + i) if int(entry.shape) == Shape.SHARD \
			else Basis.looking_at((ahead + Vector3.UP * 0.15 * cos(beat)).normalized())
	return Transform3D(pose, at + out * orbit_radius + Vector3.UP * (orbit_height + 0.12 * sin(beat)))


func _turn(entry: Dictionary, at: Vector3, delta: float) -> void:
	var batch: PassiveBatch = entry.batch
	var sizes: Array[float] = entry.sizes
	var full := shard_size if int(entry.shape) == Shape.SHARD else soul_size
	batch.start(_time)
	for i in sizes.size():
		sizes[i] = _grown(sizes[i], full if i < int(entry.lit) else 0.0, delta)
		if sizes[i] <= 0.01:
			continue
		var place := _orbit_place(entry, i, at)
		batch.add(Transform3D(place.basis.scaled_local(Vector3.ONE * sizes[i]), place.origin), Color(0.0, 0.37 * i, 0.0, 0.0))
	batch.finish()


func _place_fan(at: Vector3, facing: Vector3, delta: float) -> void:
	if _fan == null:
		return
	_fan.start(_time)
	for i in _fan_sizes.size():
		_fan_sizes[i] = _grown(_fan_sizes[i], fan_lengths[i] if _fan_lit[i] else 0.0, delta)
		if _fan_sizes[i] <= 0.01:
			continue
		# The big one stands in the middle, the others to its sides.
		var side: float = [-1.0, 1.0, 0.0][i]
		var spread := Basis(facing, deg_to_rad(fan_step_deg) * side + 0.04 * sin(_time * 1.8 + i * 1.3))
		var hilt := at - facing * (fan_back + 0.06 * i) + spread.y * 0.25 + Vector3.UP * (fan_height + 0.05 * sin(_time * 2.2 + i * 1.7))
		_fan_places[i] = hilt + spread.y * _fan_sizes[i] * 0.5
		_fan.add(Transform3D((spread * Basis.looking_at(facing)).scaled_local(Vector3.ONE * _fan_sizes[i]), hilt),
				Color(0.0, 0.29 * i, 0.0, 0.0))
	_fan.finish()


func _place_orbs(at: Vector3, facing: Vector3, delta: float) -> void:
	if _orbs.is_empty():
		return
	_join = move_toward(_join, 1.0 if _orb_state.joined else 0.0, delta * 5.0)
	var behind := at - facing * 0.5 + Vector3.UP * 1.45
	var dim := 0.55 if _orb_state.resting else 1.0
	for i in 2:
		# Joining, they race round ever closer until they are the halo.
		var turn := _time * orbit_speed + PI * i + _join * _join * TAU
		var out := Vector3(cos(turn), 0.0, sin(turn)) * orbit_radius * (1.0 - 0.6 * _join) + Vector3.UP * orbit_height
		var wanted: float = _orb_state.physical if i == 0 else _orb_state.magic
		_filled[i] = move_toward(_filled[i], 1.0 if _orb_state.joined else wanted, delta * 4.0)
		var size: float = orb_size * (0.8 + 0.35 * _filled[i]) * (1.0 - _join) * dim
		_orbs[i].global_transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * maxf(size, 0.001)), (at + out).lerp(behind, _join * _join))
		_orbs[i].visible = _join < 0.98
		ShaderParams.set_param(_orbs[i], &"filled", _filled[i])
		_tell_time(_orbs[i])
	# It swings open a little past its size and settles.
	var open := _join * (1.0 + 0.25 * sin(_join * PI))
	_halo.global_transform = Transform3D(Basis.looking_at(facing).scaled_local(Vector3.ONE * maxf(halo_radius * open, 0.001)), behind)
	_halo.visible = _join > 0.01
	ShaderParams.set_param(_halo, &"show", _join)
	_tell_time(_halo)
