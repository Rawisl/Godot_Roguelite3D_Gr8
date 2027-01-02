class_name AftershockPassive
extends PassiveEffect
## Aftershock, the answer to crowds: every `hits`-th plain swing that hits an enemy shakes the ground where it cut, at
## the middle of the enemies it hit. Every enemy within `radius` of that point takes `burst_damage` percent of a sword
## hit, and the small ones are thrown `launch_height` metres up and stunned `launch_stun` seconds.
## Looks: with each hit cracks open at the commander's feet and stones work loose and hang round it; the swing that sets it off takes
## the stones up, and slabs of rock break out in rings where it lands.

## The blade light stays this long after the blade lands.
const BLADE_AFTER := 0.12

var charge := 0


func on_swing_started(swing: Dictionary) -> void:
	var look := fx()
	if look != null:
		var strike := float(swing.get("strike_in", 0.0))
		look.request_swing(look.quake_color, 0.4 + 0.3 * charge, 10, 0.0, strike + BLADE_AFTER)
		if charge + 1 >= int(value(&"hits")):
			look.props.stones.lift(strike)


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	charge += 1
	if charge >= int(value(&"hits")):
		charge = 0
		blast(slash_point(targets))
	_show()


## The middle of the enemies a swing hit, on the commander's ground height: where the blade cut.
func slash_point(targets: Array) -> Vector3:
	var who := caster()
	var sum := Vector3.ZERO
	var count := 0
	for target in targets:
		if is_instance_valid(target) and target is Node3D:
			sum += (target as Node3D).global_position
			count += 1
	if who == null:
		return sum / maxi(count, 1)
	if count == 0:
		return who.global_position
	var point := sum / count
	point.y = who.global_position.y
	return point


## Shakes the ground round centre now. Returns the enemies hit.
func blast(centre: Vector3) -> Array[Node3D]:
	tell(&"blast", [centre])
	if caster() == null:
		return []
	var info := sword_hit_info(value(&"burst_damage"), Vector3.ZERO)
	info.is_area = true
	var radius := value(&"radius")
	var hit := hit_circle(centre, radius, info)
	var look := fx()
	for node in hit:
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead or enemy.is_boss() or enemy.knockback_immune:
			continue
		if enemy.apply_launch(value(&"launch_height"), value(&"launch_stun")):
			counter_foe(enemy)
	if look != null:
		look.quake(centre, radius, hit)
	sound(&"wall_crumble", centre)
	return hit


func pack_state() -> Array[int]:
	return [charge]


func follow_state(state: Array) -> void:
	charge = state[0]
	_show()


func on_level_changed() -> void:
	_show()


func on_removed() -> void:
	super()
	charge = 0
	if fx() != null:
		fx().set_quake_charge(0, 1)


func _show() -> void:
	var look := fx()
	if look == null:
		return
	var need := maxi(int(value(&"hits")), 1)
	look.set_quake_charge(charge, need)
	look.tell_steps(data.id, charge, need, -1.0, look.quake_color)
