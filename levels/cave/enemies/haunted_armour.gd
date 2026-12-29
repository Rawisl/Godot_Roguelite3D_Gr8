extends "res://levels/cave/enemies/cave_enemy.gd"
## Haunted armour. Its shield takes nearly all of a hit from the front, and it turns slowly: get round behind it.
## An elite's shield drinks what it blocks, a soul light more for each blow, the commander's or a tower's. Full, it
## waits for the commander and throws it all back as a wave of soul fire along a red strip (soul_wave.gd). Its shield
## then hangs at its side for a while: the time to hit it from the front.

const SPARK_GAP := 0.2
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SoulWave := preload("res://levels/cave/enemies/soul_wave.gd")
const SOUL := &"soul_wave"
const GUARD_CLIP := &"melee/Melee_Block"
const THROW_CLIP := &"melee/Melee_Block_Attack"
const SPENT_CLIP := &"general/Idle_B"
## Second of the guard clip at which the shield is up.
const SHIELD_UP := 0.3
const THROW_RECOVER := 0.45
## Where the soul lights circle it, and how fast.
const LIGHT_HEIGHT := 1.5
const LIGHT_RADIUS := 0.13
const LIGHT_ORBIT := 0.85
const LIGHT_TURN := 3.0

var _spark_left := 0.0
var _charges := 0
var _charge_gap := 0.0
## Game seconds its shield still hangs at its side.
var _open_left := 0.0
var _thrown := false
var _aim := Vector3.FORWARD
var _lights: Node3D

static var _light_material: StandardMaterial3D
static var _armour_data_defaults: HauntedArmourData


## This unit's numbers, from its data (HauntedArmourData). The defaults when the data is of another kind,
## as in a preview or a test.
func _armour_data() -> HauntedArmourData:
	if data is HauntedArmourData:
		return data as HauntedArmourData
	if _armour_data_defaults == null:
		_armour_data_defaults = HauntedArmourData.new()
	return _armour_data_defaults


func soul_charges() -> int:
	return _charges


func is_open() -> bool:
	return _open_left > 0.0


func blocks_hit(info: DamageInfo) -> bool:
	if info == null or is_dead or is_open() or info.is_dot or info.is_true or info.typeless or info.guard_break > 0.0:
		return false
	var from := info.source as Node3D
	if from == null:
		return false
	var offset := from.global_position - global_position
	offset.y = 0.0
	return offset.length_squared() < 0.01 \
			or rad_to_deg(_facing().angle_to(offset)) <= _armour_data().block_arc_deg * 0.5


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	if info != null and blocks_hit(info):
		mult *= _armour_data().block_taken_mult
	return mult


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var done := super(damage_input, p_damage_type)
	if damage_input is DamageInfo and blocks_hit(damage_input):
		if _spark_left <= 0.0:
			_spark_left = SPARK_GAP
			Fx.flash(get_parent(), global_position + _facing() * 0.8 + Vector3.UP * 1.3, Color(1.0, 0.85, 0.45), 1.4)
			Fx.arc(get_parent(), global_position + Vector3.UP * 1.3, rotation.y, 1.0, Color(1.0, 0.85, 0.45), 100.0, 0.0)
		_drink_blow()
	return done


## An elite's shield keeps a little of each blow; a flurry counts once.
func _drink_blow() -> void:
	var numbers := _armour_data()
	if _charge_gap > 0.0 or _charges >= numbers.soul_charges or skill == SOUL or not has_elite_skill():
		return
	_charge_gap = numbers.soul_charge_gap
	_charges += 1
	_add_light()
	if _charges >= numbers.soul_charges:
		_sound_attack(&"knight_ward")
		Fx.ring(get_parent(), global_position, 2.2, SoulWave.SOUL, 0.35)


func _add_light() -> void:
	if _lights == null:
		_lights = Node3D.new()
		_lights.position.y = LIGHT_HEIGHT
		add_child(_lights)
	if _light_material == null:
		_light_material = Fx.glow_material(SoulWave.SOUL)
	var light := MeshInstance3D.new()
	light.mesh = Fx.orb_mesh(LIGHT_RADIUS)
	light.material_override = _light_material
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var turn := TAU * (_charges - 1) / _armour_data().soul_charges
	light.position = Vector3(cos(turn), 0.0, sin(turn)) * LIGHT_ORBIT
	_lights.add_child(light)


func _spend_lights() -> void:
	_charges = 0
	if is_instance_valid(_lights):
		_lights.queue_free()
	_lights = null


func _may_use_skill() -> bool:
	return _charges >= _armour_data().soul_charges and hero_within(_armour_data().soul_range) != null \
			and may_use_elite_skill(SOUL, _armour_data().soul_gap)


func _try_skill() -> void:
	var hero := hero_within(_armour_data().soul_range)
	if hero == null:
		return
	start_elite_skill(SOUL)
	face(hero.global_position)
	_aim = _facing()
	_thrown = false
	warn_line(SOUL, _aim, _armour_data().soul_reach, sized(_armour_data().soul_width), _armour_data().soul_windup)
	act(GUARD_CLIP, SHIELD_UP, _armour_data().soul_windup)
	_sound_attack(&"guard_up")
	Fx.flash(get_parent(), global_position + Vector3.UP * LIGHT_HEIGHT, SoulWave.SOUL, 3.0, _armour_data().soul_windup)


func _tick_skill(_delta: float) -> void:
	var numbers := _armour_data()
	if not _thrown and skill_time >= numbers.soul_windup:
		_throw()
	if _thrown and skill_time >= numbers.soul_windup + THROW_RECOVER:
		end_skill(0.0)
		_open_left = numbers.soul_open_seconds
		play_anim(SPENT_CLIP, 1.4)


func _throw() -> void:
	_thrown = true
	_warnings.clear()
	_spend_lights()
	play_anim(THROW_CLIP, 1.3)
	var wave := SoulWave.new()
	wave.setup(self, _armour_data(), _blow_from, _aim, maxi(1, roundi(hit_damage() * _armour_data().soul_damage)),
			skill_size_mult())
	get_parent().add_child(wave)
	Fx.flash(get_parent(), global_position + _aim * 0.9 + Vector3.UP * 1.2, SoulWave.SOUL, 3.6)
	_sound_attack(&"guard_break")


func is_steady() -> bool:
	return skill == SOUL


## With its shield down it neither walks nor swings.
func _update_state(delta: float) -> void:
	if not is_open() or skill != &"" or current_state == Enums.EnemyState.STAGGER:
		super(delta)
		return
	velocity.x = 0.0
	velocity.z = 0.0


func skill_rest() -> float:
	return 0.0


## It holds itself to its own turn rate every tick.
func can_rest_tick() -> bool:
	return false


func _physics_process(delta: float) -> void:
	var before := rotation.y
	super(delta)
	var scaled := delta * TimeManager.arena_scale_for(self)
	_spark_left -= scaled
	_charge_gap -= scaled
	if is_dead:
		return
	if is_instance_valid(_lights):
		_lights.rotation.y += LIGHT_TURN * scaled
	if is_open():
		_open_left -= scaled
		# Slumped, and swaying as the fire in it gathers again.
		var model := get_node(^"Model") as Node3D
		model.rotation = Vector3(0.22, 0.0, 0.07 * sin(_open_left * 7.0)) if is_open() else Vector3.ZERO
		if not is_open():
			_play_locomotion_anim()
	# Aimed, it holds where it looks; else it comes round slowly.
	rotation.y = atan2(_aim.x, _aim.z) if skill == SOUL else rotate_toward(before, rotation.y, _armour_data().turn_rate * scaled)


func _on_skill_cancelled() -> void:
	# Knocked out of the throw, the souls scatter.
	_spend_lights()


func _on_died() -> void:
	_spend_lights()
	super()
