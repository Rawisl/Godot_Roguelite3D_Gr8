extends "res://levels/cave/enemies/cave_enemy.gd"
## Frost slime, in three sizes: killed, a big one bursts and two of the next size down hop out of
## it, faster than it was. The big one also leaves a puddle of ice where it fell. The children count
## for the wave.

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

var _landing := Vector3.ZERO


func _on_died() -> void:
	if is_dead or is_reviving:
		return
	# Counted before the parent is, or the wave could read as cleared in between.
	var children := _make_children()
	super()
	var holder := get_parent()
	for child in children:
		holder.add_child.call_deferred(child)
	if not children.is_empty():
		# No body left lying over the children: it is them now.
		(get_node(^"Model") as Node3D).visible = false
		_burst(holder)
	if leaves_pool and not cleansed:
		var pool := FrostPool.new()
		pool.position = Vector3(position.x, position.y, position.z)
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


## The slime coming apart into shards of ice.
func _burst(holder: Node) -> void:
	var size := data.agent_radius
	var at := global_position + Vector3.UP * size
	Fx.flash(holder, at, Fx.FROST, 3.2 * size, 0.3)
	Fx.ring(holder, global_position, 2.2 * size, Fx.PALE)
	Fx.shards(holder, at, roundi(8 + 8 * size), 2.2 * size, 0.42 * size, 0.6)
	Fx.cloud(holder, at, size, 10, size, Fx.FROST)
