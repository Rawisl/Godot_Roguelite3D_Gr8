extends "res://levels/cave/enemies/cave_enemy.gd"
## Ice spider. It hunts the commander in packs: three or more ring it, and one at a time leaps in,
## with a warning strip first; a bite that lands slows. Fewer than three just bite.
## An elite, alone or not, also spits a web where the commander stands (spider_web.gd).

const LEAP_HEIGHT := 1.2
## Width of the strip that warns of a leap.
const LEAP_WIDTH := 1.1
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SpiderDeath := preload("res://levels/cave/enemies/spider_death.gd")
const Web := preload("res://levels/cave/enemies/spider_web.gd")
const WEB := &"web"
const SPIT_CLIP := &"Venom_Spit"
## Second of the clip at which it spits, and how high its mouth is.
const SPIT_AT := 0.95
const MOUTH := 0.7
const WEB_RECOVER := 0.4
## Game seconds between two looks round for the rest of the pack: a field of spiders would else search and sort
## itself every tick.
const PACK_LOOK := 0.25

var since_leap := 100.0

var _landing := Vector3.ZERO
var _bitten := false
var _web_left := -1.0
var _web_mark := Vector3.ZERO
var _spat := false
var _mates: Array[Enemy] = []
var _mates_read := -INF


static var _spider_data_defaults: IceSpiderData

## This unit's numbers, from its data (IceSpiderData). The defaults when the data is of another kind,
## as in a preview or a test.
func _spider_data() -> IceSpiderData:
	if data is IceSpiderData:
		return data as IceSpiderData
	if _spider_data_defaults == null:
		_spider_data_defaults = IceSpiderData.new()
	return _spider_data_defaults


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	since_leap += scaled
	if is_elite:
		_web_left = maxf(0.0, (_web_left if _web_left >= 0.0 else _spider_data().web_first) - scaled)
	super(delta)


## Living spiders of this pack, this one included, in a fixed order.
func pack() -> Array[Enemy]:
	var since := TimeManager.game_time - _mates_read
	# A reading from the future is left over from before the clock was reset.
	if since < 0.0 or since >= PACK_LOOK:
		_mates_read = TimeManager.game_time
		_mates = _find_pack()
	return _mates.filter(func(mate: Variant) -> bool: return is_instance_valid(mate) and not mate.is_dead)


func _find_pack() -> Array[Enemy]:
	var mates: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(side_group()):
		var mate := node as Enemy
		if mate != null and not mate.is_dead and mate.get_script() == get_script() \
				and flat_distance(mate.global_position) <= _spider_data().pack_radius:
			mates.append(mate)
	mates.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.get_instance_id() < b.get_instance_id())
	return mates


func _hold_ground(_delta: float) -> bool:
	var hero := hero_within(_spider_data().hunt_range)
	if hero == null or not is_after_hero():
		return false
	if _may_spit(hero):
		_start_web(hero)
		return true
	var mates := pack()
	if mates.size() < _spider_data().pack_size:
		return false
	_circle(hero, mates)
	return true


## A pack member waits on its spot of the ring until it is its turn.
func _circle(hero: Node3D, mates: Array[Enemy]) -> void:
	change_state(Enums.EnemyState.CHASE)
	if skill_cooldown <= 0.0 and flat_distance(hero.global_position) <= _spider_data().ring_radius + 1.5 \
			and _pack_allows(mates):
		_start_leap(hero)
		return
	var angle := TAU * float(mates.find(self)) / mates.size() + life_timer * _spider_data().ring_turn
	var spot := hero.global_position + Vector3(sin(angle), 0.0, cos(angle)) * _spider_data().ring_radius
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
		if mate != self and (mate.get(&"skill") != &"" or float(mate.get(&"since_leap")) < _spider_data().pack_gap):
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
	warn_line(&"spider_leap", to.normalized(), to.length() + 0.6, sized(LEAP_WIDTH), _spider_data().leap_warning
			+ _spider_data().leap_flight)
	play_anim(&"Attack_01", 0.9 / (_spider_data().leap_warning + _spider_data().leap_flight))


func _may_spit(hero: Node3D) -> bool:
	if not is_elite or _web_left > 0.0 or not may_use_elite_skill(WEB, _spider_data().web_gap):
		return false
	if flat_distance(hero.global_position) > _spider_data().web_range:
		return false
	return not (hero.has_method(&"is_snared") and hero.is_snared())


func _start_web(hero: Node3D) -> void:
	start_elite_skill(WEB)
	face(hero.global_position)
	_web_mark = hero.global_position
	_spat = false
	act(SPIT_CLIP, SPIT_AT, _spider_data().web_windup)
	warn_circle(&"spider_web", _web_mark, sized(_spider_data().web_radius),
			_spider_data().web_windup + _spider_data().web_flight)


func _tick_web() -> void:
	if not _spat and skill_time >= _spider_data().web_windup:
		_spat = true
		# The web is on its way: nothing done to the spider calls its warning off now.
		_warnings.clear()
		follow_through()
		var web := Web.new()
		web.setup(global_position + (_facing() * 0.7 + Vector3.UP * MOUTH) * scale.y, _web_mark, _spider_data(), is_ally,
				skill_size_mult())
		get_parent().add_child(web)
	if _spat and skill_time >= _spider_data().web_windup + WEB_RECOVER and is_clip_done():
		_web_left = _spider_data().web_cooldown
		end_skill(WEB_RECOVER)


func _tick_skill(delta: float) -> void:
	if skill == WEB:
		_tick_web()
		return
	if skill_time < _spider_data().leap_warning:
		return
	var flight := skill_time - _spider_data().leap_warning
	if flight < _spider_data().leap_flight:
		glide_to(_landing, _spider_data().leap_flight - flight, delta)
		set_model_height(sin(PI * flight / _spider_data().leap_flight) * LEAP_HEIGHT)
		return
	set_model_height(0.0)
	if not _bitten:
		_bitten = true
		Fx.bite(get_parent(), global_position + _facing() * 0.8 + Vector3.UP * 0.6, rotation.y, 1.0, Fx.PALE)
		Fx.ring(get_parent(), global_position, 1.6, Fx.PALE, 0.3)
		if strike_hero(global_position, sized(_spider_data().bite_radius), _spider_data().bite_damage, 0.0):
			slow_hero(_spider_data().bite_slow, _spider_data().bite_slow_seconds)
	if flight >= _spider_data().leap_flight + 0.35:
		since_leap = 0.0
		end_skill(_spider_data().leap_cooldown)


func _on_died() -> void:
	if is_dead or is_reviving:
		return
	super()
	if is_dead:
		SpiderDeath.play(self, get_node(^"Model/Look") as Node3D)


## In the air it can be neither pushed nor stunned.
func is_airborne() -> bool:
	return skill == &"leap" and skill_time >= _spider_data().leap_warning \
			and skill_time < _spider_data().leap_warning + _spider_data().leap_flight


func _ignores_knockback() -> bool:
	return is_airborne() or super()


func apply_stun(duration: float) -> bool:
	return false if is_airborne() else super(duration)


func _on_skill_cancelled() -> void:
	if skill == WEB:
		# Cut before it spat: it tries again sooner.
		_web_left = _spider_data().web_cooldown * (1.0 if _spat else 0.5)
		return
	set_model_height(0.0)
	since_leap = 0.0

func is_lunging() -> bool:
	return is_airborne()


func skill_rest() -> float:
	return _spider_data().leap_cooldown
