class_name PhantomEchoFx
extends Node
## Phantom Echo's phantom. Each swing the commander makes while the skill is on (EventBus.phantom_echo_scheduled)
## brings one faint ghost of the commander, ghost_scale times its size, ahead of it start_in seconds later. The
## ghost plays that swing's clip at once, and at the blade moment (EventBus.skill_moment, "slash" or "final")
## a Sword Wave leaves the ghost (the wave the skill hits with) and a short light flashes; the camera shakes once,
## at the last swing only. When the swing is over the ghost breaks up into grains of light. A ghost still going when the
## next one comes is let go at once, so there is one on show at a time. Time is game time, so it holds on Pause
## and runs faster at x2 and x3. While the skill is on (play) a thin magic ring with turning runes lies under the commander and
## follows it, so the buff shows before the first swing; it fades out when the time is up.

const SKILL_ID := &"phantom_echo"
const FOX_MODEL := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
## Name of the model node in the commander scene, and the groups of the model that must not act on a ghost.
const MODEL_NODE := "CommanderModel"
const MODEL_GROUPS: Array[StringName] = [&"weapon_default_model", &"weapon_mount"]

@export var ghost_material: ShaderMaterial = preload("res://art/materials/skill_echo_ghost.tres")
## The ring under the commander while the skill is on: its radius, seconds to fade in and out, its height above the
## ground, how bright it is (the warning progress of the circle shader, 0..1), the runes round it and how fast they turn.
@export var aura_material: ShaderMaterial = preload("res://art/materials/skill_echo_aura.tres")
@export var aura_radius := 1.6
@export var aura_fade_in := 0.25
@export var aura_fade_out := 0.5
@export var aura_height := 0.06
@export_range(0.0, 1.0) var aura_brightness := 0.35
@export var aura_runes := 28.0
@export var aura_spin := 0.1
## Size of the ghost against the commander.
@export var ghost_scale := 2.0
## Seconds the ghost takes to come in, stays after its swing, and breaks up in.
@export var form_time := 0.05
@export var hold_time := 0.05
@export var dissolve_time := 0.5
## Share of the tier's flash light each swing makes.
@export_range(0.0, 1.0) var flash_share := 0.12
## Share of the tier's hit stop the last echo makes (the others make none).
@export_range(0.0, 1.0) var final_hit_stop_share := 0.5

var _feel: SkillFeelFx
var _tier := 3
var _time := 0.0
## Swings waiting for their ghost: {at (seconds of this node's clock), step, clip, speed, dir, reach, arc}.
var _queue: Array[Dictionary] = []
## One ring per cast still on: {mesh, commander, age, life}.
var _auras: Array[Dictionary] = []
## {root, meshes, age, end_age, swing, done_age}
var _ghosts: Array[Dictionary] = []


func setup(feel: SkillFeelFx) -> void:
	_feel = feel
	_tier = SkillRunner.REWARD_CONFIG.tier_of(SKILL_ID)
	EventBus.skill_moment.connect(_on_skill_moment)
	EventBus.phantom_echo_scheduled.connect(_on_scheduled)


## The skill is on for life seconds: a ring under the commander, which follows it. A new cast takes the place of
## the ring of the last.
func play(commander: Node3D, life: float) -> void:
	if commander == null:
		return
	for aura in _auras:
		aura.age = maxf(float(aura.age), float(aura.life))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * aura_radius / 0.95
	var mesh := _mesh(plane, aura_material, commander.global_position + Vector3.UP * aura_height)
	ShaderParams.set_param(mesh, &"progress", aura_brightness)
	ShaderParams.set_param(mesh, &"rune_count", aura_runes)
	ShaderParams.set_param(mesh, &"spin_speed", aura_spin)
	ShaderParams.set_param(mesh, &"star_amount", 0.0)
	ShaderParams.set_param(mesh, &"fade", 0.0)
	_auras.append({"mesh": mesh, "commander": commander, "age": 0.0, "life": life})


func _on_scheduled(combo_step: int, dir: Vector3, start_in: float, speed: float, reach: float, arc_deg: float) -> void:
	_queue.append({"at": _time + start_in, "step": combo_step, "speed": speed, "dir": dir, "reach": reach, "arc": arc_deg,
			"clip": PhantomEchoSkill.CLIPS[clampi(combo_step - 1, 0, PhantomEchoSkill.CLIPS.size() - 1)]})


## Brings the ghost of a swing ahead of the commander and starts its clip.
func _appear(swing: Dictionary) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander == null:
		return
	for old in _ghosts:
		if float(old.done_age) < 0.0:
			old.done_age = old.age
	var meshes: Array[MeshInstance3D] = []
	var root := _make_ghost(commander, swing.dir, meshes)
	var length := 0.0
	var player := root.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	if player != null and player.has_animation(swing.clip):
		player.play(swing.clip, 0.0, float(swing.speed))
		length = player.get_animation(swing.clip).length / maxf(float(swing.speed), 0.001)
	_ghosts.append({"root": root, "meshes": meshes, "age": 0.0, "end_age": length + hold_time, "swing": swing, "done_age": -1.0})
	_set_ghost(_ghosts[-1], 0.0, 0.0)


## A copy of the commander's fox, drawn as the ghost, standing ahead of the commander and facing dir; its
## meshes go into meshes. Falls back to a capsule when the commander model is not found.
func _make_ghost(commander: Node3D, dir: Vector3, meshes: Array[MeshInstance3D]) -> Node3D:
	var point := PhantomEchoSkill.stand_point(commander.global_position, dir)
	var model := commander.find_child(MODEL_NODE, true, false) as Node3D
	if model == null:
		var body := CapsuleMesh.new()
		body.radius = 0.45 * ghost_scale
		body.height = 1.9 * ghost_scale
		var capsule := _mesh(body, ghost_material, point + Vector3.UP * body.height * 0.5)
		meshes.append(capsule)
		return capsule
	var root := FOX_MODEL.instantiate() as Node3D
	var trails := root.get_node_or_null("FoxSlashTrails")
	if trails is Node3D:
		(trails as Node3D).visible = false
		trails.process_mode = Node.PROCESS_MODE_DISABLED
	for node in root.find_children("*", "", true, false):
		for group in MODEL_GROUPS:
			if node.is_in_group(group):
				node.remove_from_group(group)
		if node is MeshInstance3D:
			(node as MeshInstance3D).material_override = ghost_material
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			meshes.append(node)
	add_child(root)
	root.global_transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)).scaled(Vector3.ONE * ghost_scale), point)
	var player := root.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	if player != null and not player.has_animation_library(&""):
		player.add_animation_library(&"", PhantomEchoSkill.COMBO_LIBRARY)
	return root


func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if skill_id != SKILL_ID or _ghosts.is_empty():
		return
	_play_wave(_ghosts[-1].swing, point)
	if _feel != null:
		_feel.play_flash(SKILL_ID, point + Vector3.UP * 0.3, _tier, flash_share)
		if moment == &"final":
			_feel.play_shake(SKILL_ID, _tier)
			_feel.play_hit_stop(_tier, final_hit_stop_share)


## A Sword Wave from the ghost along its swing: the wave the skill's hit area is (PhantomEchoSkill sends the
## same one), as long as the echo's reach says and as wide as the swing's fan is at its end.
func _play_wave(swing: Dictionary, point: Vector3) -> void:
	var manager := get_parent()
	if manager == null or not manager.has_method(&"play_sword_wave"):
		return
	manager.call(&"play_sword_wave", point, swing.dir, PhantomEchoSkill.wave_width(float(swing.reach), float(swing.arc)), float(swing.reach),
			GameConfig.skill_sword_wave_speed, PhantomEchoSkill.WAVE_START)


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
	while not _queue.is_empty() and _time >= float(_queue[0].at):
		_appear(_queue.pop_front())
	_update_auras(delta)
	for i in range(_ghosts.size() - 1, -1, -1):
		if not _update_ghost(_ghosts[i], delta):
			_free_ghost(_ghosts[i])
			_ghosts.remove_at(i)


## Keeps each ring under its commander and fades it in and, at the end of the skill's time, out.
func _update_auras(delta: float) -> void:
	for i in range(_auras.size() - 1, -1, -1):
		var aura := _auras[i]
		aura.age += delta
		var commander := aura.commander as Node3D
		var age: float = aura.age
		var life: float = aura.life
		if commander == null or not is_instance_valid(commander) or age >= life + aura_fade_out:
			(aura.mesh as Node).queue_free()
			_auras.remove_at(i)
			continue
		var mesh: MeshInstance3D = aura.mesh
		mesh.global_position = commander.global_position + Vector3.UP * aura_height
		var fade := clampf(age / maxf(aura_fade_in, 0.001), 0.0, 1.0) * (1.0 - clampf((age - life) / maxf(aura_fade_out, 0.001), 0.0, 1.0))
		ShaderParams.set_param(mesh, &"fade", fade)
		ShaderParams.set_param(mesh, &"game_time", _time)


## Advances one ghost; false when it is gone.
func _update_ghost(ghost: Dictionary, delta: float) -> bool:
	ghost.age += delta
	if float(ghost.done_age) < 0.0 and float(ghost.age) >= float(ghost.end_age):
		ghost.done_age = ghost.age
	var dissolve := 0.0
	if float(ghost.done_age) >= 0.0:
		dissolve = clampf((float(ghost.age) - float(ghost.done_age)) / maxf(dissolve_time, 0.001), 0.0, 1.0)
		if dissolve >= 1.0:
			return false
	_set_ghost(ghost, clampf(float(ghost.age) / maxf(form_time, 0.001), 0.0, 1.0), dissolve)
	return true


func _set_ghost(ghost: Dictionary, fade: float, dissolve: float) -> void:
	for mesh in ghost.meshes:
		if is_instance_valid(mesh):
			ShaderParams.set_param(mesh, &"fade", fade)
			ShaderParams.set_param(mesh, &"dissolve", dissolve)
			ShaderParams.set_param(mesh, &"game_time", _time)


func _free_ghost(ghost: Dictionary) -> void:
	if ghost.root != null and is_instance_valid(ghost.root):
		(ghost.root as Node).queue_free()


## Removes every effect, at the start of a run.
func clear() -> void:
	for ghost in _ghosts:
		_free_ghost(ghost)
	_ghosts.clear()
	_queue.clear()
	for aura in _auras:
		(aura.mesh as Node).queue_free()
	_auras.clear()
