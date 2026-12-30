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

@export_group("Sprites")
## Runes drift round the shell on two tilted rings, one turning each way: a new one every glyph_gap
## seconds, each lasting glyph_life seconds, glyph_size metres wide, on rings glyph_reach times the
## shell's radius, turning glyph_turn radians a second.
@export var glyph_gap := 0.3
@export var glyph_life := 2.4
@export var glyph_size := 0.3
@export var glyph_reach := 1.18
@export var glyph_turn := 1.1
## Slow specks that rise round the shell: one every mote_gap seconds, rising mote_rise metres a second.
@export var mote_gap := 0.22
@export var mote_rise := 0.55
@export var mote_size := 0.14
## A blocked blow throws block_sparks sparks off the shell where it landed, and a ring of block_ring
## metres runs out on the floor.
@export var block_sparks := 7
@export var block_ring := 2.6
## The burst throws burst_shards glass-like shards out of the shell, and the time running out lets
## end_shards drift up.
@export var burst_shards := 26
@export var end_shards := 10

var _feel: SkillFeelFx
var _sprites: SkillSprites
var _glow := Color(1.0, 0.72, 0.28)
var _core := Color(1.0, 0.95, 0.75)
var _tier := 0
var _time := 0.0
## Every shell on the field: {mesh, commander, hits, blocks, radius, age, life, state, hit, hit_dir}.
var _shells: Array[Dictionary] = []
var _rings: Array[Dictionary] = []


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
	_glow = shell_material.get_shader_parameter(&"glow_color")
	_core = shell_material.get_shader_parameter(&"core_color")
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	add_child(_sprites)
	EventBus.skill_moment.connect(_on_skill_moment)


## The shell goes up on commander for duration seconds; hits is how many blows it takes, burst_radius
## the reach of the burst.
func play(commander: Node3D, hits: int, burst_radius: float, duration: float, tier: int) -> void:
	if commander == null:
		return
	_tier = tier
	_sprites.flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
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
			"hit_dir": Vector3.BACK, "since_state": 0.0, "glyph_t": 0.0, "mote_t": 0.0, "ring": 0})


func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if skill_id != SKILL_ID:
		return
	var shell := _live_shell(point)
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
			_block_sprites(centre + (shell.hit_dir as Vector3) * shell_radius, shell.hit_dir)
			if _feel != null:
				_feel.play_flash(SKILL_ID, point + Vector3.UP * shell_height, _tier, 0.5)
		&"break":
			shell.state = &"breaking"
			shell.since_state = 0.0
			shell.blocks = shell.hits
			_add_ring(point, shell.radius)
			_burst_sprites((shell.mesh as Node3D).global_position, point)
			if _feel != null:
				_feel.play_hit(SKILL_ID, point, _tier)


## The shell still up nearest to point, since an ally may have one beside the commander's; the newest of those as near
## (empty when there is none).
func _live_shell(point: Vector3) -> Dictionary:
	var best := {}
	var best_distance := INF
	for i in range(_shells.size() - 1, -1, -1):
		var distance := (_shells[i].mesh as Node3D).global_position.distance_to(point)
		if _shells[i].state == &"up" and distance < best_distance:
			best = _shells[i]
			best_distance = distance
	return best


## A blocked blow: sparks fly off the shell at `at` and a ring runs out on the floor.
func _block_sprites(at: Vector3, out: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, 0.9, 0.25, _core)
	_sprites.spawn(SkillSprites.KIND_RING, Vector3(at.x, ground_lift + 0.02, at.z), Vector3.ZERO, block_ring, 0.45, _glow)
	for i in block_sparks:
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 1.0), randf_range(-1.0, 1.0)).normalized()
		_sprites.spawn(SkillSprites.KIND_SPARK, at, (dir + out * 0.5) * randf_range(1.5, 4.0), mote_size * randf_range(1.0, 1.8),
			randf_range(0.3, 0.6), _core if randf() < 0.5 else _glow, 3.0, 3.0)


## The shell bursts: a flash, glass-like shards out in every direction and sparks.
func _burst_sprites(centre: Vector3, point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, centre, Vector3.ZERO, shell_radius * 3.4, 0.4, _glow)
	_sprites.spawn(SkillSprites.KIND_GLOW, centre, Vector3.ZERO, shell_radius * 4.0, 0.35, _core)
	for i in burst_shards:
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 1.0), randf_range(-1.0, 1.0)).normalized()
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, centre + dir * shell_radius * 0.8, dir * randf_range(3.0, 7.0),
			mote_size * randf_range(1.6, 3.0), randf_range(0.5, 0.9), _glow if randf() < 0.65 else _core, 2.4, 3.0)
	_sprites.spawn(SkillSprites.KIND_RING, Vector3(point.x, ground_lift + 0.02, point.z), Vector3.ZERO, shell_radius * 4.5, 0.5, _core)


## The time runs out: a few shards of the shell drift up and away.
func _end_sprites(centre: Vector3) -> void:
	for i in end_shards:
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)).normalized()
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, centre + dir * shell_radius, dir * randf_range(0.5, 1.5) + Vector3.UP * 0.8,
			mote_size * randf_range(1.4, 2.4), randf_range(0.6, 1.0), _glow, 1.5, -0.4)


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
	_sprites.advance(delta)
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
		_end_sprites(mesh.global_position)
	if shell.state == &"up":
		_drift_sprites(shell, mesh, fade, delta)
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


## While the shell is up: runes drift round it on two tilted rings and slow specks rise beside it.
func _drift_sprites(shell: Dictionary, mesh: MeshInstance3D, shown: float, delta: float) -> void:
	if shown < 1.0:
		return
	var commander: Variant = shell.commander
	var anchor: Node3D = commander as Node3D if commander != null and is_instance_valid(commander) else null
	var centre := Vector3.UP * shell_height if anchor != null else mesh.global_position
	shell.glyph_t += delta
	if float(shell.glyph_t) >= glyph_gap:
		shell.glyph_t = 0.0
		shell.ring = (int(shell.ring) + 1) % 2
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(28.0 if int(shell.ring) == 0 else -28.0))
		var turn := glyph_turn if int(shell.ring) == 0 else -glyph_turn
		_sprites.spawn_spiral(SkillSprites.KIND_GLYPH, centre, anchor, shell_radius * glyph_reach, randf() * TAU, turn, 0.0,
			0.0, 0.0, 0.0, glyph_size, glyph_life, _glow, 0.0, tilt)
	shell.mote_t += delta
	if float(shell.mote_t) >= mote_gap:
		shell.mote_t = 0.0
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, centre, anchor, shell_radius * randf_range(1.0, 1.4), randf() * TAU,
			randf_range(0.8, 1.6), 0.0, 0.0, -shell_height * 0.8, mote_rise, mote_size * randf_range(0.8, 1.4),
			randf_range(1.2, 1.8), _core if randf() < 0.5 else _glow)


## Removes every effect, at the start of a run.
func clear() -> void:
	for shell in _shells:
		(shell.mesh as Node).queue_free()
	_shells.clear()
	for ring in _rings:
		(ring.mesh as Node).queue_free()
	_rings.clear()
	_sprites.clear()
