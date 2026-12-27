extends Enemy
## What the demons' siege engines share: an Enemy so weapons, skills, health bars and rewards reach
## it like any unit, but driven by its own script. Nothing moves or stops it except slows.

const InfernoKit := preload("res://levels/inferno/inferno_kit.gd")
const Fx := preload("res://levels/inferno/siege_fx.gd")


func _ready() -> void:
	super()
	spawn_grace = false
	is_in_spawn_zone = false
	# A moving hull must never wedge the commander against something; the wagon shoves them aside.
	for node in get_tree().get_nodes_in_group(&"commander"):
		if node is PhysicsBody3D:
			(node as PhysicsBody3D).add_collision_exception_with(self)


func can_be_targeted() -> bool:
	return not is_dead


func apply_knockback(_force_vector: Vector3) -> void:
	pass


func apply_displacement(_direction: Vector3, _distance: float) -> void:
	pass


func apply_stun(_duration: float) -> bool:
	return false


func apply_commander_taunt(_commander_node: Node3D, _duration: float) -> void:
	pass


## A machine is where it is meant to be: the ladder that sends a wedged unit back to its spawn zone
## would carry a thrower's hit box away from the engine standing there.
func _update_stuck_ladder(_delta: float) -> void:
	pass


func can_be_culled() -> bool:
	return false


## No cull takes it, but the death of its wave's boss breaks it like a blow, with nothing paid.
func go_with_boss() -> bool:
	if is_dead:
		return false
	reward_scale = Vector4.ZERO
	_on_died()
	return true


func can_be_recycled() -> bool:
	return false


func mark_straggler() -> void:
	pass


func enter_frenzy() -> void:
	pass


## No death clip to play: break_apart() takes the engine away.
func _play_death_anim() -> void:
	pass


## Takes the engine out of the fight; whole (when there is something to see) flies to pieces.
func break_apart(whole: Node3D) -> void:
	collision_layer = 0
	$CollisionShape3D.set_deferred("disabled", true)
	$HurtBox.collision_layer = 0
	if whole != null:
		Fx.scatter(whole)
		var burst_at := global_position + Vector3.UP * 1.4
		Fx.burst(get_parent(), burst_at, Color(1.0, 0.55, 0.12), 50, 7.0, 0.22)
		Fx.burst(get_parent(), burst_at, Color(0.2, 0.16, 0.15), 30, 3.0, 0.6, 1.6, -0.5)
	var done := create_tween()
	done.tween_interval(1.4)
	done.tween_callback(queue_free)
