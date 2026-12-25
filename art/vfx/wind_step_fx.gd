class_name WindStepFx
extends Node
## Wind Step's wind. While the skill runs, a pinwheel of long curved wind arms spins round the
## commander out to the skill's radius, like the blades of a fan, each leaving a slash behind it
## as it sweeps, and the commander leaves a speed trail behind (two
## ribbons laid along the path, one low and one at the waist). Each pulse of the skill
## (EventBus.skill_moment, "pulse") lights it up for a moment; the first pulse also gives one
## light camera shake. Time is game time, so it holds on Pause and runs faster at x2 and x3.

const SKILL_ID := &"wind_step"

@export var trail_material: ShaderMaterial = preload("res://art/materials/skill_wind_trail.tres")
@export var spin_material: ShaderMaterial = preload("res://art/materials/skill_wind_spin.tres")
## Trail: heights above the ground and half widths of the ribbons, seconds a stretch lives, and the
## metres the commander moves before the next stretch is laid.
@export var trail_heights := PackedFloat32Array([0.25, 0.95])
@export var trail_half_widths := PackedFloat32Array([0.45, 0.25])
@export var trail_life := 0.4
@export var trail_step := 0.12
## Pinwheel: metres above the ground and the share of the material's spin_speed kept when
## "Reduce flashing" is on, seconds to come in and to go out, and seconds a pulse lights it up.
@export var spin_height := 0.08
@export_range(0.0, 1.0) var reduced_spin_scale := 0.4
@export var spin_in := 0.2
@export var spin_out := 0.4
@export var pulse_glow_time := 0.25
## Share of the tier's shake that the first pulse gives.
@export_range(0.0, 1.0) var first_pulse_shake := 0.6

var _feel: SkillFeelFx
var _radius := 5.0
var _tier := 0
var _pulses := 0
var _boost := 0.0
var _commander: Node3D
var _active_left := 0.0
var _time := 0.0
var _spin: MeshInstance3D
var _spin_scale := 1.0
## One per trail height: {mesh, data, points, half_width, height}.
var _ribbons: Array[Dictionary] = []
var _last_point := Vector3.INF


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.skill_moment.connect(_on_skill_moment)
	EventBus.settings_changed.connect(_on_settings_changed)
	_spin_scale = reduced_spin_scale if GameState.get_setting(&"reduce_flash", false) == true else 1.0


func _on_skill_cast(skill_id: StringName, _slot: int, _level: int, _origin: Vector3, radius: float) -> void:
	if _feel != null and not _feel.is_ours():
		return
	if skill_id != SKILL_ID:
		return
	_radius = radius
	_tier = SkillRunner.REWARD_CONFIG.tier_of(skill_id)
	_pulses = 0
	_start_run()


func _on_skill_moment(skill_id: StringName, moment: StringName, _point: Vector3) -> void:
	if _feel != null and not _feel.is_ours():
		return
	if skill_id != SKILL_ID or moment != &"pulse":
		return
	if _pulses == 0 and _feel != null:
		_feel.play_shake(skill_id, _tier, first_pulse_shake)
	_pulses += 1
	_boost = 1.0


func _process(delta: float) -> void:
	_time += delta
	_boost = maxf(_boost - delta / maxf(pulse_glow_time, 0.001), 0.0)
	_update_run(delta)


## Starts the ring and the trail for the length of the skill.
func _start_run() -> void:
	_commander = _feel.hero_node()
	if _commander == null:
		return
	_active_left = WindStepSkill.DURATION
	_last_point = Vector3.INF
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * _radius
	if _spin == null:
		_spin = _mesh(plane, spin_material)
	else:
		_spin.mesh = plane
	if _ribbons.is_empty():
		for i in trail_heights.size():
			var data := ImmediateMesh.new()
			var mesh := _mesh(data, trail_material)
			_ribbons.append({"mesh": mesh, "data": data, "points": [], "half_width": trail_half_widths[i],
					"height": trail_heights[i]})
	_spin.visible = true
	_apply_spin_speed()


## The turn speed is the material's own spin_speed, slowed when "Reduce flashing" is on.
func _apply_spin_speed() -> void:
	var base: Variant = spin_material.get_shader_parameter(&"spin_speed")
	ShaderParams.set_param(_spin, &"spin_speed", (float(base) if base != null else 1.2) * _spin_scale)


func _mesh(shape: Mesh, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	mesh.top_level = true
	add_child(mesh)
	return mesh


func _update_run(delta: float) -> void:
	var running := _active_left > 0.0 and _commander != null and is_instance_valid(_commander)
	if running:
		var length := WindStepSkill.DURATION
		var since := length - _active_left
		_active_left -= delta
		var envelope := minf(since / maxf(spin_in, 0.001), 1.0) * minf(_active_left / maxf(spin_out, 0.001), 1.0)
		_spin.global_position = _commander.global_position + Vector3.UP * spin_height
		ShaderParams.set_param(_spin, &"fade", clampf(envelope, 0.0, 1.0))
		ShaderParams.set_param(_spin, &"game_time", _time)
		ShaderParams.set_param(_spin, &"boost", _boost)
		_lay_trail()
	elif _spin != null:
		_spin.visible = false
	for ribbon in _ribbons:
		_age_ribbon(ribbon, delta)
		_rebuild_ribbon(ribbon)


func _lay_trail() -> void:
	var at := _commander.global_position
	if _last_point.is_finite() and at.distance_to(_last_point) < trail_step:
		return
	_last_point = at
	for ribbon in _ribbons:
		(ribbon.points as Array).append({"pos": at + Vector3.UP * float(ribbon.height), "age": 0.0})


func _age_ribbon(ribbon: Dictionary, delta: float) -> void:
	var points: Array = ribbon.points
	for point in points:
		point.age += delta
	while not points.is_empty() and float(points[0].age) >= trail_life:
		points.pop_front()


func _rebuild_ribbon(ribbon: Dictionary) -> void:
	var data: ImmediateMesh = ribbon.data
	data.clear_surfaces()
	var points: Array = ribbon.points
	if points.size() < 2:
		return
	data.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var span: Vector3 = points[mini(i + 1, points.size() - 1)].pos - points[maxi(i - 1, 0)].pos
		span.y = 0.0
		if span.is_zero_approx():
			span = Vector3.FORWARD
		var age := clampf(float(points[i].age) / trail_life, 0.0, 1.0)
		var side := span.normalized().cross(Vector3.UP) * float(ribbon.half_width) * (1.0 - age * 0.4)
		data.surface_set_uv(Vector2(0.0, age))
		data.surface_add_vertex(points[i].pos - side)
		data.surface_set_uv(Vector2(1.0, age))
		data.surface_add_vertex(points[i].pos + side)
	data.surface_end()


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_spin_scale = reduced_spin_scale if value == true else 1.0
		if _spin != null:
			_apply_spin_speed()


## Stops the wind and clears the trail, at the start of a run.
func clear() -> void:
	_active_left = 0.0
	for ribbon in _ribbons:
		(ribbon.points as Array).clear()
