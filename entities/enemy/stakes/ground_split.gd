class_name GroundSplit
extends Node3D
## The ground breaking open in a line from a stake driven into it: a dark crack that runs out along +Z
## and slabs of earth heaved up on both sides, which sink back after a while. Looks only; whoever makes
## it says how far the crack has come.

const EARTH := preload("res://art/materials/env_dirt.tres")
const STEP := 1.0
const RISE_TIME := 0.12
const LIE_TIME := 1.3
const SINK_TIME := 0.5
const SLABS := 5

static var _slabs: Array[ArrayMesh] = []
static var _dark: ShaderMaterial

var _steps: Array[Node3D] = []
var _shown := 0
## What setup() was called with: length and width.
var size := Vector2.ZERO


func setup(length: float, width: float) -> void:
	size = Vector2(length, width)
	if _dark == null:
		# The same shader as the slabs, so nothing new compiles in a fight.
		_dark = EARTH.duplicate() as ShaderMaterial
		_dark.set_shader_parameter(&"albedo_color", Color("2a1d16"))
		for i in SLABS:
			_slabs.append(_slab(i))
	var from := Vector2.ZERO
	for i in ceili(length / STEP):
		var far := minf((i + 1) * STEP, length)
		var to := Vector2(randf_range(-0.16, 0.16) * width, far)
		# Widest where it began.
		var open := width * lerpf(0.17, 0.05, far / length)
		var step := Node3D.new()
		step.visible = false
		var crack := MeshInstance3D.new()
		crack.mesh = _crack(from, to, open)
		crack.material_override = _dark
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		step.add_child(crack)
		for side: float in [-1.0, 1.0]:
			var slab := MeshInstance3D.new()
			slab.mesh = _slabs[randi() % SLABS]
			slab.material_override = EARTH
			var size := width * randf_range(0.26, 0.4) * lerpf(1.15, 0.7, far / length)
			slab.scale = Vector3(size, size * randf_range(0.7, 1.2), size)
			slab.position = Vector3(to.x + side * width * randf_range(0.22, 0.34), 0.0, far - STEP * randf_range(0.2, 0.8))
			slab.rotation = Vector3(randf_range(-0.2, 0.2), randf() * TAU, -side * randf_range(0.35, 0.75))
			step.add_child(slab)
		add_child(step)
		_steps.append(step)
		from = to


## The crack has come this far along the line.
func reach(front: float) -> void:
	while _shown < _steps.size() and _shown * STEP <= front:
		var step := _steps[_shown]
		_shown += 1
		step.visible = true
		for slab: Node3D in step.get_children().slice(1):
			var up := slab.position.y
			slab.position.y = up - 0.8
			slab.create_tween().tween_property(slab, ^"position:y", up, RISE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		CentipedeFlair.burst(get_parent(), step.to_global(Vector3(0, 0.2, _shown * STEP)), 5, CentipedeFlair.DUST, 1.1,
				Vector2(1.0, 3.2), Vector3(0, -2, 0), 60.0, 0.4)


## No further: what has broken open lies a while, then closes.
func finish() -> void:
	var tween := create_tween()
	tween.tween_interval(LIE_TIME)
	tween.tween_property(self, ^"position:y", position.y - 1.0, SINK_TIME)
	tween.tween_callback(queue_free)


static func _crack(from: Vector2, to: Vector2, open: float) -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	made.set_normal(Vector3.UP)
	var lift := 0.03
	var corners := [Vector3(from.x - open, lift, from.y), Vector3(from.x + open, lift, from.y),
			Vector3(to.x + open * 0.85, lift, to.y), Vector3(to.x - open * 0.85, lift, to.y)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		made.add_vertex(corners[k])
	return made.commit()


## A broken lump of ground about a metre across: a crooked five-sided block, narrower at its top.
static func _slab(index: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + index
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	var shift := Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
	for k in 5:
		var turn := TAU * (k + rng.randf_range(-0.25, 0.25)) / 5.0
		var away := Vector3(cos(turn), 0.0, sin(turn)) * rng.randf_range(0.42, 0.62)
		low.append(away + Vector3.DOWN * 0.7)
		high.append(away * rng.randf_range(0.6, 0.85) + shift + Vector3.UP * rng.randf_range(0.45, 0.8))
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Every face has its own corners, so the block stays sharp-edged.
	made.set_smooth_group(-1)
	for k in 5:
		var next := (k + 1) % 5
		for corner: Vector3 in [low[k], high[next], high[k], low[k], low[next], high[next],
				high[k], high[next], shift + Vector3.UP * 0.75]:
			made.add_vertex(corner)
	made.generate_normals()
	return made.commit()
