class_name FoxFireFx
extends Node3D
## The four orbs of Fox Fire, drawn from a live FoxFireSkill: they circle the commander during the
## cast and while they wait for a target, then each flies as the skill flies it, a flame trailing behind. An orb is hidden once its
## flight is over. Each time an orb touches an enemy a small flash of light plays there. Time is game
## time, so it holds on Pause; flicker 0 (Reduce flashing) keeps the flame edge still. Frees itself
## when the skill is gone.

@export var orb_material: ShaderMaterial = preload("res://art/materials/skill_fire_orb.tres")
@export var tail_material: ShaderMaterial = preload("res://art/materials/skill_fire_tail.tres")
## Orbit round the commander: radius, height above the ground, turns per second.
@export var orbit_radius := 1.1
@export var orbit_height := 1.1
@export var orbit_turns := 1.3
## Height of an orb in flight, the size of its sprite, and the length and width of its tail.
@export var fly_height := 1.0
@export var orb_size := 1.0
@export var tail_length := 1.8
@export var tail_width := 0.55
## Seconds an orb takes to form at the start of the cast.
@export var grow_time := 0.2

var _skill: Node3D
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _time := 0.0
var _orbs: Array[Dictionary] = []


## skill is the live FoxFireSkill; feel plays the flash of each hit; flicker is 1, or 0 to keep the
## flame still.
func setup(skill: FoxFireSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	skill.orb_hit.connect(_on_orb_hit)
	for i in FoxFireSkill.ORB_COUNT:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * orb_size
		var orb := _mesh(quad, orb_material)
		var strip := PlaneMesh.new()
		strip.size = Vector2(tail_width, tail_length)
		var tail := _mesh(strip, tail_material)
		for mesh in [orb, tail]:
			ShaderParams.set_param(mesh, &"flicker", flicker)
			ShaderParams.set_param(mesh, &"game_time", 0.0)
		_orbs.append({"orb": orb, "tail": tail})
	_update()


func _mesh(shape: Mesh, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	mesh.visible = false
	add_child(mesh)
	return mesh


func _process(delta: float) -> void:
	if _skill == null or not is_instance_valid(_skill) or _skill.is_queued_for_deletion():
		queue_free()
		return
	_time += delta
	_update()


func _update() -> void:
	var skill := _skill as FoxFireSkill
	var caster: Variant = skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	var flying: Dictionary = {}
	for state in skill.orb_states():
		flying[int(state.index)] = state
	var launched := skill.launched_count()
	var waiting := skill.waiting_indices()
	for i in _orbs.size():
		var orb: MeshInstance3D = _orbs[i].orb
		var tail: MeshInstance3D = _orbs[i].tail
		var grow := 1.0
		if i >= launched or waiting.has(i):
			var angle := TAU * (float(i) / FoxFireSkill.ORB_COUNT + _time * orbit_turns)
			var offset := Vector3(cos(angle), 0.0, sin(angle)) * orbit_radius
			orb.global_position = (caster as Node3D).global_position + offset + Vector3.UP * orbit_height
			grow = clampf(_time / maxf(grow_time, 0.001), 0.0, 1.0)
			tail.visible = false
			orb.visible = true
		elif flying.has(i):
			var state: Dictionary = flying[i]
			var dir: Vector3 = state.dir
			orb.global_position = (state.pos as Vector3) + Vector3.UP * fly_height
			orb.visible = true
			tail.visible = not dir.is_zero_approx()
			if tail.visible:
				tail.global_position = orb.global_position - dir * tail_length * 0.5
				tail.global_transform.basis = Basis.looking_at(dir, Vector3.UP)
		else:
			orb.visible = false
			tail.visible = false
		ShaderParams.set_param(orb, &"grow", grow)
		ShaderParams.set_param(orb, &"game_time", _time)
		ShaderParams.set_param(tail, &"game_time", _time)


func _on_orb_hit(_index: int, point: Vector3) -> void:
	if _feel != null:
		_feel.play_flash(&"fox_fire", point, _tier)
