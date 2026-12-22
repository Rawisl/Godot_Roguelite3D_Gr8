class_name LifeTrader
extends DemonEnemy
## When it dies its life goes to the strongest demon near it: that one's max HP and HP grow by the
## trader's own max HP (DemonData.trade_share of it). Killed alone, or after the strong ones, it gives
## nothing.
## Its blow is a thread of blood: a strip toward the target that hurts, and heals the worst hurt demon near it.

const LINK := preload("res://entities/enemy/demon/life_link.tscn")
const LINK_SECONDS := 0.5


func _on_died() -> void:
	var heir := _strongest_near() if not is_dead else null
	super()
	if heir == null or not is_dead:
		return
	heir.health.set_max_hp(heir.health.max_hp + maxi(1, roundi(health.max_hp * demon().trade_share)), true)
	_show_link(heir)


## Never a boss: its HP is its own. Never the Living Altar, which is no fighter.
func _strongest_near() -> Enemy:
	var best: Enemy = null
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit == null or unit == self or unit.is_dead or unit.is_boss() or unit.is_in_group(DemonRules.LIVING_ALTAR):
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
	if ally != self:
		_show_link(ally)


## The demon near it that lacks the most HP, itself included. Null when none is hurt.
func _worst_hurt_near() -> Enemy:
	var worst: Enemy = null
	var most := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit == null or unit.is_dead or unit.is_boss() or unit.is_in_group(DemonRules.LIVING_ALTAR):
			continue
		var lost := unit.health.max_hp - unit.health.hp
		if lost > most and _flat_distance_to(unit) <= demon().trade_radius:
			worst = unit
			most = lost
	return worst


## A thread of light from the body to the one that took its life.
func _show_link(heir: Enemy) -> void:
	var link := LINK.instantiate() as Node3D
	get_parent().add_child(link)
	var from := global_position + Vector3.UP
	var to := heir.global_position + Vector3.UP
	if from.distance_to(to) < 0.05:
		link.queue_free()
		return
	link.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	link.scale.z = from.distance_to(to)
	var fade := link.create_tween()
	fade.tween_property(link, ^"scale:x", 0.01, LINK_SECONDS)
	fade.parallel().tween_property(link, ^"scale:y", 0.01, LINK_SECONDS)
	fade.tween_callback(link.queue_free)
