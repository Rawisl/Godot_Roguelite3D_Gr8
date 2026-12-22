class_name CorpseBlastPassive
extends PassiveEffect
## Corpse Blast: an enemy the commander kills with a sword or skill hit blows up `chance` of the time. Every
## enemy within `radius` of it takes `hp_share` of the dead enemy's max HP, at most `cap_damage` percent of a
## sword hit. Kills by the blast itself never blow up.

const MATERIAL := preload("res://art/materials/passive_corpse.tres")

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()


func on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if not is_instance_valid(target) or target.get("is_dead") != true:
		return
	if rng.randf() >= value(&"chance"):
		return
	explode(target, info.hit_direction)


## Blows target up where it stands. Returns the enemies hit.
func explode(target: Node3D, direction: Vector3) -> Array[Node3D]:
	var who := caster()
	if who == null:
		return []
	var health := target.get("health") as HealthComponent
	var max_hp := float(health.max_hp) if health != null else 0.0
	var cap := sword_hit_info(value(&"cap_damage"), direction)
	var amount := minf(max_hp * value(&"hp_share"), cap.raw * cap.dealt_mult)
	if amount <= 0.0:
		return []
	var info := flat_hit_info(amount, cap.damage_type, direction)
	info.is_area = true
	var centre := target.global_position
	var radius := value(&"radius")
	var hit := hit_circle(centre, radius, info)
	PassiveFx.flash(who, centre + Vector3.UP * 0.8, radius * 0.6, MATERIAL)
	PassiveFx.ring(who, centre, radius, MATERIAL)
	EventBus.sfx_requested.emit(&"enemy_explode", centre, -1)
	return hit
