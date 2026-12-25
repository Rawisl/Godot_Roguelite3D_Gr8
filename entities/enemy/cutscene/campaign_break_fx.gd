extends "res://levels/cave/enemies/break_fx.gd"
## What the campaign bosses' breaks add to the shared effect: where the boss faces and where its
## bones are, chunks to throw and puffs timed while it gathers. Each boss's own file extends this and
## also holds its clip: STYLE, BURST (seconds into the clip) and recipe() (see break_clips.gd).

const Clips := preload("res://entities/enemy/cutscene/break_clips.gd")

var _puff_wait := 0.0
var _facing := Vector3.BACK


## The way the body faces, flat; the last seen once the boss is gone, which it can be while what
## came off it still flies.
func _ahead() -> Vector3:
	if is_instance_valid(_boss) and _boss.is_inside_tree():
		var model := _boss.get_node_or_null(^"Model") as Node3D
		var ahead: Vector3 = model.global_basis.z if model != null else _boss.global_basis.z
		ahead.y = 0.0
		_facing = ahead.normalized()
	return _facing


## Its left.
func _left() -> Vector3:
	return Vector3.UP.cross(_ahead())


## A place beside the boss, in metres ahead of it, to its left and up, from this node.
func _place(ahead: float, left: float, up: float) -> Vector3:
	return (_ahead() * ahead + _left() * left) * _size + Vector3.UP * up * _size


## True every "every" seconds; the first time at once.
func _due(delta: float, every: float) -> bool:
	_puff_wait -= delta
	if _puff_wait > 0.0:
		return false
	_puff_wait = every
	return true


## Sparks thrown one way, as a jet.
func _jet(at: Vector3, way: Vector3, count: int, slow: float, fast: float, spread: float) -> void:
	_sparks(at, count, 0.12, slow, fast, spread, -12.0)
	(get_child(-1) as CPUParticles3D).direction = way


## How far into its break clip the boss is, in seconds.
func _clip_time() -> float:
	var player: AnimationPlayer = _boss.get(&"anim_player") if is_instance_valid(_boss) else null
	# Past its end once the boss has moved on to another clip.
	if player == null or not String(player.current_animation).ends_with("/Break"):
		return INF
	return player.current_animation_position


## A lump of armour or plank: a box of size metres in one colour, ready to be thrown.
func _chunk(size: Vector3, albedo: Color, metal := 0.6) -> Dictionary:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.metallic = metal
	material.roughness = 0.55
	var piece := _piece({"mesh": mesh, "material": material, "basis": Basis(),
			"longest": maxf(size.x, maxf(size.y, size.z))})
	(piece.node as Node3D).visible = false
	return piece


## Chunks of armour bursting out of at, all round.
func _scatter(count: int, at: Vector3, size: Vector3, albedo: Color, out: float, up: float, metal := 0.6) -> void:
	if lean:
		count = maxi(1, count / 2)
	for i in count:
		var piece := _chunk(size * randf_range(0.6, 1.25), albedo, metal)
		(piece.node as Node3D).position = at
		var turn := TAU * (i + randf() * 0.5) / count
		_throw(piece, Vector3(cos(turn), 0.0, sin(turn)) * out * randf_range(0.6, 1.2)
				+ Vector3.UP * up * randf_range(0.5, 1.2))
