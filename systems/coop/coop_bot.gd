class_name CoopBot
extends Node
## Plays the local commander in tests: walks to the nearest unit, swings, and dodges some of the
## swings it sees coming. It uses the same input path as a player, so what it does is what is sent.

const REACH := 1.9
const DODGE_SHARE := 0.4

var client: CoopClient
var _dodge_in := -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	EventBus.melee_telegraph_started.connect(func(kind: StringName, _o: Vector3, _f: Vector3, _r: float, _a: float, _w: float, windup: float) -> void:
		if kind == Enemy.SWING_MARK and _dodge_in < 0.0 and _rng.randf() < DODGE_SHARE:
			_dodge_in = maxf(0.0, windup - 0.15))


func _physics_process(delta: float) -> void:
	var commander := client.commander
	if commander == null:
		queue_free()
		return
	var input: CommanderInput = commander.call(&"command_input")
	input.guided_move = Vector2.ZERO
	if commander.get(&"is_dead"):
		return
	if _dodge_in >= 0.0:
		_dodge_in -= delta
		if _dodge_in < 0.0:
			input.register_press(&"dodge")
	var target: Enemy = null
	for puppet: CoopPuppet in client.units.values():
		if target == null or puppet.enemy.global_position.distance_squared_to(commander.global_position) \
				< target.global_position.distance_squared_to(commander.global_position):
			target = puppet.enemy
	if target == null:
		return
	var way := target.global_position - commander.global_position
	way.y = 0.0
	if way.length() > REACH:
		input.guided_move = _keys_for(way.normalized())
		return
	commander.call(&"face_toward", way)
	if not commander.get(&"is_attacking") and not commander.get(&"is_dodging"):
		commander.call(&"_try_attack")


## The movement keys that walk this way under the current camera.
func _keys_for(way: Vector3) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector2.ZERO
	var right := Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z).normalized()
	var forward := Vector3(-camera.global_basis.z.x, 0.0, -camera.global_basis.z.z).normalized()
	return Vector2(way.dot(right), -way.dot(forward))
