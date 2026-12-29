class_name LivingFurnace
extends DemonEnemy
## Slow, thick-skinned, and too foul to stand by: within DemonData.aura_radius the commander walks and strikes
## slower. Its breath hurts nobody and leaves towers alone. The ring of it shows in the dark too.
## Its blow is a gout of bile in a cone, which leaves the ground eating at whoever stands on it.

const GROUND_SIGN := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const INHALE := preload("res://art/materials/demon_living_furnace_inhale.tres")
const BREATH := preload("res://art/materials/demon_living_furnace_breath.tres")
const RENEW_INTERVAL := 0.2
## A little longer than the interval, so the breath never lets go between two renewals.
const HOLD := 0.35
## Times the damage it takes while it lies open.
const OPEN_HURT := 2.0
const INHALE_RADIUS := 2.2
const BREATH_SECONDS := 0.45
## Height of the gout over the ground, and its mouth from the body's own joint.
const BREATH_HEIGHT := 1.0
const MOUTH_OFFSET := Vector3(0.0, 1.15, 0.85)

var _breath_clock := 0.0
## Its core is in its chest, not on the ground.
var _breathes := true
## Game seconds it still lies open, hurt twice as much.
var _open_left := 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or spawn_grace:
		return
	delta *= TimeManager.arena_scale_for(self)
	_open_left = maxf(0.0, _open_left - delta)
	_breath_clock += delta
	if not _breathes or _breath_clock < RENEW_INTERVAL:
		return
	_breath_clock = 0.0
	weigh_down()


func weigh_down() -> void:
	breathe_at(global_position, demon().aura_radius)


## The same from another place: its core on the ground.
func breathe_at(place: Vector3, reach: float) -> void:
	if is_ally:
		return
	var breath := DemonArea.circle(place, reach)
	for node in get_tree().get_nodes_in_group(&"commander"):
		var hero := node as Node3D
		if hero != null and breath.touches(hero.global_position, HERO_HIT_RADIUS):
			hero.call(&"weigh_down", demon().aura_slow, demon().aura_attack_slow, HOLD)


## Its breath is gone from round it while its core lies elsewhere.
func show_breath(on: bool) -> void:
	_breathes = on
	(get_node(^"AuraRing") as Node3D).visible = on


## Its core was broken: it lies there open.
func lie_open(seconds: float) -> void:
	stun_for(seconds)
	_open_left = seconds
	charge_on("Body", seconds, 1.2, MOUTH_OFFSET)


func is_open() -> bool:
	return _open_left > 0.0


func get_untyped_resist() -> float:
	return super() * (OPEN_HURT if is_open() else 1.0)


## It breathes in: the haze round it is drawn back and glows in its mouth.
func _show_windup(seconds: float) -> void:
	charge_on("Body", seconds, 1.7, MOUTH_OFFSET)
	var haze := GROUND_SIGN.new()
	get_parent().add_child(haze)
	haze.lay(DemonArea.circle(global_position, INHALE_RADIUS * model_size()), INHALE, look_of_fx(), seconds)
	haze.follow(self, BREATH_HEIGHT * model_size())
	haze.hold_while(is_blowing)


func _show_burst() -> void:
	super()
	var breath := GROUND_SIGN.new()
	get_parent().add_child(breath)
	breath.lay(_blow_area, BREATH, look_of_fx(), BREATH_SECONDS)
	breath.global_position.y = BREATH_HEIGHT * model_size()
