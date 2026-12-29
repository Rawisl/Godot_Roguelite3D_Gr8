extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Crimson elemental. Every demon that dies near it feeds it its last ember: it swells, mends and
## hits harder, up to five times. Kill it first, or fight away from it. With two about, each ember goes to
## the nearer one only and they do not throw themselves together.
## At the commander it throws itself: it rears, then flies at where the commander is heading and
## brings both fists down. Walking does not clear the blast in time; a dodge does.
## An elite that has fed enough throws itself again straight away.

const Orb := preload("res://levels/inferno/enemies/fire_orb.gd")
const RANGE := 9.0
const MAX_FED := 5
const GROWTH := 0.11
const HP_GROWTH := 0.16
const DAMAGE_GROWTH := 0.18
const SUCK := 0.6
const ABSORB := 1.0
## Its charge: how long it rears, how long it flies, the blast it lands with and the rest after.
const CHARGE := 0.5
const RUSH := 0.38
const SLAM := 0.75
const SLAM_RADIUS := 2.4
const SLAM_MULT := 1.6
const RUSH_RANGE := 8.0
const RUSH_MOST := 9.0
const RUSH_COOLDOWN := 4.5
## Embers an elite needs for the second one, and how long it rears for that.
const TWICE_FED := 3
const REAR_AGAIN := 0.35
## Another one charging within this keeps it waiting.
const TURNS := 12.0

var fed := 0
var _coming := 0
var _ready_to_swell := 0
var _base_hp := 0
var _base_damage := 0
var _aura: CPUParticles3D
var _land := Vector3.ZERO
var _struck := false
var _again := false


func _ready() -> void:
	super()
	EventBus.enemy_died.connect(_on_death_near)


func _on_death_near(type: StringName, _wave: int, _gold: int, _xp: float, _mithril: int, at: Vector3,
		_killer: StringName, _by_hero: bool, in_room: bool) -> void:
	if type == &"" or is_dead or spawn_grace or in_room != in_hazard_room or fed + _coming >= MAX_FED:
		return
	if flat_distance(at) > RANGE or flat_distance(at) < 0.3 or _nearer_twin(at):
		return
	_coming += 1
	var orb := Orb.new()
	orb.from = at + Vector3.UP * 0.8
	orb.target = self
	orb.seconds = SUCK
	orb.arc = 1.4
	orb.color = Fx.RED
	orb.size = 0.5
	orb.arrived.connect(func() -> void:
		_coming -= 1
		_ready_to_swell += 1)
	holder().add_child(orb)
	sfx(&"inf_absorb", at)


## True when another that could still feed is nearer the ember than this one.
func _nearer_twin(at: Vector3) -> bool:
	var mine := flat_distance(at)
	for other in others_within(RANGE * 2.0):
		if other.get_script() != get_script() or other.spawn_grace or other.fed >= MAX_FED:
			continue
		var theirs: float = other.flat_distance(at)
		if theirs < mine or theirs == mine and other.get_instance_id() < get_instance_id():
			return true
	return false


func _update_state(delta: float) -> void:
	if _ready_to_swell > 0 and skill == &"" and _is_free_to_act():
		_swell()
		return
	super(delta)


func _try_skill() -> void:
	# Near or far: standing toe to toe with it is no shelter from the slam.
	var prey := hero_within(RUSH_RANGE)
	if prey == null:
		return
	for other in others_within(TURNS):
		if other.get_script() == get_script() and other.skill == &"charge":
			return
	start_skill(&"charge")
	_struck = false
	_again = has_elite_skill() and fed >= TWICE_FED
	face(prey.global_position)
	play_timed(&"charge", CHARGE)
	sfx(&"inf_flame_cast")
	Fx.ring(holder(), global_position, 1.4, Fx.RED, CHARGE)
	Fx.embers(holder(), global_position + Vector3.UP * 1.5, 14, 2.5, Fx.RED, CHARGE)


## Where the commander will be when it gets there, as far as a commander running on would get.
func _lead() -> Vector3:
	var prey := hero()
	if prey == null:
		return ahead(RUSH_RANGE * 0.5)
	var moving: Variant = prey.get(&"velocity")
	var spot := prey.global_position
	if moving is Vector3:
		spot += Vector3(moving.x, 0.0, moving.z) * RUSH
	var way := spot - global_position
	way.y = 0.0
	if way.length() < 0.2:
		return global_position
	# Short of anything standing in the way.
	var run := clear_run(way.normalized(), minf(way.length(), RUSH_MOST))
	return global_position + way.normalized() * float(run[0])


func _tick_charge(delta: float) -> void:
	if skill_time < CHARGE:
		if hero() != null:
			face(hero().global_position)
		return
	if skill_time - delta < CHARGE:
		_land = _lead()
		face(_land)
		play_timed(&"rush", RUSH)
		sfx(&"inf_flame_throw")
		warn_circle(&"inf_charge", _land, SLAM_RADIUS, RUSH)
	if skill_time < CHARGE + RUSH:
		glide_to(_land, CHARGE + RUSH - skill_time, delta)
		if fmod(skill_time, 0.06) < delta:
			Fx.embers(holder(), global_position + Vector3.UP * 0.9, 4, 1.2, Fx.RED, 0.35)
		return
	if not _struck:
		_struck = true
		_warnings.clear()
		play_timed(&"slam", SLAM)
		sfx(&"inf_slam")
		var centre := global_position
		Fx.blast(holder(), centre, SLAM_RADIUS)
		Fx.cracks(holder(), centre, SLAM_RADIUS)
		Fx.ring(holder(), centre, SLAM_RADIUS, Fx.RED, 0.35, 0.5)
		EventBus.screen_shake_requested.emit(0.3, &"inferno_slam")
		strike_hero(centre, SLAM_RADIUS, SLAM_MULT, 2.0)
	if _again and skill_time >= CHARGE + RUSH + SLAM * 0.6:
		_again = false
		_struck = false
		skill_time = CHARGE - REAR_AGAIN
		play_timed(&"charge", REAR_AGAIN)
		sfx(&"inf_flame_cast")
		Fx.ring(holder(), global_position, 1.8, Fx.GOLD, REAR_AGAIN)
		return
	if skill_time >= CHARGE + RUSH + SLAM:
		end_skill(RUSH_COOLDOWN - 0.3 * fed)


func _swell() -> void:
	if fed == 0:
		_base_hp = health.max_hp
		# Not scaled_damage: a flame elemental's fire may be adding to that just now.
		_base_damage = data.get_scaled_damage(wave_dmg_mult)
		_aura = Fx.rising(0.8, 16, Fx.RED, 1.0, 0.16)
		_aura.position.y = 1.2
		add_child(_aura)
	var taken := mini(_ready_to_swell, MAX_FED - fed)
	_ready_to_swell = 0
	fed += taken
	var grown := roundi(_base_hp * (1.0 + HP_GROWTH * fed))
	health.hp += grown - health.max_hp
	health.max_hp = grown
	health.hp = mini(health.max_hp, health.hp + roundi(_base_hp * HP_GROWTH * taken))
	health.hp_changed.emit(health.hp, health.max_hp)
	# Added on, so what a fire has added stays its own to take back.
	scaled_damage += roundi(_base_damage * DAMAGE_GROWTH * fed) - roundi(_base_damage * DAMAGE_GROWTH * (fed - taken))
	_aura.amount = 16 + 8 * fed
	start_skill(&"absorb")
	play_timed(&"absorb", ABSORB)


func _tick_skill(delta: float) -> void:
	if skill == &"charge":
		_tick_charge(delta)
		return
	# It swells on the beat of the clip, not all at once.
	var at := ABSORB * 0.76
	if skill_time >= at and skill_time - delta < at:
		var tween := create_tween()
		tween.tween_property($Model, "scale", Vector3.ONE * (1.0 + GROWTH * fed), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		sfx(&"inf_grow")
		Fx.ring(holder(), global_position, 1.6 + 0.2 * fed, Fx.RED)
		Fx.embers(holder(), global_position + Vector3.UP * 1.4, 16, 4.0, Fx.RED)
	if skill_time >= ABSORB:
		end_skill(0.0)


func is_steady() -> bool:
	return skill == &"absorb" or skill == &"charge"
