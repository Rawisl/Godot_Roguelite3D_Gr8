class_name SiegeStake
extends Enemy
## A gate stake the Gatebreaker threw into the ground. He runs up and hammers it to split the ground
## toward the commander; break it first and he strikes at nothing.
## It is an Enemy so blows, health bars and numbers reach it; it never moves or strikes, only the
## player can break it, and it is not part of the wave.

## How deep each blow of the hammer drives it.
const SINKS := [1.1, 0.3, 0.9]
const DRIVE_TIME := 0.09
const TOPPLE_TIME := 0.35
const LIE_TIME := 0.8

## Blows of the hammer it still takes before it is all the way in.
var blows_left := 3
var _blows := 0
var _look := Node3D.new()


func _ready() -> void:
	super()
	spawn_grace = false
	_look.add_child(BossLooks.piece(BossLooks.parts(&"gatebreaker").weapon_piece, BossLooks.material(&"gatebreaker", "_parts")))
	# Quivers as it comes to rest.
	_look.rotation.z = 0.16
	create_tween().tween_property(_look, ^"rotation:z", 0.05, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	($Model as Node3D).add_child(_look)


## One blow of the hammer drives it deeper; the last one all the way.
func drive() -> void:
	if is_dead:
		return
	blows_left -= 1
	var deep := _look.position.y - float(SINKS[mini(_blows, SINKS.size() - 1)])
	_blows += 1
	_look.create_tween().tween_property(_look, ^"position:y", deep, DRIVE_TIME)
	if blows_left <= 0:
		_leave()
		var gone := create_tween()
		gone.tween_interval(LIE_TIME)
		gone.tween_property(_look, ^"position:y", deep - 1.5, 0.4)
		gone.tween_callback(queue_free)


## The look joins in _ready; a piece freed before that has to free it itself.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_look) and _look.get_parent() == null:
		_look.free()


func _physics_process(delta: float) -> void:
	if not is_dead:
		_tick_status(delta * TimeManager.arena_scale_for(self))


## The towers leave it to the player, their blasts too.
func get_untyped_resist() -> float:
	return 0.0


func get_resist(_dmg_type: Enums.DamageType) -> float:
	return 1.0


## It shakes: its boss is about to use it.
func quiver(seconds: float) -> void:
	if is_dead:
		return
	var tween := _look.create_tween()
	var rest := _look.rotation.x
	var lean := 0.12
	for i in maxi(2, roundi(seconds / 0.06)):
		tween.tween_property(_look, ^"rotation:x", rest + lean, 0.06)
		lean = -lean
	tween.tween_property(_look, ^"rotation:x", rest, 0.06)
	_puff(8, 0.9, 0.1)


## Gone with nothing paid: its boss is dead or was taken away. quiet drops it at once with nothing to
## show, for a boss leaving the tree: nothing can be added beside him then.
func crumble(quiet := false) -> void:
	if not is_dead:
		_leave()
		if not quiet:
			_topple()
	if quiet:
		queue_free()


func _on_died() -> void:
	if is_dead:
		return
	super()
	_close()
	_topple()


func _leave() -> void:
	is_dead = true
	remove_from_group(&"enemy")
	_close()
	_emit_died_without_reward()


func _close() -> void:
	collision_layer = 0
	($CollisionShape3D as CollisionShape3D).set_deferred(&"disabled", true)
	($HurtBox as Area3D).collision_layer = 0


## Falls over, lies there and sinks into the grass.
func _topple() -> void:
	_puff(12, 1.2, 0.4)
	var tween := create_tween()
	tween.tween_property(_look, ^"rotation:z", PI * 0.5, TOPPLE_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(_look, ^"position:y", 0.2, TOPPLE_TIME)
	tween.tween_interval(LIE_TIME)
	tween.tween_property(_look, ^"position:y", -0.6, 0.5)
	tween.tween_callback(queue_free)


func _puff(amount: int, size: float, height: float) -> void:
	CentipedeFlair.burst(get_parent(), global_position + Vector3.UP * height, amount, CentipedeFlair.DUST, size,
			Vector2(1.0, 3.2), Vector3(0, -2, 0), 80.0, 0.4)


## It does not walk or fight, so no blade turns it.
func can_change_sides() -> bool:
	return false


## Built, not alive: it falls where it stands.
func _flies_off() -> bool:
	return false
