extends "res://entities/enemy/cutscene/campaign_break_fx.gd"
## What the Inferno bosses' armour breaks share. Each file beside this one is one boss's: its STYLE,
## when in its clip the armour goes (BURST, as tools/art/boss_breaks.py has it), how the stage films it
## (SHOT, with the angles it may be taken from: shot_angles.gd) and what flies. Its sounds are
## tools/audio/make_inferno_break_sfx.py's.

const InfernoFx := preload("res://levels/inferno/enemies/inferno_fx.gd")

## Seconds into the break clip, this frame and the one before: to catch a moment of it going by.
var _now := 0.0
var _was := 0.0


func _process(delta: float) -> void:
	_was = _now
	var time := _clip_time()
	# Past the clip the last moment stays, so nothing of it goes off again.
	if time < INF:
		_now = time
	super(delta)


## True in the frame the clip goes past time.
func _passed(time: float) -> bool:
	return _was < time and _now >= time


## Where a point of the model's own rest pose, carried by bone, is now, from this node.
func _held(bone: String, point: Vector3) -> Vector3:
	if is_instance_valid(_skeleton) and _skeleton.is_inside_tree():
		var index := _skeleton.find_bone(bone)
		if index >= 0:
			var carried := _skeleton.get_bone_global_rest(index).affine_inverse() * point
			return _skeleton.global_transform * (_skeleton.get_bone_global_pose(index) * carried) - global_position
	return point * _size


## A steady spray of sparks, off until it is switched on, for the caller to move about.
func _spray(amount: int, size: float, way: Vector3, spread: float, slow: float, fast: float, fall: float,
		life := 0.6) -> CPUParticles3D:
	var sparks := InfernoFx.rising(0.07 * _size, maxi(1, amount / 2) if lean else amount, _color, life, size * _size)
	sparks.direction = way
	sparks.spread = spread
	sparks.initial_velocity_min = slow
	sparks.initial_velocity_max = fast
	sparks.gravity = Vector3.DOWN * fall
	sparks.local_coords = false
	sparks.emitting = false
	add_child(sparks)
	return sparks


## Tongues of flame, hidden until one is stood somewhere.
func _tongues(count: int) -> Array[MeshInstance3D]:
	var material := _glow(Color(_color, 0.8))
	var made: Array[MeshInstance3D] = []
	for i in (count / 2 + 1 if lean else count):
		var tongue := _add(_flame_mesh(), material)
		tongue.visible = false
		made.append(tongue)
	return made


## Stands a tongue at at, pointing along way, wide and tall metres of a boss of scale 1; with nothing
## left of either it is hidden.
func _burn(tongue: MeshInstance3D, at: Vector3, way: Vector3, width: float, height: float) -> void:
	tongue.visible = width > 0.02 and height > 0.02
	if not tongue.visible:
		return
	var up := way.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var flicker := 0.82 + 0.26 * sin(_time * 23.0 + float(tongue.get_index()) * 2.4)
	tongue.transform = Transform3D(Basis(side * width * _size, up * height * flicker * _size,
			side.cross(up) * width * _size), at)


## A roll of smoke at at, from this node.
func _smoke(at: Vector3, radius: float, amount: int) -> void:
	InfernoFx.dust(self, global_position + at, radius * _size, amount / 2 if lean else amount, InfernoFx.SMOKE)


## The floor splitting round at, from this node.
func _split(at: Vector3, radius: float, seconds := 2.0) -> void:
	InfernoFx.cracks(self, global_position + Vector3(at.x, 0.0, at.z), radius * _size, seconds)
