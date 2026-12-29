class_name DemonProp
extends DemonEnemy
## Something a boss sets down that can be hit: an egg, a planted sword, a chain, a false double. It stands where it
## is, shows in the dark, pays nothing and no wave waits for it. Either it has HP like a unit, or it breaks after a
## number of hits whatever they deal.

## Broken by the commander or a tower.
signal broken
## Its time ran out.
signal expired

## Hits it takes to break; 0 goes by its HP.
@export var hits_to_break: int = 0
## Game seconds it stays; 0 for as long as its boss.
@export var life: float = 0.0

var age := 0.0


func _enter_tree() -> void:
	add_to_group(DarkVeil.SHOWN_GROUP)


func _ready() -> void:
	super()
	spawn_grace = false
	is_in_spawn_zone = false
	if hits_to_break > 0:
		health.max_hp = hits_to_break
		health.hp = hits_to_break


## Stands where it was put: no states, no falling, no walking.
func _physics_process(delta: float) -> void:
	if is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	_tick_status(delta)
	if is_dead:
		return
	age += delta
	if life > 0.0 and age >= life:
		expired.emit()
		cull(&"EXPIRED")
		return
	_tick_prop(delta)


## What it does while it stands. Override.
func _tick_prop(_delta: float) -> void:
	pass


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if hits_to_break <= 0:
		return super(damage_input, p_damage_type)
	var info := damage_input as DamageInfo
	if info != null and info.is_dot:
		return 0
	var one := DamageInfo.new(1, p_damage_type, info.source if info != null else null)
	one.is_true = true
	one.hit_by_commander = info != null and info.is_from_commander()
	# The co-op server judges the hit by what it is: a skill reaches farther than a sword.
	if net_link != null and info != null:
		CoopProtocol.set_flags(one, CoopProtocol.flags_of(info))
		one.hit_direction = info.hit_direction
	return super(one)


func _on_died() -> void:
	var stood := not is_dead
	super()
	if stood and is_dead:
		broken.emit()


func leaves_spot() -> bool:
	return false


func can_change_sides() -> bool:
	return false


func _ignores_knockback() -> bool:
	return true


func apply_stun(_duration: float) -> bool:
	return false


func apply_commander_taunt(_commander_node: Node3D, _duration: float) -> void:
	pass


func enter_frenzy() -> void:
	pass


func can_be_recycled() -> bool:
	return false


## Part of a boss's fight: it is gone in its own way.
func _flies_off() -> bool:
	return false
