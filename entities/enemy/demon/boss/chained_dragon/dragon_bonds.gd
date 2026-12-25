class_name DragonBonds
extends Node3D
## Black chains from the Chained Dragon to demons near it: each takes less damage while its chain holds. A stagger, a
## stun or a freeze shakes the chain off, and so does getting too far from the dragon.
## The share it is spared goes in as a wound below zero, which the damage formula reads before the hit lands. A real
## wound (an arrow of a tower) takes its place while it bleeds, so that one gets through the chain.

const LINKS := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_links.tscn")
const MARK := preload("res://entities/enemy/demon/boss/chained_dragon/dragon_mark.gd")
const RING := preload("res://art/materials/chained_dragon_bond_ring.tres")
const RING_SIZE := 0.95
## Renewed every tick; the moment the chain is gone it runs out by itself.
const HOLD := 0.3
const CHEST := Vector3(0.0, 1.0, 0.0)

var _dragon: ChainedDragon
var _left := 0.0
var _clock := 0.0
## [Enemy, DragonLinks, the ring under it]
var _bonds: Array[Array] = []


func setup(p_dragon: ChainedDragon, kin: Array[Enemy]) -> void:
	_dragon = p_dragon
	_left = _dragon.own().bond_seconds
	for unit: Variant in kin:
		if not is_instance_valid(unit) or not may_hold(_dragon, unit as Enemy):
			continue
		var links := LINKS.instantiate() as DragonLinks
		links.material_override = _dragon.own().bond_material
		add_child(links)
		_dragon.hide_with_me(links)
		_bonds.append([unit, links, null])


## Whoever is chained stands in a dark ring.
func _ready() -> void:
	for bond in _bonds:
		var ring := MARK.new()
		add_child(ring)
		ring.follows = bond[0]
		ring.throbs = true
		ring.lay(RING, RING_SIZE, _left)
		bond[2] = ring


## An ordinary demon on its feet and in reach: no boss, no altar, nothing a boss put down.
static func may_hold(dragon: ChainedDragon, unit: Enemy) -> bool:
	if unit.is_dead or unit.spawn_grace or unit.is_boss() or unit is DemonProp or unit.is_in_group(DemonRules.LIVING_ALTAR):
		return false
	if unit.current_state == Enums.EnemyState.STAGGER or unit.frozen_timer > 0.0:
		return false
	return dragon._flat_distance_to(unit) <= dragon.own().bond_reach


## The demons still chained.
func held() -> Array[Enemy]:
	var kin: Array[Enemy] = []
	for bond in _bonds:
		if is_instance_valid(bond[0]):
			kin.append(bond[0])
	return kin


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if not is_instance_valid(_dragon):
		queue_free()
		return
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_clock += delta
	for bond in _bonds.duplicate():
		var unit: Variant = bond[0]
		if not is_instance_valid(unit) or not may_hold(_dragon, unit as Enemy):
			_let_go(bond)
			continue
		_spare(unit as Enemy)
		(bond[1] as DragonLinks).bind(_dragon.spot("ChainL"), (unit as Enemy).global_position + CHEST, _clock)
	if _left <= 0.0 or _bonds.is_empty():
		queue_free()


func _spare(unit: Enemy) -> void:
	if unit.wound_timer > 0.0 and unit.wound_pct > 0.0:
		return
	unit.wound_pct = -_dragon.own().bond_share
	unit.wound_timer = HOLD


func _let_go(bond: Array) -> void:
	_bonds.erase(bond)
	var links := bond[1] as DragonLinks
	_dragon.fling_links(links.pieces(14), Vector3.UP * 2.5, 4.5, _dragon.own().bond_material, 1.0, 2)
	_dragon.sound(&"chain_break", 1.25)
	links.queue_free()
	if is_instance_valid(bond[2]):
		(bond[2] as MARK).crack()
	_stop_sparing(bond[0])


func _stop_sparing(unit: Variant) -> void:
	if not is_instance_valid(unit) or (unit as Enemy).wound_pct >= 0.0:
		return
	(unit as Enemy).wound_pct = 0.0
	(unit as Enemy).wound_timer = 0.0


func _exit_tree() -> void:
	for bond in _bonds:
		_stop_sparing(bond[0])
