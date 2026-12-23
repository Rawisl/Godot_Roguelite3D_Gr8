class_name LivingFurnace
extends DemonEnemy
## Slow, thick-skinned, and too foul to stand by: every DemonData.aura_interval it eats at the commander,
## the towers and the barrier within aura_radius. The ring of its breath shows in the dark too.
## Its blow is a gout of bile in a cone, which leaves the ground eating at whoever stands on it.

const GROUND_SIGN := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const INHALE := preload("res://art/materials/demon_living_furnace_inhale.tres")
const BREATH := preload("res://art/materials/demon_living_furnace_breath.tres")
const INHALE_RADIUS := 2.2
const BREATH_SECONDS := 0.45
## Height of the gout over the ground, and its mouth from the body's own joint.
const BREATH_HEIGHT := 1.0
const MOUTH_OFFSET := Vector3(0.0, 1.15, 0.85)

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


## It breathes in: the haze round it is drawn back and glows in its mouth.
func _show_windup(seconds: float) -> void:
	charge_on("Body", seconds, 1.7, MOUTH_OFFSET)
	var haze := GROUND_SIGN.new()
	get_parent().add_child(haze)
	haze.lay(DemonArea.circle(global_position, INHALE_RADIUS), INHALE, look_of_fx(), seconds)
	haze.follow(self, BREATH_HEIGHT)
	haze.hold_while(is_blowing)


func _show_burst() -> void:
	super()
	var breath := GROUND_SIGN.new()
	get_parent().add_child(breath)
	breath.lay(_blow_area, BREATH, look_of_fx(), BREATH_SECONDS)
	breath.global_position.y = BREATH_HEIGHT
