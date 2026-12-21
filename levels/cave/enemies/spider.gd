extends "res://levels/cave/enemies/cave_enemy.gd"
## Ice spider. It hunts the commander in packs: three or more ring it, and one at a time leaps in,
## with a warning strip first; a bite that lands slows. Fewer than three just bite.

const PACK_SIZE := 3
## Spiders this close count as one pack.
const PACK_RADIUS := 10.0
## The ring forms once the commander is this close.
const HUNT_RANGE := 9.0
const RING_RADIUS := 3.4
const RING_TURN := 0.5
const LEAP_WARNING := 0.6
const LEAP_FLIGHT := 0.35
const LEAP_HEIGHT := 1.2
const LEAP_COOLDOWN := 2.5
## Quiet time between two leaps of one pack.
const PACK_GAP := 0.8
const BITE_RADIUS := 1.2
const BITE_SLOW := 0.3
const BITE_SLOW_SECONDS := 1.0
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SpiderDeath := preload("res://levels/cave/enemies/spider_death.gd")

var since_leap := 100.0

var _landing := Vector3.ZERO
var _bitten := false


func _physics_process(delta: float) -> void:
	since_leap += delta * TimeManager.arena_scale_for(self)
	super(delta)


## Living spiders of this pack, this one included, in a fixed order.
func pack() -> Array[Enemy]:
	var mates: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var mate := node as Enemy
		if mate != null and not mate.is_dead and mate.get_script() == get_script() \
				and flat_distance(mate.global_position) <= PACK_RADIUS:
			mates.append(mate)
	mates.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.get_instance_id() < b.get_instance_id())
	return mates


func _hold_ground(_delta: float) -> bool:
	var hero := hero_within(HUNT_RANGE)
	if hero == null or not is_after_hero():
		return false
	var mates := pack()
	if mates.size() < PACK_SIZE:
		return false
	_circle(hero, mates)
	return true


## A pack member waits on its spot of the ring until it is its turn.
func _circle(hero: Node3D, mates: Array[Enemy]) -> void:
	change_state(Enums.EnemyState.CHASE)
	if skill_cooldown <= 0.0 and flat_distance(hero.global_position) <= RING_RADIUS + 1.5 and _pack_allows(mates):
		_start_leap(hero)
		return
	var angle := TAU * float(mates.find(self)) / mates.size() + life_timer * RING_TURN
	var spot := hero.global_position + Vector3(sin(angle), 0.0, cos(angle)) * RING_RADIUS
	if flat_distance(spot) > 0.5:
		walk_to(spot)
		_keep_clip(&"Run")
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_keep_clip(&"Idle")
	face(hero.global_position)


func _keep_clip(clip: StringName) -> void:
	if anim_player != null and anim_player.current_animation != clip:
		play_anim(clip)


func _pack_allows(mates: Array[Enemy]) -> bool:
	for mate in mates:
		if mate != self and (mate.get(&"skill") != &"" or float(mate.get(&"since_leap")) < PACK_GAP):
			return false
	return true


func _start_leap(hero: Node3D) -> void:
	start_skill(&"leap")
	var to := hero.global_position - global_position
	to.y = 0.0
	face(hero.global_position)
	# Right onto the commander, whose body stops it short: standing still is bitten.
	_landing = global_position + to
	_bitten = false
	warn_line(&"spider_leap", to.normalized(), to.length() + 0.6, 1.1, LEAP_WARNING + LEAP_FLIGHT)
	play_anim(&"Attack_01", 0.9 / (LEAP_WARNING + LEAP_FLIGHT))


func _tick_skill(delta: float) -> void:
	if skill_time < LEAP_WARNING:
		return
	var flight := skill_time - LEAP_WARNING
	if flight < LEAP_FLIGHT:
		glide_to(_landing, LEAP_FLIGHT - flight, delta)
		set_model_height(sin(PI * flight / LEAP_FLIGHT) * LEAP_HEIGHT)
		return
	set_model_height(0.0)
	if not _bitten:
		_bitten = true
		Fx.bite(get_parent(), global_position + _facing() * 0.8 + Vector3.UP * 0.6, rotation.y, 1.0, Fx.PALE)
		Fx.ring(get_parent(), global_position, 1.6, Fx.PALE, 0.3)
		if strike_hero(global_position, BITE_RADIUS, 1.0, 0.0):
			slow_hero(BITE_SLOW, BITE_SLOW_SECONDS)
	if flight >= LEAP_FLIGHT + 0.35:
		since_leap = 0.0
		end_skill(LEAP_COOLDOWN)


func _on_died() -> void:
	if is_dead or is_reviving:
		return
	super()
	if is_dead:
		SpiderDeath.play(self, get_node(^"Model/Look") as Node3D)


## In the air it can be neither pushed nor stunned.
func is_airborne() -> bool:
	return skill == &"leap" and skill_time >= LEAP_WARNING and skill_time < LEAP_WARNING + LEAP_FLIGHT


func _ignores_knockback() -> bool:
	return is_airborne() or super()


func apply_stun(duration: float) -> bool:
	return false if is_airborne() else super(duration)


func _on_skill_cancelled() -> void:
	set_model_height(0.0)
	since_leap = 0.0
