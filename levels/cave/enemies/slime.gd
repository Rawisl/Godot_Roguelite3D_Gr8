extends "res://levels/cave/enemies/cave_enemy.gd"
## Frost slime, in three sizes: killed, a big one bursts and two of the next size down hop out of
## it, faster than it was. The big one also leaves a puddle of ice where it fell. The children count
## for the wave. A big elite that is hurt swallows small allies near it and heals; killed, it lets them out again.

const FrostPool := preload("res://levels/cave/enemies/frost_pool.gd")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const CHILDREN := 2
## Metres from the spot their parent fell to where each child lands.
const SPLIT_STEP := 1.3
const HOP_SECONDS := 0.55
const HOP_HEIGHT := 1.0

## What this size splits into; null for the smallest.
@export var child_scene: PackedScene
@export var leaves_pool := false

const SWALLOW := &"swallow"
## Slides a victim over the floor to its mouth.
const PULL_SHARE := 0.8
## With nobody to swallow it looks again this much later, in game seconds.
const LOOK_AGAIN := 0.5

var _landing := Vector3.ZERO
var _victim: Enemy
## The scenes of the allies inside.
var _swallowed: Array[PackedScene] = []

static var _slime_data_defaults: FrostSlimeData


## This unit's numbers, from its data (FrostSlimeData). The defaults when the data is of another kind,
## as in a preview or a test.
func _slime_data() -> FrostSlimeData:
	if data is FrostSlimeData:
		return data as FrostSlimeData
	if _slime_data_defaults == null:
		_slime_data_defaults = FrostSlimeData.new()
	return _slime_data_defaults


## Finds the victim as well, so the field is searched once for both.
func _may_use_skill() -> bool:
	if not leaves_pool or not has_elite_skill() or is_ally or _swallowed.size() >= _slime_data().swallow_max \
			or health.hp >= health.max_hp * _slime_data().swallow_below_hp:
		return false
	_victim = _nearest_victim()
	if _victim == null:
		skill_cooldown = LOOK_AGAIN
	return _victim != null


func _try_skill() -> void:
	start_skill(SWALLOW)
	face(_victim.global_position)
	_victim.apply_stun(_slime_data().swallow_seconds)
	var to := global_position - _victim.global_position
	to.y = 0.0
	_victim.apply_skill_slide(to * PULL_SHARE, _slime_data().swallow_seconds, true)
	Fx.stream(get_parent(), _victim.global_position + Vector3.UP * 0.6, global_position + Vector3.UP, 8.0,
			_slime_data().swallow_seconds, 22, 0.7, Fx.FROST)


## A small regular unit on its feet near by; never another slime, an elite or one with a trick of its own at its death.
func _nearest_victim() -> Enemy:
	var best: Enemy = null
	var best_distance := _slime_data().swallow_radius
	for node in get_tree().get_nodes_in_group(side_group()):
		var unit := node as Enemy
		if unit == null or unit == self or unit.get_script() == get_script() or unit.is_elite or unit.is_boss() \
				or unit.is_dead or unit.is_reviving or unit.spawn_grace or unit.in_hazard_room != in_hazard_room \
				or unit.has_death_trick() or unit.scene_file_path.is_empty() or not unit.can_be_culled():
			continue
		if unit.data == null or unit.data.move_speed <= 0.0 or unit.data.is_flying or unit.knockback_immune \
				or unit.health.max_hp > health.max_hp / 2:
			continue
		var distance := flat_distance(unit.global_position)
		if distance <= best_distance:
			best = unit
			best_distance = distance
	return best


func _tick_swallow() -> void:
	var share := clampf(skill_time / _slime_data().swallow_seconds, 0.0, 1.0)
	# It opens wide, then gulps.
	(get_node(^"Model") as Node3D).scale = Vector3(1.0 + 0.2 * share, 1.0 - 0.25 * share, 1.0 + 0.2 * share)
	if share < 1.0:
		return
	_gulp()
	end_skill(_slime_data().swallow_cooldown)


func _gulp() -> void:
	var model := get_node(^"Model") as Node3D
	model.scale = Vector3(0.85, 1.3, 0.85)
	model.create_tween().tween_property(model, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC) \
			.set_ease(Tween.EASE_OUT)
	# Killed meanwhile, or gone too far.
	if not is_instance_valid(_victim) or _victim.is_dead or flat_distance(_victim.global_position) > _slime_data().swallow_radius:
		_victim = null
		return
	var scene := load(_victim.scene_file_path) as PackedScene
	if _victim.cull(&"SWALLOWED"):
		_swallowed.append(scene)
		health.heal(roundi(health.max_hp * _slime_data().swallow_heal))
		Fx.ring(get_parent(), global_position, 2.4, Fx.FROST, 0.35)
		Fx.cloud(get_parent(), global_position + Vector3.UP, 1.1, 14, 0.9, Fx.FROST)
	_victim = null


## The allies it swallowed, on their feet again round where it fell, as fresh as they came.
func _release_swallowed() -> Array[Enemy]:
	var freed: Array[Enemy] = []
	if get_parent() == null:
		return freed
	for i in _swallowed.size():
		var unit := make_offspring(_swallowed[i])
		var way := _facing().rotated(Vector3.UP, PI * i)
		unit.position = position + way * SPLIT_STEP
		freed.append(unit)
	_swallowed.clear()
	return freed


func _on_died() -> void:
	if is_dead or is_reviving:
		return
	# Counted before the parent is, or the wave could read as cleared in between.
	var children := _make_children()
	var freed := _release_swallowed()
	super()
	var holder := get_parent()
	for child in children + freed:
		holder.add_child.call_deferred(child)
	if not children.is_empty():
		# No body left lying over the children: it is them now.
		(get_node(^"Model") as Node3D).visible = false
		_burst(holder)
	if leaves_pool and not cleansed:
		var pool := FrostPool.new()
		pool.position = position
		pool.radius *= skill_size_mult()
		holder.add_child.call_deferred(pool)


func _make_children() -> Array[Enemy]:
	var children: Array[Enemy] = []
	if child_scene == null or cleansed or get_parent() == null:
		return children
	var side := _facing().cross(Vector3.UP).normalized()
	for i in CHILDREN:
		var child := make_offspring(child_scene)
		child.call(&"be_born", global_position + side * SPLIT_STEP * (1.0 if i == 0 else -1.0))
		children.append(child)
	return children


func has_death_trick() -> bool:
	return child_scene != null or super()


## Hops out of the burst parent to landing (world space).
func be_born(landing: Vector3) -> void:
	_landing = landing
	start_skill(&"born")


func _tick_skill(delta: float) -> void:
	if skill == SWALLOW:
		_tick_swallow()
		return
	if skill_time < HOP_SECONDS:
		if anim_player != null and anim_player.current_animation != &"Spring_Leap":
			play_anim(&"Spring_Leap", 1.8 / HOP_SECONDS)
		glide_to(_landing, HOP_SECONDS - skill_time, delta)
		set_model_height(sin(PI * skill_time / HOP_SECONDS) * HOP_HEIGHT)
		return
	set_model_height(0.0)
	end_skill(0.0)


## Nothing pushes or stuns it mid-hop.
func _ignores_knockback() -> bool:
	return skill == &"born" or super()


func apply_stun(duration: float) -> bool:
	return false if skill == &"born" else super(duration)


func _on_skill_cancelled() -> void:
	set_model_height(0.0)
	if skill == SWALLOW:
		(get_node(^"Model") as Node3D).scale = Vector3.ONE
		_victim = null


## The slime coming apart into shards of ice.
func _burst(holder: Node) -> void:
	var size := data.agent_radius
	var at := global_position + Vector3.UP * size
	Fx.flash(holder, at, Fx.FROST, 3.2 * size, 0.3)
	Fx.ring(holder, global_position, 2.2 * size, Fx.PALE)
	Fx.shards(holder, at, roundi(8 + 8 * size), 2.2 * size, 0.42 * size, 0.6)
	Fx.cloud(holder, at, size, 10, size, Fx.FROST)
