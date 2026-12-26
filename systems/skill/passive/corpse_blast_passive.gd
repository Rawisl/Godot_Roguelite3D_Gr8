class_name CorpseBlastPassive
extends PassiveEffect
## Corpse Blast: an enemy the commander kills with a sword or skill hit blows up `chance` of the time. Its body
## first draws its energy in for GATHER_TIME seconds, then every enemy within `radius` of where it fell takes
## `hp_share` of its max HP, at most `cap_damage` percent of a sword hit. Kills by the blast itself never blow
## up. While the card is held the blade keeps a dark red glow with small sparks running up it, and each swing
## leaves a dark red trail.

## Seconds the body gathers its energy before it blows.
const GATHER_TIME := 0.35
## The swing's dark red trail stays this long after the blade lands.
const BLADE_AFTER := 0.15
## The faint dark red glow kept on the blade, and its place among the cards' lasting glows.
const AURA_STRENGTH := 0.35
const AURA_PRIORITY := 15

var rng := RandomNumberGenerator.new()
## Bodies gathering their energy: {at, max_hp, dir, left}.
var _gathering: Array[Dictionary] = []


func _ready() -> void:
	rng.randomize()


func on_level_changed() -> void:
	var look := fx()
	if look != null:
		look.set_aura_source(data.id, look.corpse_color, AURA_STRENGTH, AURA_PRIORITY, 0.0, true, look.corpse_hot_color)


func on_swing_started(swing: Dictionary) -> void:
	var look := fx()
	if look != null:
		look.request_swing(look.corpse_color, 0.6, 15, 0.0, float(swing.get("strike_in", 0.0)) + BLADE_AFTER)


func on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if not is_instance_valid(target) or target.get("is_dead") != true:
		return
	if rng.randf() >= value(&"chance"):
		return
	var health := target.get("health") as HealthComponent
	var max_hp := float(health.max_hp) if health != null else 0.0
	_gathering.append({"at": target.global_position, "max_hp": max_hp, "dir": info.hit_direction, "left": GATHER_TIME})
	var look := fx()
	if look != null:
		look.corpse_gather(target.global_position, GATHER_TIME)


func on_commander_died() -> void:
	_gathering.clear()


func on_removed() -> void:
	_gathering.clear()
	var look := fx()
	if look != null:
		look.clear_aura_source(data.id)


func _physics_process(delta: float) -> void:
	for i in range(_gathering.size() - 1, -1, -1):
		_gathering[i].left = float(_gathering[i].left) - delta
		if float(_gathering[i].left) <= 0.0:
			var body: Dictionary = _gathering[i]
			_gathering.remove_at(i)
			detonate(body.at, float(body.max_hp), body.dir)


## Blows target up where it stands now. Returns the enemies hit.
func explode(target: Node3D, direction: Vector3) -> Array[Node3D]:
	var health := target.get("health") as HealthComponent
	return detonate(target.global_position, float(health.max_hp) if health != null else 0.0, direction)


## The blast of a body of max_hp at centre. Returns the enemies hit.
func detonate(centre: Vector3, max_hp: float, direction: Vector3) -> Array[Node3D]:
	var who := caster()
	if who == null:
		return []
	var cap := sword_hit_info(value(&"cap_damage"), direction)
	var amount := minf(max_hp * value(&"hp_share"), cap.raw * cap.dealt_mult)
	if amount <= 0.0:
		return []
	var info := flat_hit_info(amount, cap.damage_type, direction)
	info.is_area = true
	var radius := value(&"radius")
	var hit := hit_circle(centre, radius, info)
	var look := fx()
	if look != null:
		look.corpse_blast(centre, radius, hit)
	EventBus.sfx_requested.emit(&"enemy_explode", centre, -1)
	return hit
