class_name SoulHarvestPassive
extends PassiveEffect
## Soul Harvest: a kill of the commander drops a soul ball `chance` of the time (at most `max_orbs` at once),
## which lasts `orb_life` game seconds. Walking within `pickup_radius` takes it: every active skill with more than
## `min_cooldown` seconds of cooldown left gets `cooldown_cut` seconds off, never going below `min_cooldown`.

const MATERIAL := preload("res://art/materials/passive_soul.tres")
const ORB_SIZE := 0.22
const FLASH_RADIUS := 0.8

var rng := RandomNumberGenerator.new()
var _orbs: Array[SoulOrb] = []


func _ready() -> void:
	rng.randomize()


func on_enemy_killed(world_pos: Vector3) -> void:
	_orbs.assign(_orbs.filter(func(orb: SoulOrb) -> bool: return is_instance_valid(orb) and not orb.is_queued_for_deletion()))
	if _orbs.size() >= int(value(&"max_orbs")) or rng.randf() >= value(&"chance"):
		return
	drop(world_pos)


## Drops one ball at point. Null when the commander is gone.
func drop(point: Vector3) -> SoulOrb:
	var mesh := SphereMesh.new()
	mesh.radius = ORB_SIZE
	mesh.height = ORB_SIZE * 2.0
	var orb := SoulOrb.drop(caster(), point, mesh, MATERIAL)
	if orb == null:
		return null
	orb.life = value(&"orb_life")
	orb.pickup_radius = value(&"pickup_radius")
	orb.collected.connect(_on_collected)
	_orbs.append(orb)
	return orb


func orb_count() -> int:
	return _orbs.filter(func(orb: SoulOrb) -> bool: return is_instance_valid(orb) and not orb.is_queued_for_deletion()).size()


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
	PassiveFx.flash(who, who.global_position + Vector3.UP * 1.0, FLASH_RADIUS, MATERIAL)
	EventBus.sfx_requested.emit(&"kill_gold", who.global_position, -1)
