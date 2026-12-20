class_name StarChartMotesFx
extends Node3D
## The waiting stars of Star Chart, drawn from the live StarChartRecorder: each star is a small, dim, slowly
## blinking point of light with a thin cross glint, hanging mote_height metres over the ground and fading in
## the last fade_time seconds of its time. There is no ring or mark on the ground, so a star is never taken for a
## warning of an enemy attack. All the stars are one multimesh. The node lives as long as the recorder does, whether
## or not the skill is cast, and frees itself when the recorder is freed. Time is game time, so it holds on Pause;
## flicker 0 (Reduce flashing) keeps the blink still.

@export var mote_material: ShaderMaterial = preload("res://art/materials/skill_star_chart_mote.tres")
## Size of a mote in metres and its height over the ground.
@export var mote_size := 0.5
@export var mote_height := 0.3
## Seconds before a star runs out that it starts to fade.
@export var fade_time := 2.0

var _recorder: StarChartRecorder
var _time := 0.0
var _mm: MultiMesh
var _node: MultiMeshInstance3D


## recorder is the live StarChartRecorder; flicker is 1, or 0 to keep the blink still.
func setup(recorder: StarChartRecorder, flicker: float) -> void:
	_recorder = recorder
	mote_material = mote_material.duplicate() as ShaderMaterial
	mote_material.set_shader_parameter(&"flicker", flicker)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = StarChartRecorder.MAX_STARS
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	_node = MultiMeshInstance3D.new()
	_node.name = "Motes"
	_node.multimesh = _mm
	_node.material_override = mote_material
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.top_level = true
	add_child(_node)
	_node.global_transform = Transform3D.IDENTITY
	_update()


func _process(delta: float) -> void:
	_time += delta
	if _recorder == null or not is_instance_valid(_recorder) or _recorder.is_queued_for_deletion():
		queue_free()
		return
	_update()


## Puts a mote on every star the recorder holds.
func _update() -> void:
	var points := _recorder.points()
	var left := _recorder.times_left()
	for i in points.size():
		var at := points[i] + Vector3.UP * mote_height
		_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * mote_size), at))
		var fade := clampf(left[i] / maxf(fade_time, 0.001), 0.0, 1.0)
		_mm.set_instance_custom_data(i, Color(fade, fposmod(points[i].x * 0.37 + points[i].z * 0.71, 1.0), 0.0, 0.0))
	_mm.visible_instance_count = points.size()
	ShaderParams.set_param(_node, &"game_time", _time)
