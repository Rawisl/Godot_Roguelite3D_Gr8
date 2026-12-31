class_name PassiveStuckSwords
extends PassivePart
## The ghost swords of the Spirit Swords card. One comes together in the air over the enemy, dives in turning on itself and stands
## there quivering; each new one jars those already in. To burst they are torn out, whirl round the enemy with their points on it and
## stab through it from all sides at once. With nothing done they fall over and fade. All of them are one draw call.

const GHOST := preload("res://art/materials/passive_spirit_sword.tres")
## Seconds a ghost sword takes to dive in, how long it quivers, and how long it takes to break up.
const DIVE_TIME := 0.12
const QUIVER_TIME := 0.5
const BREAK_TIME := 0.3
## Share of burst_time for the pulling out and the whirl; the stab takes the rest.
const WHIRL := 0.74
enum Sword { STUCK, BURSTING, FALLING }

@export var length := 1.8
## Seconds from the last sword in to the stab home.
@export var burst_time := 0.26

## {enemy (untyped: may be freed), local (where it sits in the enemy), world (where it was when it came loose), state (Sword), age,
## quiver (seconds since it was last jarred), way (which way it shakes), nth, seed}.
var _swords: Array[Dictionary] = []


## Sticks the index-th ghost sword in enemy.
func stick(enemy: Node3D, index: int) -> void:
	for sword in _swords:
		if int(sword.state) == Sword.STUCK and is_instance_valid(sword.enemy) and sword.enemy == enemy:
			sword.quiver = 0.12
	_swords.append({"enemy": enemy, "local": _stuck_at(index), "world": enemy.global_transform * _stuck_at(index), "state": Sword.STUCK,
			"age": 0.0, "quiver": -DIVE_TIME, "nth": index, "seed": 0.31 * index})


## The swords of a sheaf lean out of the body, points in its middle, hilts up and out where they are seen.
func _stuck_at(index: int) -> Transform3D:
	var turn := TAU * index / 3.0 + 0.5
	var lean := Basis(Vector3(cos(turn), 0.0, -sin(turn)), -2.5 + 0.14 * index)
	return Transform3D(lean.scaled_local(Vector3.ONE * length), Vector3.UP * 0.95 - lean.y * length)


func burst(enemy: Node3D) -> void:
	_loosen(enemy, Sword.BURSTING)


## The swords fall out with nothing done. enemy may have been freed already.
func drop(enemy: Variant) -> void:
	if is_instance_valid(enemy):
		_loosen(enemy, Sword.FALLING)


func clear() -> void:
	pass  # They fall out by themselves (drop), and need no commander for it.


func _loosen(enemy: Node3D, state: Sword) -> void:
	var nth := 0
	for sword in _swords:
		if int(sword.state) != Sword.STUCK or not is_instance_valid(sword.enemy) or sword.enemy != enemy:
			continue
		# The last one may not be in yet: it goes on from where it is.
		sword.depth = _dive(sword)
		sword.state = state
		sword.age = 0.0
		sword.nth = nth
		nth += 1


## Metres short of its place while it dives in; a little too deep as it lands.
func _dive(sword: Dictionary) -> float:
	var share := float(sword.age) / DIVE_TIME
	if share < 1.0:
		return 1.7 * (1.0 - share * share)
	var after := float(sword.age) - DIVE_TIME
	return -0.16 * exp(-after * 14.0) * cos(after * 34.0)


func tick(delta: float) -> void:
	if _swords.is_empty():
		if _batch != null:
			super.clear()
		return
	_begin(PassiveShapes.sword(), GHOST)
	for i in range(_swords.size() - 1, -1, -1):
		var sword := _swords[i]
		sword.age = float(sword.age) + delta
		sword.quiver = float(sword.quiver) + delta
		# Untyped: the enemy may have been freed since; its swords then fall where they were.
		var enemy = sword.enemy
		var there: bool = is_instance_valid(enemy) and enemy.is_inside_tree()
		if there and int(sword.state) != Sword.FALLING:
			sword.world = enemy.global_transform * (sword.local as Transform3D)
		elif int(sword.state) == Sword.STUCK:
			sword.state = Sword.FALLING
			sword.age = 0.0
		var stays := true
		match int(sword.state):
			Sword.STUCK:
				_stand(sword)
			Sword.BURSTING:
				stays = _stab(sword)
			Sword.FALLING:
				stays = _fall(sword)
		if not stays:
			_swords.remove_at(i)
	_batch.finish()


func _stand(sword: Dictionary) -> void:
	var place: Transform3D = sword.world
	var way := place.basis.y.normalized()
	var share := clampf(float(sword.age) / DIVE_TIME, 0.0, 1.0)
	var shaken := maxf(float(sword.quiver), 0.0)
	var quiver := 0.2 * exp(-shaken * 9.0) * sin(shaken * 46.0) if shaken < QUIVER_TIME else 0.0
	# It shakes about its point, and the hilt never hangs quite still.
	quiver += 0.03 * sin(props.clock * 2.6 + float(sword.seed) * 9.0) * share
	var point := place.origin + way * length
	var shake := Basis(place.basis.x.normalized(), quiver)
	var pose := shake * place.basis * Basis(Vector3.UP, (1.0 - share) * 9.0)
	var turned := pose.y.normalized()
	_batch.add(Transform3D(pose, point - turned * (length + _dive(sword))), Color((1.0 - share) * 0.75, sword.seed, 0.0, 0.0))
	if share > 0.2 and share < 1.0:
		_batch.add(Transform3D(pose, point - turned * (length + _dive(sword) + 0.35)), Color(0.72, float(sword.seed) + 0.4, 0.0, 0.0))


## False once it is gone.
func _stab(sword: Dictionary) -> bool:
	var age := float(sword.age)
	var whirl := burst_time * WHIRL
	var out := clampf(age / whirl, 0.0, 1.0)
	var home := clampf((age - whirl - 0.012 * int(sword.nth)) / (burst_time - whirl), 0.0, 1.0)
	var gone := clampf((age - burst_time) / BREAK_TIME, 0.0, 1.0)
	if gone >= 1.0:
		return false
	var place: Transform3D = sword.world
	var middle := place.origin + place.basis.y.normalized() * length
	# Out and round, from a slow start to a rush, until it hangs level with its point on the body.
	var turn := Basis(Vector3.UP, 2.6 * out * out)
	var from := (turn * place.basis.orthonormalized()).get_rotation_quaternion()
	var way := turn * place.basis.y.normalized()
	var level := Vector3(way.x, -0.28, way.z).normalized()
	var pose := Basis(Quaternion(way, level).slerp(Quaternion.IDENTITY, 1.0 - smoothstep(0.0, 1.0, out)) * from)
	var off := lerpf(float(sword.get("depth", 0.0)), 0.95, 1.0 - pow(1.0 - out, 2.0)) - 2.1 * home * home
	var big := length * (1.0 + 0.25 * out)
	pose = pose * Basis(Vector3.UP, 5.0 * out + 10.0 * home)
	_batch.add(Transform3D(pose.scaled_local(Vector3.ONE * big), middle - pose.y * (big + off)), Color(gone, sword.seed, 0.0, 0.0))
	if home > 0.0 and gone < 0.4:
		for k in 2:
			_batch.add(Transform3D(pose.scaled_local(Vector3.ONE * big), middle - pose.y * (big + off + 0.45 * (k + 1))),
					Color(0.5 + 0.2 * k, float(sword.seed) + 0.3 * k, 0.0, 0.0))
	return true


func _fall(sword: Dictionary) -> bool:
	var age := float(sword.age)
	var gone := clampf(age / BREAK_TIME, 0.0, 1.0)
	if gone >= 1.0:
		return false
	var place: Transform3D = sword.world
	var pose := Basis(place.basis.x.normalized(), 2.4 * age * (1.0 if int(sword.nth) % 2 == 0 else -1.0)) * place.basis
	_batch.add(Transform3D(pose, place.origin - Vector3.UP * 5.0 * age * age), Color(gone, sword.seed, 0.0, 0.0))
	return true
