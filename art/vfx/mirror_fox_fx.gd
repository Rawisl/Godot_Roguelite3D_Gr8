class_name MirrorFoxFx
extends Node
## Mirror Fox's decoy. When the skill is cast (play) a glassy ghost of the commander forms where it
## stood, raising its hand, and a circle drawn like the Battle Cry circle marks its reach for the whole of
## the skill. At each pulse of the skill (EventBus.skill_moment, "pulse") the decoy spins and a whirl of
## blades turns round it. When the time is up (moment "explode") the ghost spins once more, swells and
## bursts with a bigger whirl, and the camera shakes once with a flash and a short light. Time is game
## time, so it holds on Pause and runs faster at x2 and x3. Every cast keeps its own decoy.

const SKILL_ID := &"mirror_fox"

@export var decoy_material: ShaderMaterial = preload("res://art/materials/skill_mirror_decoy.tres")
## The standing circle of the decoy's reach, drawn like the Battle Cry circle: a solid line, a glow, a
## fill that grows toward the edge and a ripple running out. Metres of room round the radius for its glow.
@export var zone_material: ShaderMaterial = preload("res://art/materials/skill_mirror_zone.tres")
@export var zone_margin := 1.0
## The whirl of blades round the decoy at each pulse (and a bigger one at the burst): the wind pinwheel
## in the mirror's colours. Seconds it lasts, turns it makes, and its strength at the burst.
@export var whirl_material: ShaderMaterial = preload("res://art/materials/skill_wind_spin.tres")
@export var whirl_time := 0.5
@export var whirl_turns := 1.5
@export_range(0.0, 1.0) var whirl_strength := 0.7
## The ghost: radius and height in metres, seconds to form, to burst and the size it swells to.
@export var decoy_radius := 0.45
@export var decoy_height := 1.9
@export var form_time := 0.25
@export var burst_time := 0.25
@export var burst_scale := 2.2
## Playing speed of the clips (the form and slash clips are played fast, so each is over before the next pulse).
@export var form_clip_speed := 2.0
@export var pulse_clip_speed := 2.4
@export var burst_clip_speed := 1.6
@export var ground_lift := 0.05

var _feel: SkillFeelFx
var _radius := 6.0
var _tier := 0
var _time := 0.0
## Every decoy on the field (a new cast does not take the one before it away):
## {root, meshes, standing, point, age, life, bursting}.
var _decoys: Array[Dictionary] = []
var _effects: Array[Dictionary] = []

const FOX_MODEL := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
## Pose the decoy stands in, and the groups of the model that must not act on the decoy.
## Name of the model node in the commander scene.
const MODEL_NODE := "CommanderModel"
const DECOY_POSE := &"general/Idle_A"
## What the decoy does: it raises its hand as it forms and spins at each pulse and when it bursts.
const FORM_CLIP := &"skill/Ranged_Magic_Raise"
const PULSE_CLIP := &"melee/Melee_2H_Attack_Spinning"
const BURST_CLIP := &"melee/Melee_2H_Attack_Spinning"
const MODEL_GROUPS: Array[StringName] = [&"weapon_default_model", &"weapon_mount"]


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
	EventBus.skill_moment.connect(_on_skill_moment)


## A decoy stands at origin for duration seconds; radius is the skill's radius.
func play(origin: Vector3, radius: float, duration: float, tier: int) -> void:
	_radius = radius
	_tier = tier
	var meshes: Array[MeshInstance3D] = []
	var root := _make_fox(origin, meshes)
	var zone := PlaneMesh.new()
	zone.size = Vector2.ONE * 2.0 * (radius + zone_margin)
	var standing := _mesh(zone, zone_material, origin + Vector3.UP * ground_lift)
	ShaderParams.set_param(standing, &"radius", radius)
	ShaderParams.set_param(standing, &"fade", 0.0)
	var decoy := {"root": root, "player": root.find_child("FoxAnimationPlayer", true, false), "meshes": meshes, "standing": standing, "point": origin, "age": 0.0,
			"life": duration, "bursting": false, "hold": 0.0}
	_decoys.append(decoy)
	_set_decoy(decoy, 0.0, 1.0)
	_animate(decoy, FORM_CLIP, form_clip_speed)


## A copy of the commander's fox, in the same pose and facing, drawn as the ghost; its meshes go
## into meshes. Falls back to a plain capsule when the commander is not found.
func _make_fox(origin: Vector3, meshes: Array[MeshInstance3D]) -> Node3D:
	var commander := _feel.hero_node()
	var model := commander.find_child(MODEL_NODE, true, false) as Node3D if commander != null else null
	if model == null:
		var body := CapsuleMesh.new()
		body.radius = decoy_radius
		body.height = decoy_height
		var capsule := _mesh(body, decoy_material, origin + Vector3.UP * decoy_height * 0.5)
		meshes.append(capsule)
		return capsule
	var root := FOX_MODEL.instantiate() as Node3D
	var trails := root.get_node_or_null("FoxSlashTrails")
	if trails is Node3D:
		# Its tracks are still in the animations, so the node stays, hidden and idle.
		(trails as Node3D).visible = false
		trails.process_mode = Node.PROCESS_MODE_DISABLED
	for node in root.find_children("*", "", true, false):
		for group in MODEL_GROUPS:
			if node.is_in_group(group):
				node.remove_from_group(group)
		if node is MeshInstance3D:
			(node as MeshInstance3D).material_override = decoy_material
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			meshes.append(node)
	add_child(root)
	root.global_transform = Transform3D(model.global_transform.basis,
			origin + (model.global_position - commander.global_position))
	var player := root.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	if player != null and player.has_animation(DECOY_POSE):
		player.play(DECOY_POSE)
	return root


## Plays clip on the decoy at speed, then goes back to standing. A capsule has nothing to play.
## Returns the seconds the clip takes to play (0 when there is nothing to play).
func _animate(decoy: Dictionary, clip: StringName, speed: float) -> float:
	var player := decoy.player as AnimationPlayer
	if player == null or not is_instance_valid(player) or not player.has_animation(clip):
		return 0.0
	player.play(clip, 0.05, speed)
	player.queue(DECOY_POSE)
	return player.get_animation(clip).length / maxf(speed, 0.001)


func _set_decoy(decoy: Dictionary, fade: float, grow: float) -> void:
	for mesh in decoy.meshes:
		if is_instance_valid(mesh):
			ShaderParams.set_param(mesh, &"fade", fade)
			ShaderParams.set_param(mesh, &"grow", grow)
			ShaderParams.set_param(mesh, &"game_time", _time)


func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if _feel != null and not _feel.is_ours():
		return
	if skill_id != SKILL_ID:
		return
	match moment:
		&"pulse":
			var standing := _decoy_at(point)
			if not standing.is_empty():
				_animate(standing, PULSE_CLIP, pulse_clip_speed)
			_add_whirl(point, whirl_strength * 0.6)
		&"explode":
			var decoy := _decoy_at(point)
			if not decoy.is_empty():
				decoy.bursting = true
				decoy.age = 0.0
				decoy["hold"] = _animate(decoy, BURST_CLIP, burst_clip_speed)
			_add_whirl(point, whirl_strength)
			if _feel != null:
				_feel.play_hit(SKILL_ID, point, _tier)


## The decoy that stands nearest point and has not burst yet (empty when there is none).
func _decoy_at(point: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_gap := INF
	for decoy in _decoys:
		if decoy.bursting:
			continue
		var gap := (decoy.point as Vector3).distance_to(point)
		if gap < best_gap:
			best_gap = gap
			best = decoy
	return best


## A whirl of blades turning over the ground round point.
func _add_whirl(point: Vector3, strength: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * _radius
	var mesh := _mesh(plane, whirl_material, point + Vector3.UP * (ground_lift + 0.02))
	for key in [&"core_color", &"glow_color"]:
		ShaderParams.set_param(mesh, key, decoy_material.get_shader_parameter(key))
	ShaderParams.set_param(mesh, &"spin_speed", whirl_turns / maxf(whirl_time, 0.001))
	ShaderParams.set_param(mesh, &"intensity", strength)
	_effects.append({"mesh": mesh, "elapsed": 0.0, "life": whirl_time, "whirl": true})


func _mesh(shape: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	add_child(mesh)
	mesh.global_position = at
	return mesh


func _process(delta: float) -> void:
	_time += delta
	for i in range(_effects.size() - 1, -1, -1):
		var fx := _effects[i]
		fx.elapsed += delta
		var run := clampf(float(fx.elapsed) / float(fx.life), 0.0, 1.0)
		var mesh: MeshInstance3D = fx.mesh
		if run >= 1.0:
			mesh.queue_free()
			_effects.remove_at(i)
			continue
		if fx.get("whirl", false):
			ShaderParams.set_param(mesh, &"game_time", fx.elapsed)
			ShaderParams.set_param(mesh, &"fade", pow(sin(PI * run), 0.7))
			continue
	for i in range(_decoys.size() - 1, -1, -1):
		if not _update_decoy(_decoys[i], delta):
			_free_decoy(_decoys[i])
			_decoys.remove_at(i)


## Advances one decoy; false when it is gone.
func _update_decoy(decoy: Dictionary, delta: float) -> bool:
	decoy.age += delta
	var formed := clampf(float(decoy.age) / maxf(form_time, 0.001), 0.0, 1.0)
	var fade := formed
	var grow := 1.0
	var standing_fade := formed
	if decoy.bursting:
		# The decoy and its circle stay while the final spin plays, then it swells and goes.
		var since := float(decoy.age) - float(decoy.get("hold", 0.0))
		var run := clampf(since / maxf(burst_time, 0.001), 0.0, 1.0)
		if run >= 1.0:
			return false
		grow = lerpf(1.0, burst_scale, run)
		fade = 1.0 - run
		standing_fade = fade
		if since < 0.0:
			fade = 1.0
			standing_fade = 1.0
	elif float(decoy.age) > float(decoy.life) + 1.0:
		# A decoy cut short without a burst (the run ends) just goes.
		return false
	_set_decoy(decoy, fade, grow)
	var standing: MeshInstance3D = decoy.standing
	ShaderParams.set_param(standing, &"fade", standing_fade)
	return true


func _free_decoy(decoy: Dictionary) -> void:
	for node: Variant in [decoy.root, decoy.standing]:
		if node != null and is_instance_valid(node):
			(node as Node).queue_free()


## Removes every effect, at the start of a run.
func clear() -> void:
	for decoy in _decoys:
		_free_decoy(decoy)
	_decoys.clear()
	for fx in _effects:
		(fx.mesh as Node).queue_free()
	_effects.clear()
