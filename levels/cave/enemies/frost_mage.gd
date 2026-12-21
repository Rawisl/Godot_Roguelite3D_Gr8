extends "res://levels/cave/enemies/cave_enemy.gd"
## Frost mage. Near the commander it stands off and calls ice up where the fox stands (red circle
## first), which slows, and blinks away when rushed. On structures it throws shards of ice.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")

const CAST_RANGE := 10.0
const STAND := 7.0
const BLINK_WITHIN := 3.5
const BLINK_DISTANCE := 7.0
const BLINK_COOLDOWN := 5.0
const SPELL_WARNING := 1.1
const SPELL_RADIUS := 2.0
const SPELL_DAMAGE := 1.5
const SPELL_SLOW := 0.35
const SPELL_SLOW_SECONDS := 1.5
const SPELL_COOLDOWN := 3.0
const BOLT_SECONDS := 0.45

var _blink_left := 0.0
var _mark := Vector3.ZERO
var _struck := false
var _charge: MeshInstance3D


func _physics_process(delta: float) -> void:
	_blink_left = maxf(0.0, _blink_left - delta * TimeManager.arena_scale_for(self))
	super(delta)


func _hold_ground(_delta: float) -> bool:
	var hero := hero_within(CAST_RANGE)
	if hero == null or not is_after_hero():
		return false
	change_state(Enums.EnemyState.ADVANCE)
	var distance := flat_distance(hero.global_position)
	if distance < BLINK_WITHIN and _blink_left <= 0.0:
		_blink(hero)
		return true
	face(hero.global_position)
	if distance > STAND + 1.0:
		walk_to(hero.global_position)
		keep_clip(data.anim_walk)
		return true
	velocity.x = 0.0
	velocity.z = 0.0
	if skill_cooldown > 0.0:
		keep_clip(&"general/Idle_A")
		return true
	start_skill(&"spell")
	_mark = hero.global_position
	_struck = false
	warn_circle(&"frost_spell", _mark, SPELL_RADIUS, SPELL_WARNING)
	play_anim(&"ranged/Ranged_Magic_Spellcasting", 1.3)
	_start_charge()
	return true


func _blink(hero: Node3D) -> void:
	_blink_left = BLINK_COOLDOWN
	var away := global_position - hero.global_position
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else -_facing()
	var spot := global_position + away * BLINK_DISTANCE
	if _has_navmesh():
		spot = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, spot)
	_vanish_burst(global_position)
	global_position = spot
	velocity = Vector3.ZERO
	_vanish_burst(spot)


func _vanish_burst(at: Vector3) -> void:
	var holder := get_parent()
	Fx.flash(holder, at + Vector3.UP, Fx.FROST, 2.6, 0.3)
	Fx.ring(holder, at, 1.4, Fx.FROST, 0.35)
	Fx.shards(holder, at + Vector3.UP, 8, 1.4, 0.3, 0.45)


## A ball of light swelling over the staff while the spell is called.
func _start_charge() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	_charge = MeshInstance3D.new()
	_charge.mesh = ball
	_charge.material_override = Fx.glow_material(Color(0.3, 0.75, 1.0, 0.75))
	_charge.position = Vector3(-0.45, 2.3, 0.25)
	_charge.scale = Vector3.ONE * 0.1
	add_child(_charge)
	_charge.create_tween().tween_property(_charge, "scale", Vector3.ONE * 0.75, SPELL_WARNING)


func _end_charge() -> void:
	if _charge != null:
		_charge.queue_free()
		_charge = null


func _tick_skill(_delta: float) -> void:
	if not _struck and skill_time >= SPELL_WARNING:
		_struck = true
		_end_charge()
		play_anim(&"ranged/Ranged_Magic_Shoot")
		var holder := get_parent()
		Fx.spikes(holder, _mark, 0.35, 3, 2.2)
		Fx.spikes(holder, _mark, SPELL_RADIUS * 0.8, 9, 1.2, 0.05)
		Fx.ring(holder, _mark, SPELL_RADIUS * 1.2, Fx.FROST)
		Fx.cracks(holder, _mark, SPELL_RADIUS)
		Fx.flash(holder, _mark + Vector3.UP, Fx.FROST, 3.5)
		if strike_hero(_mark, SPELL_RADIUS, SPELL_DAMAGE, 0.0):
			slow_hero(SPELL_SLOW, SPELL_SLOW_SECONDS)
	if skill_time >= SPELL_WARNING + 0.6:
		end_skill(SPELL_COOLDOWN)


func _on_skill_cancelled() -> void:
	_end_charge()


## A shard of ice that hits its structure when it gets there.
func _execute_attack_action() -> void:
	var target := current_target
	if target == null or not is_instance_valid(target) or not _is_target_valid(target):
		return
	play_anim(&"ranged/Ranged_Magic_Shoot")
	var from := global_position + Vector3.UP * 1.6
	var to := _get_attack_point(target) + Vector3.UP
	var bolt := MeshInstance3D.new()
	bolt.mesh = Fx.spike_mesh()
	bolt.material_override = Fx.ice_material()
	get_parent().add_child(bolt)
	bolt.global_position = from
	# The crystal stands along Y: tipped to point where it flies.
	bolt.global_basis = Basis(Quaternion(Vector3.UP, (to - from).normalized())).scaled_local(Vector3(0.3, 0.9, 0.3))
	var info := DamageInfo.new(hit_damage(), data.damage_type, self, 0.0, _facing())
	var holder := get_parent()
	var tween := bolt.create_tween()
	tween.tween_property(bolt, "global_position", to, BOLT_SECONDS)
	tween.tween_callback(func() -> void:
		Fx.shards(holder, to, 6, 0.9, 0.22, 0.4)
		if is_instance_valid(target) and target.has_method(&"take_damage"):
			target.take_damage(info)
		bolt.queue_free())
