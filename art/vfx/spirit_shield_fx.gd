class_name SpiritShieldFx
extends Node
## Spirit Shield's shell. While the skill runs a glassy dome follows the commander. Each blow it blocks
## (EventBus.skill_moment, "block") lights a spot on the side the blow came from with a ring over the
## shell and a small flash of light. The shell cracks more as the time runs and as it takes blows. When
## the shield ends, by its blows or by its time (moment "break"), the shell bursts: it swells and fades,
## a ring of gold runs out to the burst radius and the camera shakes once with a flash. Time is game
## time, so it holds on Pause and runs faster at x2 and x3.

const SKILL_ID := &"spirit_shield"

@export var shell_material: ShaderMaterial = preload("res://art/materials/skill_shield_shell.tres")
## The ring that runs out when the shield bursts: the water ripple shader, in the shield's colours.
@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_water_ripple.tres")
## The shell: radius and height of its centre above the ground, seconds to form, to burst and the size
## it swells to, and seconds to fade when time runs out.
@export var shell_radius := 1.3
@export var shell_height := 0.95
@export var form_time := 0.25
@export var burst_time := 0.3
@export var burst_scale := 1.7
@export var end_time := 0.35
## Seconds past the shield's time the shell waits for the burst before it fades on its own.
@export var burst_grace := 0.5
## Seconds a blocked blow's spot and ring take to die away.
@export var hit_time := 0.5
@export var ring_time := 0.6
@export var ground_lift := 0.05
@export_range(0.5, 1.0) var edge_reach := 0.93

var _feel: SkillFeelFx
var _tier := 0
var _time := 0.0
## Every shell on the field: {mesh, commander, hits, blocks, radius, age, life, state, hit, hit_dir}.
var _shells: Array[Dictionary] = []
var _rings: Array[Dictionary] = []


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
	EventBus.skill_moment.connect(_on_skill_moment)


## The shell goes up on commander for duration seconds; hits is how many blows it takes, burst_radius
## the reach of the burst.
func play(commander: Node3D, hits: int, burst_radius: float, duration: float, tier: int) -> void:
	if commander == null:
		return
	_tier = tier
	var sphere := SphereMesh.new()
	sphere.radius = shell_radius
	sphere.height = shell_radius * 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	var mesh := MeshInstance3D.new()
	mesh.mesh = sphere
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = shell_material
	mesh.top_level = true
	add_child(mesh)
	mesh.global_position = commander.global_position + Vector3.UP * shell_height
	ShaderParams.set_param(mesh, &"fade", 0.0)
	_shells.append({"mesh": mesh, "commander": commander, "hits": maxi(hits, 1), "blocks": 0,
			"radius": burst_radius, "age": 0.0, "life": duration, "state": &"up", "hit": 0.0,
			"hit_dir": Vector3.BACK, "since_state": 0.0})


func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if skill_id != SKILL_ID:
		return
	var shell := _live_shell()
	if shell.is_empty():
		return
	match moment:
		&"block":
			shell.blocks += 1
			var centre: Vector3 = (shell.mesh as Node3D).global_position
			var toward := point - centre
			toward.y = 0.0
			if not toward.is_zero_approx():
				shell.hit_dir = toward.normalized()
			shell.hit = 1.0
			if _feel != null:
				_feel.play_flash(SKILL_ID, point + Vector3.UP * shell_height, _tier, 0.5)
		&"break":
			shell.state = &"breaking"
			shell.since_state = 0.0
			shell.blocks = shell.hits
			_add_ring(point, shell.radius)
			if _feel != null:
				_feel.play_hit(SKILL_ID, point, _tier)


## The newest shell that is still up (empty when there is none).
func _live_shell() -> Dictionary:
	for i in range(_shells.size() - 1, -1, -1):
		if _shells[i].state == &"up":
			return _shells[i]
	return {}


func _add_ring(point: Vector3, radius: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * radius / edge_reach
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = ring_material
	add_child(mesh)
	mesh.global_position = point + Vector3.UP * ground_lift
	var colours := shell_material
	ShaderParams.set_param(mesh, &"core_color", colours.get_shader_parameter(&"core_color"))
	ShaderParams.set_param(mesh, &"glow_color", colours.get_shader_parameter(&"glow_color"))
	ShaderParams.set_param(mesh, &"reach", edge_reach)
	ShaderParams.set_param(mesh, &"progress", 0.0)
	_rings.append({"mesh": mesh, "elapsed": 0.0})


func _process(delta: float) -> void:
	_time += delta
	for i in range(_rings.size() - 1, -1, -1):
		var ring := _rings[i]
		ring.elapsed += delta
		var run := clampf(float(ring.elapsed) / maxf(ring_time, 0.001), 0.0, 1.0)
		var mesh: MeshInstance3D = ring.mesh
		if run >= 1.0:
			mesh.queue_free()
			_rings.remove_at(i)
			continue
		ShaderParams.set_param(mesh, &"progress", 1.0 - pow(1.0 - run, 3.0))
		ShaderParams.set_param(mesh, &"fade", 1.0 - run * run)
	for i in range(_shells.size() - 1, -1, -1):
		if not _update_shell(_shells[i], delta):
			(_shells[i].mesh as Node).queue_free()
			_shells.remove_at(i)


## Advances one shell; false when it is gone.
func _update_shell(shell: Dictionary, delta: float) -> bool:
	shell.age += delta
	shell.since_state += delta
	var mesh: MeshInstance3D = shell.mesh
	var commander: Variant = shell.commander
	if commander != null and is_instance_valid(commander) and (commander as Node3D).is_inside_tree():
		mesh.global_position = (commander as Node3D).global_position + Vector3.UP * shell_height
	var fade := clampf(float(shell.age) / maxf(form_time, 0.001), 0.0, 1.0)
	var grow := lerpf(0.6, 1.0, fade)
	if shell.state == &"up" and float(shell.age) >= float(shell.life) + burst_grace:
		shell.state = &"ending"
		shell.since_state = 0.0
	match shell.state:
		&"breaking":
			var run := clampf(float(shell.since_state) / maxf(burst_time, 0.001), 0.0, 1.0)
			if run >= 1.0:
				return false
			grow = lerpf(1.0, burst_scale, run)
			fade = 1.0 - run
		&"ending":
			var run := clampf(float(shell.since_state) / maxf(end_time, 0.001), 0.0, 1.0)
			if run >= 1.0:
				return false
			fade = 1.0 - run
	shell.hit = maxf(float(shell.hit) - delta / maxf(hit_time, 0.001), 0.0)
	ShaderParams.set_param(mesh, &"fade", fade)
	ShaderParams.set_param(mesh, &"grow", grow)
	var worn := clampf(float(shell.age) / float(shell.life), 0.0, 1.0)
	ShaderParams.set_param(mesh, &"cracks", maxf(float(shell.blocks) / float(shell.hits), worn))
	ShaderParams.set_param(mesh, &"hit", shell.hit)
	ShaderParams.set_param(mesh, &"hit_dir", shell.hit_dir)
	ShaderParams.set_param(mesh, &"game_time", _time)
	return true


## Removes every effect, at the start of a run.
func clear() -> void:
	for shell in _shells:
		(shell.mesh as Node).queue_free()
	_shells.clear()
	for ring in _rings:
		(ring.mesh as Node).queue_free()
	_rings.clear()
