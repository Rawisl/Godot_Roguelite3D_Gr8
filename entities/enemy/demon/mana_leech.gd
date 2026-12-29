class_name ManaLeech
extends DemonEnemy
## Quick and after the commander: a hit that draws blood puts DemonData.cooldown_added seconds on the
## cooldown of every active skill.
## Its blow is a leap: spikes run down a strip of ground, it shoots along them, and at the end of the leap it hits
## and drains whoever stands on the strip the same way.
## It also drinks from a soul lamp it comes close to, once (SoulLamps).

const LEAP_TIME := 0.18
## Metres short of the end of the strip it lands.
const LEAP_STOP := 0.8
const GROUND_SIGN := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const VEINS := preload("res://art/materials/demon_mana_leech_vein.tres")
const DRAIN := preload("res://art/materials/demon_mana_leech_drain.tres")
const DRAIN_SECONDS := 0.6
const DRAIN_RADIUS := 1.5
## Heights over the feet: the ring round the one it drains, and the trail of the leap.
const DRAIN_HEIGHT := 0.8
const TRAIL_HEIGHT := 0.7
## In front of the chest, from the body's own joint.
const CORE_OFFSET := Vector3(0.0, 0.1, 0.5)

var has_drunk := false
var _leaping := false


func _execute_melee_strike() -> void:
	var hero := current_target if _is_hero(current_target) else null
	var before := _hero_hp(hero)
	super()
	if hero == null or is_ally or _hero_hp(hero) >= before:
		return
	_drain(hero)


## Co-op: whether a swing has hit is judged on the player's machine, and told a moment later.
func on_swing_bled(hero: Node3D) -> void:
	if not is_ally:
		_drain(hero)


func is_leaping() -> bool:
	return _leaping


## The wind-up ends in the leap, and the hit comes with its end. The blow goes on until then, so all that cuts a
## wind-up short cuts the leap too, and nothing else starts meanwhile.
func _land_blow() -> void:
	if _leaping:
		_leaping = false
		super()
		return
	_leaping = true
	blow_left = LEAP_TIME
	_start_slide(_blow_area.way * maxf(_blow_area.reach - LEAP_STOP, 0.0), LEAP_TIME)
	super._show_burst()
	DemonSweep.cut(get_parent(), _blow_area.origin + Vector3.UP * TRAIL_HEIGHT * model_size(), _blow_area.way, _blow_area.reach,
			_blow_area.width * 0.7, look_of_fx(), LEAP_TIME)


func _hit_delay() -> float:
	return LEAP_TIME


func cancel_blow() -> void:
	_leaping = false
	super()


## The spikes came up as the leap began; where it lands there is only dust.
func _show_burst() -> void:
	DemonDust.puff_at(get_parent(), global_position + Vector3.UP * 0.15, look_of_fx())


func _after_blow(_hits: Array[Node3D], bled: Node3D) -> void:
	if _elite != null:
		_elite.call(&"after_blow", bled != null)
	if bled != null:
		_drain(bled)


func _show_windup(seconds: float) -> void:
	charge_on("Body", seconds, 1.1, CORE_OFFSET)
	var veins := GROUND_SIGN.new()
	get_parent().add_child(veins)
	veins.lay(_blow_area, VEINS, look_of_fx(), seconds)
	veins.hold_while(is_blowing)


func _drain(hero: Node3D) -> void:
	if hero.has_method(&"resists_debuff") and hero.call(&"resists_debuff", self):
		return
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	if hero.has_method(&"delay_cooldowns"):
		hero.call(&"delay_cooldowns", demon().cooldown_added)
	elif runner != null:
		runner.delay_cooldowns(demon().cooldown_added)
	_set_model_flag(&"set_full", true)
	_show_drain(hero)


## Took its share of a lamp's fire.
func drink_from(lamp: SoulLamp) -> void:
	has_drunk = true
	_set_model_flag(&"set_full", true)
	DemonBeam.link(get_parent(), lamp, self, look_of_fx(), DRAIN_SECONDS)


## A ring closes round the commander and a thread runs from it into the sac.
func _show_drain(hero: Node3D) -> void:
	DemonBeam.link(get_parent(), hero, self, look_of_fx(), DRAIN_SECONDS)
	var ring := GROUND_SIGN.new()
	get_parent().add_child(ring)
	ring.lay(DemonArea.circle(hero.global_position, DRAIN_RADIUS), DRAIN, look_of_fx(), DRAIN_SECONDS)
	ring.follow(hero, DRAIN_HEIGHT)

func is_lunging() -> bool:
	return is_leaping()


func _cut_lunge() -> void:
	super()
	cancel_blow()
	_nudge_timer = 0.0
