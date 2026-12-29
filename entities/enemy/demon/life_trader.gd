class_name LifeTrader
extends DemonEnemy
## When it dies its life goes to the strongest demon near it: that one's max HP and HP grow by the
## trader's own max HP (DemonData.trade_share of it). Killed alone, or after the strong ones, it gives
## nothing.
## Its blow is a thread of blood: a strip toward the target that hurts, and heals the worst hurt demon near it.

const GROUND_SIGN := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const VEINS := preload("res://art/materials/demon_life_trader_vein.tres")
const TAKEN := preload("res://art/materials/demon_mana_leech_drain.tres")
const LINK_SECONDS := 0.8
const TAKEN_RADIUS := 1.4
## Between the hands, from the body's own joint.
const CLOT_OFFSET := Vector3(0.0, 0.3, 0.75)

var _link: DemonBeam


func _on_died() -> void:
	var heir := _strongest_near() if not is_dead else null
	super()
	if heir == null or not is_dead:
		return
	if is_heal_sealed():
		health.heal_blocked.emit()
		return
	heir.health.set_max_hp(heir.health.max_hp + maxi(1, roundi(health.max_hp * demon().trade_share)), true)
	_show_link(self, heir)


## Never a boss: its HP is its own. Never the Living Altar, which is no fighter.
func _strongest_near() -> Enemy:
	var best: Enemy = null
	for node in get_tree().get_nodes_in_group(side_group()):
		var unit := node as Enemy
		if unit == null or unit == self or unit.is_dead or unit.is_boss() or unit is DemonProp or unit.is_in_group(DemonRules.LIVING_ALTAR):
			continue
		if _flat_distance_to(unit) > demon().trade_radius:
			continue
		if best == null or unit.health.max_hp > best.health.max_hp:
			best = unit
	return best


func _after_blow(_hits: Array[Node3D], bled: Node3D) -> void:
	if bled == null:
		return
	var ally := _worst_hurt_near()
	if ally == null:
		return
	ally.health.heal(maxi(1, roundi(hit_damage() * demon().blow_power * demon().drain_share)))
	_show_link(bled, ally)


## The demon near it that lacks the most HP, itself included. Null when none is hurt.
func _worst_hurt_near() -> Enemy:
	var worst: Enemy = null
	var most := 0
	for node in get_tree().get_nodes_in_group(side_group()):
		var unit := node as Enemy
		if unit == null or unit.is_dead or unit.is_boss() or unit is DemonProp or unit.is_in_group(DemonRules.LIVING_ALTAR):
			continue
		var lost := unit.health.max_hp - unit.health.hp
		if lost > most and _flat_distance_to(unit) <= demon().trade_radius:
			worst = unit
			most = lost
	return worst


## Blood clots between its hands, and veins of it run down the strip.
func _show_windup(seconds: float) -> void:
	charge_on("Body", seconds, 1.4, CLOT_OFFSET)
	var veins := GROUND_SIGN.new()
	get_parent().add_child(veins)
	veins.lay(_blow_area, VEINS, look_of_fx(), seconds)
	veins.hold_while(is_blowing)


## A thread of blood between two bodies, and a ring that closes round the one that takes it. A thread still running from
## an earlier blow breaks off.
func _show_link(from: Node3D, to: Node3D) -> void:
	if is_instance_valid(_link):
		_link.snap_off()
	_link = DemonBeam.link(get_parent(), from, to, look_of_fx(), LINK_SECONDS)
	var ring := GROUND_SIGN.new()
	get_parent().add_child(ring)
	ring.lay(DemonArea.circle(to.global_position, TAKEN_RADIUS), TAKEN, look_of_fx(), LINK_SECONDS)
	ring.follow(to)
