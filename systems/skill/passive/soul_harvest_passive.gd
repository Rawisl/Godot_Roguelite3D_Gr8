class_name SoulHarvestPassive
extends PassiveEffect
## Soul Harvest: a kill of the commander drops a soul ball `chance` of the time (at most `max_orbs` at once),
## which lasts `orb_life` game seconds. Walking within `pickup_radius` takes it: every active skill with more than
## `min_cooldown` seconds of cooldown left gets `cooldown_cut` seconds off, never going below `min_cooldown`.
## Looks: the ball is a bright core in a thin halo that flies in on a curve with a short trail; taking it flashes
## at the chest, runs light down to the hand and flashes the cut skill slots on the HUD.

const CORE_MATERIAL := preload("res://art/materials/passive_soul_core.tres")
const HALO_MATERIAL := preload("res://art/materials/passive_soul.tres")
const ORB_SIZE := 0.1

var rng := RandomNumberGenerator.new()
## The balls on the field. Untyped: a ball taken or faded is freed while it may still be listed here.
var _orbs: Array = []


func _ready() -> void:
	rng.randomize()


func on_enemy_killed(world_pos: Vector3) -> void:
	_prune()
	if _orbs.size() >= int(value(&"max_orbs")) or rng.randf() >= value(&"chance"):
		return
	drop(world_pos)


## Drops one ball at point. Null when the commander is gone.
func drop(point: Vector3) -> SoulOrb:
	var mesh := SphereMesh.new()
	mesh.radius = ORB_SIZE
	mesh.height = ORB_SIZE * 2.0
	var orb := SoulOrb.drop(caster(), point, mesh, CORE_MATERIAL, HALO_MATERIAL)
	if orb == null:
		return null
	orb.life = value(&"orb_life")
	orb.pickup_radius = value(&"pickup_radius")
	var look := fx()
	if look != null:
		orb.trail = look.soul_trail
	orb.collected.connect(_on_collected)
	_orbs.append(orb)
	return orb


func orb_count() -> int:
	_prune()
	return _orbs.size()


## Drops the balls that were taken or faded from the list.
func _prune() -> void:
	var live: Array = []
	for orb in _orbs:
		if is_instance_valid(orb) and not orb.is_queued_for_deletion():
			live.append(orb)
	_orbs = live


func on_removed() -> void:
	for orb in _orbs:
		if is_instance_valid(orb):
			orb.queue_free()
	_orbs.clear()


func _on_collected() -> void:
	var who := caster()
	if who == null:
		return
	var skills := who.get("skill_runner") as SkillRunner
	if skills != null:
		skills.cut_cooldowns(value(&"cooldown_cut"), value(&"min_cooldown"))
	var look := fx()
	if look != null:
		look.soul_taken()
	EventBus.sfx_requested.emit(&"kill_gold", who.global_position, -1)
