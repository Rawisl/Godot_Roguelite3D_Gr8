class_name LivingFurnace
extends DemonEnemy
## Slow, thick-skinned, and too foul to stand by: every DemonData.aura_interval it eats at the commander,
## the towers and the barrier within aura_radius. The ring of its breath shows in the dark too.
## Its blow is a gout of bile in a cone, which leaves the ground eating at whoever stands on it.

var _heat_clock := 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or spawn_grace:
		return
	_heat_clock += delta * TimeManager.arena_scale_for(self)
	if _heat_clock < demon().aura_interval:
		return
	_heat_clock = 0.0
	burn_around()


func burn_around() -> void:
	var heat := DemonStrike.new(self, maxi(1, roundi(demon().aura_damage * wave_dmg_mult)))
	heat.is_dot = true
	heat.land(get_tree(), global_position, demon().aura_radius)
