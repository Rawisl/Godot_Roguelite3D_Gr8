class_name CorpseBlastPassive
extends PassiveEffect
## Cleansing Fire, the answer to units that harm in death: every enemy the commander kills with a sword or skill hit
## burns away. Its body draws in for GATHER_TIME seconds, then every enemy within `radius` takes `hp_share` of its max
## HP, at most `cap_damage` percent of a sword hit. One that does something as it dies (rises again, splits, blows up)
## does not do it, and its blast is `trick_mult` times as strong. Kills by the blast never blow up themselves, but are
## cleansed too.
## Looks: blue fox fire on the blade; the body shrinks to a flame that opens like a flower.

const GATHER_TIME := 0.3
const BLADE_AFTER := 0.15
const AURA_STRENGTH := 1.1
const AURA_PRIORITY := 15

## Bodies gathering their energy: {at, amount_hp, mult, dir, left}.
var _gathering: Array[Dictionary] = []


func cleanses() -> bool:
	return true


func on_level_changed() -> void:
	var look := fx()
	if look != null:
		look.set_aura_source(data.id, look.corpse_color, AURA_STRENGTH, AURA_PRIORITY, 0.25, true, look.corpse_hot_color)


func on_swing_started(swing: Dictionary) -> void:
	var look := fx()
	if look != null:
		look.request_swing(look.corpse_color, 0.8, 15, 0.0, float(swing.get("strike_in", 0.0)) + BLADE_AFTER)


func on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if not is_instance_valid(target) or target.get("is_dead") != true:
		return
	var health := target.get("health") as HealthComponent
	var tricky := target.has_method(&"has_death_trick") and bool(target.call(&"has_death_trick"))
	gather(target.global_position, float(health.max_hp) if health != null else 0.0, value(&"trick_mult") if tricky else 1.0)
	_gathering[-1].dir = info.hit_direction
	if tricky:
		counter_foe(target)


## A body of max_hp at point draws its energy in; its blast follows, mult times as strong.
func gather(at: Vector3, max_hp: float, mult: float) -> void:
	tell(&"gather", [at, max_hp, mult])
	_gathering.append({"at": at, "max_hp": max_hp, "mult": mult, "dir": Vector3.ZERO, "left": GATHER_TIME})
	var look := fx()
	if look != null:
		look.corpse_gather(at, GATHER_TIME)


func on_commander_died() -> void:
	_gathering.clear()


func on_removed() -> void:
	super()
	_gathering.clear()


func _physics_process(delta: float) -> void:
	for i in range(_gathering.size() - 1, -1, -1):
		_gathering[i].left = float(_gathering[i].left) - delta
		if float(_gathering[i].left) <= 0.0:
			var body: Dictionary = _gathering[i]
			_gathering.remove_at(i)
			detonate(body.at, float(body.max_hp), body.dir, float(body.mult))


## The blast of a body of max_hp at centre, mult times as strong. Returns the enemies hit.
func detonate(centre: Vector3, max_hp: float, direction: Vector3, mult := 1.0) -> Array[Node3D]:
	if caster() == null:
		return []
	var cap := sword_hit_info(value(&"cap_damage"), direction)
	var amount := minf(max_hp * value(&"hp_share"), cap.raw * cap.dealt_mult) * mult
	if amount <= 0.0:
		return []
	var info := flat_hit_info(amount, cap.damage_type, direction)
	info.is_area = true
	var radius := value(&"radius")
	var hit := hit_circle(centre, radius, info)
	var look := fx()
	if look != null:
		look.corpse_blast(centre, radius, hit)
	sound(&"fire_burst", centre)
	return hit
