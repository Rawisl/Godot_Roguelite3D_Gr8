class_name DemonStrike
extends RefCounted
## One demon's or boss's area hit, with its damage taken down while it lives, so a meteor already falling
## lands the same after its caster died. Hurts the commander and the units that fight for it, the towers whose pedestal it touches and
## the round Fortress; never other demons. That of a demon which fights for the commander hurts the wild units and
## nothing else.

## How far a push carries a wild unit, over the metres it carries the commander, and the size of one without data.
const FOE_PUSH := 0.5
const FOE_RADIUS := 0.5

var amount: int
var damage_type: Enums.DamageType
var structure_factor: float
var fortress_factor: float
var is_dot := false
## It flew or fell to where it hits (DamageInfo.is_ranged).
var is_ranged := false
## Metres it pushes the commander away.
var push := 0.0
## Bodies it leaves alone: a blow that lasts adds those it has hit already.
var spared: Array[Node3D] = []
## Meant for the commander alone: towers and the barrier are left out of it.
var is_duel := false
var _source: WeakRef
var _unit_id: StringName
## True for the blow of a demon on the commander's side.
var for_ally := false


func _init(unit: Enemy, p_amount: int) -> void:
	amount = p_amount
	damage_type = unit.data.damage_type
	_source = weakref(unit)
	_unit_id = unit.data.id
	for_ally = BattleSide.is_ally(unit)
	structure_factor = StructureDamage.factor_for_wave(unit.spawn_wave, unit.get_tree()) * StructureDamage.unit_factor(unit)
	fortress_factor = structure_factor * StructureDamage.fortress_factor(unit)


## Hits everything within radius of centre once. Returns what it hit.
func land(tree: SceneTree, centre: Vector3, radius: float) -> Array[Node3D]:
	return land_in(tree, DemonArea.circle(centre, radius))


## The same for ground of any shape.
func land_in(tree: SceneTree, area: DemonArea) -> Array[Node3D]:
	if for_ally:
		return _land_for_hero(tree, area)
	var hits: Array[Node3D] = []
	if CoopMode.is_client():
		return hits
	for hero in BattleSide.foes(tree, false):
		if not spared.has(hero) and area.touches(hero.global_position, Enemy.HERO_HIT_RADIUS):
			hero.call(&"take_damage", _hit(1.0, _source.get_ref(), hero.global_position - area.origin, push))
			hits.append(hero)
	if is_duel:
		return hits
	for node in tree.get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower != null and not spared.has(tower) and tower.health.hp > 0 and area.touches(tower.global_position, DemonEnemy.FOOTING):
			tower.take_damage(_hit(structure_factor))
			hits.append(tower)
	var fortress := tree.get_first_node_in_group(&"fortress") as Fortress
	if fortress != null and not spared.has(fortress) and area.touches(fortress.global_position, Enemy._ring_radius(fortress)):
		fortress.take_damage(_hit(fortress_factor, null, fortress.global_position - area.origin))
		hits.append(fortress)
	return hits


func _land_for_hero(tree: SceneTree, area: DemonArea) -> Array[Node3D]:
	var hits: Array[Node3D] = []
	for foe in BattleSide.foes(tree, true):
		var unit := foe as Enemy
		if spared.has(unit) or not area.touches(unit.global_position, unit.data.agent_radius if unit.data != null else FOE_RADIUS):
			continue
		var way := unit.global_position - area.origin
		unit.take_damage(_hit(1.0, _source.get_ref(), way))
		if push > 0.0 and not unit.is_dead:
			unit.apply_displacement(way, push * FOE_PUSH)
		hits.append(unit)
	return hits


## A structure's hit carries no source: its factor is already in the amount.
func _hit(factor: float, source: Variant = null, way: Vector3 = Vector3.ZERO, shove: float = 0.0) -> DamageInfo:
	way.y = 0.0
	var info := DamageInfo.new(maxi(1, roundi(amount * factor)), damage_type, source, shove, way.normalized())
	info.is_area = true
	info.is_dot = is_dot
	info.is_ranged = is_ranged
	return info.caused_by(_unit_id)
