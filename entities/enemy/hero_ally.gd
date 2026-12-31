class_name HeroAlly
extends Node3D
## Makes a unit fight for the commander for a few seconds, then lets it die: Ma Kiếm calls some up (call_up) and turns
## some of the enemy's (turn). It is a child of the unit. It puts the unit on the commander's side (BattleSide), lays
## the black green of that side over it with a ring on the ground that runs down with its time, and at the end drains
## its HP and, once armed (arm), blows it up among its foes. The unit fights with its own moves; enemies go for it as
## they do for the commander. One whose commander is gone melts (melt): back into the pool, with no blast.
## In a co-op run the other players see it as a picture (show_copy): the pool, the rise, the swell and the blast, on a
## unit that is on no side and hurts nobody (CoopHostCopies).

## Seconds the unit's HP takes to run out once its time is up; it swells and lights up over them.
const DRAIN_TIME := 0.5
## Seconds the pool under it takes to spread, and a unit called up to rise out of it.
const RISE_TIME := 0.45
## Seconds between two looks for a nearer foe, while it is not mid-attack.
const LOOK_EVERY := 0.4
## How much faster than its kind an ally runs.
const HASTE := 1.4
## How much bigger it has grown when it blows up.
const SWELLS := 0.18
## Seconds after it fell that a picture is cleared away, if its death has not done that.
const WRECK_TIME := 4.0
## The pool's radius over the unit's own.
const POOL_SIZE := 1.9
const LOOK := preload("res://art/materials/enemy_ally.tres")
const SPRAY := preload("res://art/vfx/demon_sword/demon_spray.tscn")

var unit: Enemy
var seconds := 5.0
## Game seconds the unit has left.
var left := 5.0
## The pool under it, drawn by AllyPools: its radius in metres and a number of its own.
var pool_radius := 0.9
var own := 0.0
var _age := 0.0
var _rising := false
var _hp_at_end := 0.0
var _blast_radius := 0.0
var _blast_mult := 0.0
var _model_scale := Vector3.ONE
var _look_again := 0.0
## How full of light it is, about to blow up.
var _swollen := 0.0
## Seconds it has been melting, below 0 while it is not; and what it had when it began.
var _melt_time := -1.0
var _melt_depth := 0.0
var _melt_pool := 1.0
var _melt_swollen := 0.0
## Only the picture of a unit that fights on another player's machine.
var drawn_only := false


## Adds a unit that is not in the tree yet to holder, at a place on the ground, as an ally: it rises out of the
## ground and fights for seconds. Its damage is set by whoever makes it (Enemy.set_ally_damage).
static func call_up(new_unit: Enemy, holder: Node, at: Vector3, yaw: float, for_seconds: float) -> HeroAlly:
	new_unit.is_ally = true
	new_unit.spawn_grace = false
	new_unit.is_in_spawn_zone = false
	new_unit.reward_scale = Vector4.ZERO
	new_unit.position = at
	new_unit.rotation.y = yaw
	holder.add_child(new_unit)
	return _join(new_unit, for_seconds, true)


## Turns an enemy that is alive on the field. It counts as killed by the commander first. Null when it cannot turn:
## a boss, one that is dying or not out yet, one that already fights for the commander, one that is the server's (co-op). damage_mult is over the wave's HP
## factor, as for those called up.
static func turn(enemy: Enemy, for_seconds: float, damage_mult: float) -> HeroAlly:
	if not can_turn(enemy):
		return null
	var waves := enemy.get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves != null:
		waves.forget_unit(enemy)
	enemy.be_counted_as_kill()
	enemy.is_ally = true
	enemy.reward_scale = Vector4.ZERO
	enemy.shake_off_effects()
	enemy.remove_from_group(&"enemy")
	enemy.add_to_group(BattleSide.ALLY_GROUP)
	enemy.set_ally_damage(enemy.wave_hp_mult * damage_mult)
	enemy.set_target(null)
	return _join(enemy, for_seconds, false)


## The picture of another player's unit, in the tree already: age seconds since it came up there.
static func show_copy(new_unit: Enemy, for_seconds: float, age: float) -> HeroAlly:
	var ally := HeroAlly.new()
	ally.name = "HeroAlly"
	ally.unit = new_unit
	ally.seconds = for_seconds
	ally.left = for_seconds - age
	ally.drawn_only = true
	ally._age = age
	ally._rising = age < RISE_TIME
	new_unit.add_child(ally)
	return ally


## Lets it blow up when its time is over, unless it was struck down before. Every foe within radius metres of its body
## takes mult times the damage of one of its blows.
func arm(radius: float, mult: float) -> void:
	_blast_radius = radius
	_blast_mult = mult


## Falls now, with no blast: nothing is heard of it any more.
func fall_quietly() -> void:
	_blast_radius = 0.0
	unit.fall_as_ally()


## Its commander is gone: whatever it is doing is cut as when it falls, then it sinks back into its pool and is taken
## away. No blast. It asks nothing of who called it up.
func melt() -> void:
	if _melt_time >= 0.0 or unit.is_dead:
		return
	# Read before it falls: a dead one has no pool.
	_melt_pool = pool_spread()
	_melt_swollen = _swollen
	_blast_radius = 0.0
	_rising = false
	unit.melts_away = true
	unit.fall_as_ally()
	_let_go()
	# Read after it fell: what was up in the air has landed.
	var model := unit.get_node_or_null(^"Model") as Node3D
	_melt_depth = model.position.y if model != null else 0.0
	_melt_time = 0.0
	set_physics_process(true)


static func can_turn(enemy: Enemy) -> bool:
	return enemy != null and is_instance_valid(enemy) and enemy.net_link == null and enemy.is_inside_tree() and not enemy.is_boss() \
			and not enemy.is_in_group(&"boss") and not enemy.is_ally and enemy.can_be_targeted() \
			and enemy.data != null and enemy.can_change_sides() and not enemy.is_fuse_lit()


static func _join(new_unit: Enemy, for_seconds: float, rises: bool) -> HeroAlly:
	var ally := HeroAlly.new()
	ally.name = "HeroAlly"
	ally.unit = new_unit
	ally.seconds = for_seconds
	ally.left = for_seconds
	ally._rising = rises
	new_unit.add_child(ally)
	return ally


func _ready() -> void:
	# Before the unit's own tick, so it never runs with a target that is gone.
	process_physics_priority = -1
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	if drawn_only:
		_stand_apart()
	else:
		_join_side()
	_dress()
	_lay_pool()
	if _age < RISE_TIME:
		_spray()
	if not drawn_only:
		if unit.current_state != Enums.EnemyState.ADVANCE:
			unit.change_state(Enums.EnemyState.ADVANCE)
		unit.pick_foe()
	if _rising:
		_sink(1.0 - clampf(_age / RISE_TIME, 0.0, 1.0))


## On the commander's side: enemies go for it, and their blows find it.
func _join_side() -> void:
	Enemy.allies.append(unit)
	unit.collision_layer = 0
	var hurt_box := unit.get_node_or_null(^"HurtBox") as Area3D
	if hurt_box != null:
		hurt_box.collision_layer = HitboxQuery.COMMANDER_HURT_LAYER
	unit.join_hero_side()


## A picture: nothing finds it and it finds nothing.
func _stand_apart() -> void:
	for node: Node in [unit] + unit.find_children("*", "CollisionObject3D", true, false):
		var body := node as CollisionObject3D
		body.collision_layer = 0
		body.collision_mask = 0


func _exit_tree() -> void:
	Enemy.allies.erase(unit)
	_let_go()


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(unit)
	_age += delta
	if _melt_time >= 0.0:
		_melt(delta)
		return
	if unit.is_dead:
		_end()
		return
	if _rising:
		_sink(1.0 - clampf(_age / RISE_TIME, 0.0, 1.0))
	if not drawn_only:
		_look_for_foes(delta)
	left -= delta
	if left <= 0.0:
		_drain(delta)
		if unit.is_dead:
			_end()


func _look_for_foes(delta: float) -> void:
	_look_again -= delta
	if is_instance_valid(unit.current_target) and not unit.is_foe_alive(unit.current_target):
		unit.pick_foe()
	elif _look_again <= 0.0 and not unit.is_in_attack_state():
		_look_again = LOOK_EVERY
		unit.pick_foe()


func _end() -> void:
	set_physics_process(false)
	_let_go()
	if left <= 0.0 and _blast_radius > 0.0:
		_blow_up()
	# A wagon or a hull leaves its wreck for the run to clear, and a picture is no part of the run.
	if drawn_only:
		get_tree().create_timer(WRECK_TIME).timeout.connect(unit.queue_free)


## Its time is up: the HP runs out and it falls.
func _drain(delta: float) -> void:
	if _hp_at_end <= 0.0:
		_hp_at_end = maxf(1.0, unit.health.get_precise_hp())
		var model := unit.get_node_or_null(^"Model") as Node3D
		if model != null:
			_model_scale = model.scale
	var next := unit.health.get_precise_hp() - _hp_at_end * delta / DRAIN_TIME
	if next <= 0.0:
		unit.fall_as_ally()
	else:
		unit.drain_to(next)
		if _blast_radius > 0.0:
			_swell(1.0 - next / _hp_at_end)


## One step down into the pool, which draws in under it.
func _melt(delta: float) -> void:
	_melt_time += delta
	var share := clampf(_melt_time / RISE_TIME, 0.0, 1.0)
	if _melt_swollen > 0.0:
		_swell(_melt_swollen * (1.0 - share))
	var model := unit.get_node_or_null(^"Model") as Node3D
	if model != null:
		model.position.y = lerpf(_melt_depth, -unit.head_height(), share * share)
	if share >= 1.0:
		set_physics_process(false)
		unit.queue_free()


## After it fell, so nobody it hurts turns on it. Counts as its blows do: for the commander.
func _blow_up() -> void:
	var reach := _blast_radius + (unit.data.agent_radius if unit.data != null else 0.0)
	if not drawn_only:
		_strike(reach)
	AllyPools.blow_up(self, reach)
	var model := unit.get_node_or_null(^"Model") as Node3D
	if model != null:
		model.hide()


func _strike(reach: float) -> void:
	var info := DamageInfo.new(roundi(unit.scaled_damage * _blast_mult), unit.data.damage_type if unit.data != null else Enums.DamageType.PHYSICAL, unit)
	info.is_area = true
	info.is_weapon_effect = true
	for foe in SkillGeometry.enemies_in_circle(unit, unit.global_position, reach, SkillData.DEFAULT_HIT_HEIGHT, &"ally_blast"):
		foe.call(&"take_damage", info)


## Whether this player hears it: their own always, another player's only from near.
func is_heard() -> bool:
	if not drawn_only:
		return true
	var me := get_tree().get_first_node_in_group(&"commander") as Node3D
	return me != null and me.global_position.distance_to(unit.global_position) < SkillActor.EARSHOT


#region Look
## It grows and fills with light, share from 0 to 1.
func _swell(share: float) -> void:
	_swollen = share
	var model := unit.get_node_or_null(^"Model") as Node3D
	if model != null:
		model.scale = _model_scale * (1.0 + SWELLS * share * share)
	for mesh: GeometryInstance3D in HitReactionManager.body_meshes(unit):
		ShaderParams.set_param(mesh, &"ally_fuse", share)


func _dress() -> void:
	for mesh: GeometryInstance3D in HitReactionManager.body_meshes(unit):
		# A toon material lays the look on by itself; over any other it is drawn a second time.
		var toon := _is_toon(mesh)
		UnitMarkers.dye(mesh, null if toon else LOOK)
		if toon:
			ShaderParams.set_param(mesh, &"is_ally", true)


## True when all of a mesh is drawn with materials that know the look (toon_family.gdshaderinc).
static func _is_toon(geometry: GeometryInstance3D) -> bool:
	var materials: Array[Material] = [geometry.material_override]
	var instance := geometry as MeshInstance3D
	if geometry.material_override == null:
		if instance == null or instance.mesh == null:
			return false
		materials.clear()
		for i in instance.mesh.get_surface_count():
			materials.append(instance.get_active_material(i))
	return materials.all(func(material: Material) -> bool: return ShaderParams.declares(material, &"is_ally"))


func _lay_pool() -> void:
	pool_radius = maxf(0.7, unit.data.agent_radius * POOL_SIZE if unit.data != null else 0.9)
	own = fmod(float(unit.get_instance_id() % 997) * 0.137, 1.0)
	AllyPools.lay(self)


## How far the pool has spread, from 0 to 1.
func pool_spread() -> float:
	if _melt_time >= 0.0:
		var share := clampf(_melt_time / RISE_TIME, 0.0, 1.0)
		return _melt_pool * (1.0 - share * share)
	var ahead := 1.0 - clampf(_age / RISE_TIME, 0.0, 1.0)
	return 0.0 if unit.is_dead else 1.0 - ahead * ahead


## Share of its time that is left.
func time_share() -> float:
	return clampf(left / maxf(seconds, 0.01), 0.0, 1.0)


## Puts the model down into the pool by a share of its height; the body stays on the ground.
func _sink(share: float) -> void:
	var model := unit.get_node_or_null(^"Model") as Node3D
	if model == null:
		_rising = false
		return
	model.position.y = -unit.head_height() * share * share
	if share <= 0.0:
		model.position.y = 0.0
		_rising = false


func _spray() -> void:
	var spray := SPRAY.instantiate() as SwordSpray
	add_child(spray)
	spray.play(unit.global_position + Vector3.UP * unit.head_height() * 0.5, Vector3.UP)
#endregion


## Nobody goes on fighting a unit that is down.
func _let_go() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy != null and enemy.current_target == unit:
			enemy.set_target(null)
