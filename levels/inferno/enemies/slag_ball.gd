extends Enemy
## The cinder beetle's ball of slag. It is an Enemy so the commander's blows reach it; it takes no
## harm from them and towers leave it be. Pushed, it goes where the beetle puts it; struck, it rolls
## away from the commander and bowls over the demons in its path.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const SIZE := 1.25
const KICK_SPEED := 11.0
const KICK_TIME := 1.5
const KICK_DAMAGE := 90.0
## It bursts after bowling over this many.
## A force f slides a demon about 4f - 0.8 metres: this one a couple.
const KICK_PUSH := 0.8
const KICK_HITS := 5
const BURST_RADIUS := 2.4
## Seconds it smoulders with nobody pushing before it falls apart.
const COOLS := 3.0

var owner_unit: Node
var _kicker: Variant = null
var kicked := false
var _way := Vector3.ZERO
var _time := 0.0
var _idle := 0.0
var _struck: Array = []
var _core: Node3D


func _ready() -> void:
	super()
	spawn_grace = false
	is_in_spawn_zone = false
	_core = Node3D.new()
	_core.position.y = SIZE * 0.5
	$Model.add_child(_core)
	var rock := MeshInstance3D.new()
	rock.mesh = Fx.rock_mesh()
	rock.material_override = Fx.stone_material()
	rock.scale = Vector3.ONE * SIZE
	_core.add_child(rock)
	# Molten lumps showing through the crust.
	for i in 9:
		var seam := MeshInstance3D.new()
		seam.mesh = Fx.rock_mesh()
		seam.material_override = Fx.Cave.glow_material(Color(1.0, 0.45, 0.08), false)
		var out := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
		seam.position = out * SIZE * 0.4
		seam.scale = Vector3.ONE * SIZE * randf_range(0.18, 0.3)
		_core.add_child(seam)
	var sparks := Fx.rising(SIZE * 0.5, 10)
	_core.add_child(sparks)
	# A thing the beetle made, not a unit left over from a wave: it never wears the straggler outline.
	for part in _core.find_children("*", "GeometryInstance3D", true, false):
		part.set_meta(UnitMarkers.NO_OUTLINE_META, true)


func grow(seconds: float) -> void:
	$Model.scale = Vector3.ONE * 0.1
	create_tween().tween_property($Model, "scale", Vector3.ONE, seconds)


func is_hidden_from_towers() -> bool:
	return true


# Only the beetle and a blow from the commander move it.
func apply_knockback(_force_vector: Vector3) -> void:
	pass


func apply_displacement(_direction: Vector3, _distance: float) -> void:
	pass


func apply_stun(_duration: float) -> bool:
	return false


func can_be_culled() -> bool:
	return false


func can_be_recycled() -> bool:
	return false


func mark_straggler() -> void:
	pass


func enter_frenzy() -> void:
	pass


## Rolled along by the beetle to at.
func ride(at: Vector3, moving: Vector3, delta: float) -> void:
	_idle = 0.0
	global_position = Vector3(at.x, global_position.y, at.z)
	_roll(moving, delta)


func _roll(moving: Vector3, delta: float) -> void:
	var speed := moving.length()
	if speed < 0.05:
		return
	_core.rotate(Vector3.UP.cross(moving / speed), speed * delta / (SIZE * scale.x * 0.5))


func take_damage(damage_input: Variant, _type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var info := damage_input as DamageInfo
	if net_link != null:
		return net_link.send_hit(info)
	if info != null and info.is_from_commander() and not info.is_dot and not kicked and not is_dead:
		var away: Vector3 = global_position - info.source.global_position
		away.y = 0.0
		_kicker = info.source
		kick(away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD)
	return 0


## Whose blow set it off: what it does counts as that commander's.
func _by() -> Node:
	return _kicker if is_instance_valid(_kicker) else get_tree().get_first_node_in_group(&"commander")


func kick(way: Vector3) -> void:
	kicked = true
	_way = way
	_time = 0.0
	if owner_unit != null and is_instance_valid(owner_unit):
		owner_unit.lost_ball()
	EventBus.sfx_requested.emit(&"inf_ball_kick", global_position, -1)
	EventBus.screen_shake_requested.emit(0.15, &"inferno_ball")
	Fx.flash(get_parent(), global_position + Vector3.UP * 0.7, Fx.GOLD, 2.0)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	if not kicked:
		_idle += delta
		if _idle >= COOLS:
			crumble()
		return
	_time += delta
	var blocked := move_and_collide(_way * KICK_SPEED * delta, true)
	global_position += _way * KICK_SPEED * delta
	_roll(_way * KICK_SPEED, delta)
	if fmod(_time, 0.12) < delta:
		Fx.fire_floor(get_parent(), global_position, 0.5, 1.2)
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy == self or enemy.is_dead or enemy in _struck:
			continue
		var gap := enemy.global_position - global_position
		gap.y = 0.0
		if gap.length() > SIZE * scale.x * 0.5 + 0.7:
			continue
		_struck.append(enemy)
		var source := _by()
		enemy.take_damage(DamageInfo.new(roundi(KICK_DAMAGE * wave_hp_mult), Enums.DamageType.PHYSICAL, source, KICK_PUSH, _way))
		Fx.embers(get_parent(), enemy.global_position + Vector3.UP * 0.6, 8, 4.0)
	var wall := blocked != null and not (blocked.get_collider() is Enemy) and absf(blocked.get_normal().y) < 0.5
	if _time >= KICK_TIME or _struck.size() >= KICK_HITS or wall:
		_burst()


func blow_on(target: Node3D, damage: int) -> void:
	if is_dead:
		return
	if target.has_method(&"take_damage"):
		target.take_damage(DamageInfo.new(damage, Enums.DamageType.PHYSICAL, owner_unit))
	_burst()


func _burst() -> void:
	var wide := BURST_RADIUS * scale.x
	Fx.blast(get_parent(), global_position, wide)
	Fx.rocks(get_parent(), global_position + Vector3.UP * 0.6, 9, 2.6, 0.32, global_position.y)
	if kicked:
		var source := _by()
		for node in get_tree().get_nodes_in_group(&"enemy"):
			var enemy := node as Enemy
			if enemy != null and enemy != self and not enemy.is_dead \
					and Vector2(enemy.global_position.x - global_position.x, enemy.global_position.z - global_position.z).length() <= wide:
				enemy.take_damage(DamageInfo.new(roundi(KICK_DAMAGE * 0.6 * wave_hp_mult), Enums.DamageType.PHYSICAL, source))
	EventBus.sfx_requested.emit(&"inf_blast", global_position, -1)
	EventBus.screen_shake_requested.emit(0.25, &"inferno_ball")
	_gone()


## Falls apart with no blast.
func crumble() -> void:
	if is_dead:
		return
	Fx.rocks(get_parent(), global_position + Vector3.UP * 0.5, 7, 1.2, 0.3, global_position.y)
	Fx.dust(get_parent(), global_position, 1.0, 8)
	_gone()


## The end of a co-op client's copy; the blast comes from the server.
func fall_here() -> void:
	queue_free()


func _gone() -> void:
	is_dead = true
	remove_from_group(&"enemy")
	collision_layer = 0
	collision_mask = 0
	queue_free()
