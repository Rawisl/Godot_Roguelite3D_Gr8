class_name PassiveProps
extends Node3D
## The things a passive card keeps in the world, so one look tells which card is held and how far it is: pieces that
## turn round the commander (ice shards, souls), swords fanned behind it, two orbs that join into a halo, a thin ring on
## the floor at a card's reach, and ghost swords stuck in enemies. PassiveCardFx makes one. Time is game time.

enum Shape { SHARD, SOUL }

const ICE := preload("res://art/materials/passive_ice_shard.tres")
const SOUL := preload("res://art/materials/passive_soul_body.tres")
const MAGIC := preload("res://art/materials/passive_magic_sword.tres")
const GHOST := preload("res://art/materials/passive_spirit_sword.tres")
const ORB_PHYSICAL := preload("res://art/materials/passive_orb_physical.tres")
const ORB_MAGIC := preload("res://art/materials/passive_orb_magic.tres")
const HALO := preload("res://art/materials/passive_halo.tres")
## The rings on the floor by card.
const RINGS: Dictionary[StringName, ShaderMaterial] = {
	&"frost_edge": preload("res://art/materials/passive_frost_ring.tres"),
	&"soul_harvest": preload("res://art/materials/passive_soul_ring.tres"),
}
## Inner edge of a reach ring as a share of its radius: only a band is drawn, never the whole disc.
const RING_INNER := 0.78
const HALO_INNER := 0.5

@export var orbit_radius := 1.0
@export var orbit_height := 1.2
@export var orbit_speed := 1.6
@export var shard_size := 0.85
@export var soul_size := 1.0
## The fan of swords: metres behind the back, height, degrees between two, and how long the small, middle and big are.
@export var fan_back := 0.5
@export var fan_height := 1.25
@export var fan_step_deg := 36.0
@export var fan_lengths: Array[float] = [0.9, 1.2, 1.7]
@export var orb_size := 0.24
@export var halo_radius := 0.95
@export var sword_length := 1.35
## Seconds a piece takes to grow in, and the ghost swords to pull out and stab.
@export var grow_time := 0.22
@export var burst_time := 0.24

var caster: Node3D
var _time := 0.0
## Turning pieces by card: {nodes, lit, shape}.
var _orbits: Dictionary[StringName, Dictionary] = {}
var _rings: Dictionary[StringName, MeshInstance3D] = {}
var _fan: Array[MeshInstance3D] = []
var _fan_lit: Array[bool] = [false, false, false]
var _orbs: Array[MeshInstance3D] = []
var _halo: MeshInstance3D
var _orb_state := {"physical": 0.0, "magic": 0.0, "joined": false, "resting": false}
## What the orbs show, running after _orb_state.
var _filled := [0.0, 0.0]
var _join := 0.0
## Ghost swords per enemy (instance id): Array of MeshInstance3D, children of the enemy.
var _swords: Dictionary[int, Array] = {}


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
		var nodes: Array[MeshInstance3D] = []
		for i in count:
			var node := _piece(PassiveShapes.shard() if shape == Shape.SHARD else PassiveShapes.soul(), ICE if shape == Shape.SHARD else SOUL)
			ShaderParams.set_param(node, &"seed", 0.37 * i)
			node.scale = Vector3.ONE * 0.001
			nodes.append(node)
		entry = {"nodes": nodes, "shape": shape}
		_orbits[card] = entry
	entry.lit = lit


## Where the i-th piece of card is now; the middle of the commander without one.
func piece_at(card: StringName, i: int) -> Vector3:
	var nodes: Array = _orbits.get(card, {}).get("nodes", [])
	if i >= 0 and i < nodes.size():
		return (nodes[i] as Node3D).global_position
	return caster.global_position + Vector3.UP * orbit_height


## A thin ring on the floor radius metres round the commander.
func floor_ring(card: StringName, radius: float) -> void:
	if not _rings.has(card):
		_rings[card] = _piece(PassiveShapes.ring(RING_INNER), RINGS[card].duplicate())
	_rings[card].scale = Vector3(radius, 1.0, radius)


## The three magic swords behind the commander: small, middle, big; there says which it has.
func fan(there: Array[bool]) -> void:
	if _fan.is_empty():
		for i in there.size():
			var node := _piece(PassiveShapes.sword(), MAGIC)
			ShaderParams.set_param(node, &"seed", 0.29 * i)
			node.scale = Vector3.ONE * 0.001
			_fan.append(node)
	_fan_lit = there.duplicate()


## The orbs of the elemental card: how full each is (0 to 1), whether they are joined and whether they rest.
func orbs(physical: float, magic: float, joined: bool, resting: bool) -> void:
	if _orbs.is_empty():
		for material: Material in [ORB_PHYSICAL, ORB_MAGIC]:
			_orbs.append(_piece(PassiveShapes.ball(), material.duplicate()))
		_halo = _piece(PassiveShapes.standing_ring(HALO_INNER), HALO.duplicate())
	_orb_state = {"physical": physical, "magic": magic, "joined": joined, "resting": resting}


## Takes everything card keeps round the commander away.
func clear(card: StringName) -> void:
	if _orbits.has(card):
		for node: MeshInstance3D in _orbits[card].nodes:
			node.queue_free()
		_orbits.erase(card)
	if _rings.has(card):
		_rings[card].queue_free()
		_rings.erase(card)
	var own: Array[MeshInstance3D] = []
	if card == &"spell_echo":
		own.append_array(_fan)
		_fan.clear()
	elif card == &"elemental_resonance" and not _orbs.is_empty():
		own.append_array(_orbs)
		own.append(_halo)
		_orbs.clear()
		_join = 0.0
	for node in own:
		node.queue_free()


#region Ghost swords
## Sticks the index-th ghost sword in enemy: it drives in from outside.
func stick_sword(enemy: Node3D, index: int) -> void:
	var node := _piece(PassiveShapes.sword(), GHOST, enemy)
	ShaderParams.set_param(node, &"seed", 0.31 * index)
	node.transform = _stuck_at(index)
	var rest := node.position
	node.position -= node.basis.y.normalized() * 0.9
	node.create_tween().tween_property(node, ^"position", rest, 0.07).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var held: Array = _swords.get_or_add(enemy.get_instance_id(), [])
	held.append(node)


## The swords of a sheaf lean out of the body, points in its middle, hilts up and out where they are seen.
func _stuck_at(index: int) -> Transform3D:
	var turn := TAU * index / 3.0 + 0.5
	var lean := Basis(Vector3(cos(turn), 0.0, -sin(turn)), -2.45)
	var middle := Vector3.UP * 0.95
	return Transform3D(lean.scaled_local(Vector3.ONE * sword_length), middle - lean.y * sword_length * 1.0)


## The swords pull out of enemy, turn once and stab in crosswise, one just behind the other, then break up.
func burst_swords(enemy: Node3D) -> void:
	var index := 0
	for node in _taken(enemy):
		node.reparent(self)
		var from := node.global_transform
		var way := from.basis.y.normalized()
		var dissolve := func(share: float) -> void: ShaderParams.set_param(node, &"dissolve", share)
		var tween := node.create_tween()
		tween.tween_property(node, ^"global_position", from.origin - way * 0.8, burst_time * 0.5) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(node, ^"scale", node.scale * 1.2, burst_time * 0.5)
		tween.tween_interval(0.02 * index)
		tween.tween_property(node, ^"global_position", from.origin + way * 1.1, burst_time * 0.25) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_method(dissolve, 0.0, 1.0, 0.28)
		tween.tween_callback(node.queue_free)
		index += 1


## The swords break up with nothing done. enemy may have been freed already.
func drop_swords(enemy: Variant) -> void:
	if not is_instance_valid(enemy):
		return
	for node in _taken(enemy):
		var dissolve := func(share: float) -> void: ShaderParams.set_param(node, &"dissolve", share)
		var tween := node.create_tween()
		tween.tween_method(dissolve, 0.0, 1.0, 0.35)
		tween.tween_callback(node.queue_free)


func _taken(enemy: Node3D) -> Array[MeshInstance3D]:
	var live: Array[MeshInstance3D] = []
	for node in _swords.get(enemy.get_instance_id(), []):
		if is_instance_valid(node):
			live.append(node)
	_swords.erase(enemy.get_instance_id())
	return live
#endregion


func _process(delta: float) -> void:
	if caster == null or not is_instance_valid(caster):
		return
	_time += delta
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


## The next size of a piece on its way to size: it springs in and shrinks away.
func _grown(node: Node3D, size: float, delta: float) -> float:
	return move_toward(node.scale.y, maxf(size, 0.001), delta * maxf(size, 0.6) / maxf(grow_time, 0.01))


func _turn(entry: Dictionary, at: Vector3, delta: float) -> void:
	var nodes: Array[MeshInstance3D] = entry.nodes
	var shards := int(entry.shape) == Shape.SHARD
	for i in nodes.size():
		var turn := _time * orbit_speed + TAU * i / nodes.size()
		var size := _grown(nodes[i], (shard_size if shards else soul_size) if i < int(entry.lit) else 0.0, delta)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var ahead := Vector3(-sin(turn), 0.0, cos(turn))
		var bob := 0.12 * sin(_time * 2.4 + i * 2.1)
		# A shard stands and leans into its flight, turning on itself; a soul looks where it flies.
		var pose := Basis(out, -0.35) * Basis(Vector3.UP, _time * 1.3 + i) if shards \
				else Basis.looking_at((ahead + Vector3.UP * 0.15 * cos(_time * 2.4 + i * 2.1)).normalized())
		nodes[i].global_transform = Transform3D(pose.scaled_local(Vector3.ONE * size), at + out * orbit_radius + Vector3.UP * (orbit_height + bob))
		nodes[i].visible = size > 0.01
		_tell_time(nodes[i])


func _place_fan(at: Vector3, facing: Vector3, delta: float) -> void:
	for i in _fan.size():
		var size := _grown(_fan[i], fan_lengths[i] if _fan_lit[i] else 0.0, delta)
		# The big one stands in the middle, the others to its sides.
		var side: float = [-1.0, 1.0, 0.0][i]
		var spread := Basis(facing, deg_to_rad(fan_step_deg) * side + 0.04 * sin(_time * 1.8 + i * 1.3))
		_fan[i].global_transform = Transform3D((spread * Basis.looking_at(facing)).scaled_local(Vector3.ONE * size),
				at - facing * (fan_back + 0.06 * i) + spread.y * 0.25 + Vector3.UP * (fan_height + 0.05 * sin(_time * 2.2 + i * 1.7)))
		_fan[i].visible = size > 0.01
		_tell_time(_fan[i])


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
