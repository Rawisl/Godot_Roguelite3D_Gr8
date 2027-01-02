class_name SummonFxManager
extends Node
## A small summoning circle under every unit as it spawns, in the look of the lane circles
## (levels/arena/spawn_circle): it flares up, holds while the unit rises out of the ground, then
## fades. Shows where a unit is coming in and that it is still in its spawn grace.
## Listens to EventBus.enemy_spawned; nothing is added to the enemy scenes. Bosses get a bigger
## circle and do not rise (their intro shows them); flying units do not rise either.

## Meta of a unit that was on the field already when this machine first heard of it: nothing is shown for it.
const STANDING := &"summon_fx_standing"
const CIRCLE_SHADER := preload("res://levels/arena/spawn_circle/spawn_circle.gdshader")

## Radius of the circle under a unit, and under a boss.
@export var radius := 0.95
@export var boss_radius := 2.6
## Seconds to flare up, to hold at full glow, and to fade out.
@export var flare_time := 0.15
@export var hold_time := 0.55
@export var fade_time := 0.6
## How deep under the ground the unit's model starts, and how long it takes to rise.
@export var rise_depth := 1.7
@export var rise_time := 0.5
## Circles alive at once; past this the oldest one is reused.
@export var max_circles := 40
@export var lift := 0.05

var _free: Array[MeshInstance3D] = []
var _live: Array[Dictionary] = []  # {mesh, age}


func _ready() -> void:
	EventBus.enemy_spawned.connect(_on_enemy_spawned)


func _on_enemy_spawned(enemy: Node) -> void:
	var unit := enemy as Enemy
	if unit == null or not is_instance_valid(unit) or not unit.is_inside_tree() or unit.has_meta(STANDING):
		return
	var boss := unit.is_boss() or unit.is_in_group(&"boss")
	var ground := unit.global_position
	ground.y += lift
	_show_circle(ground, boss_radius if boss else radius)
	var flying := unit.data != null and unit.data.is_flying
	if not boss and not flying:
		_rise(unit)


func _show_circle(at: Vector3, size: float) -> void:
	var mesh: MeshInstance3D
	if not _free.is_empty():
		mesh = _free.pop_back()
	elif _live.size() >= max_circles:
		mesh = _live.pop_front().mesh
	else:
		mesh = _make_circle()
	(mesh.mesh as PlaneMesh).size = Vector2.ONE * size * 2.0
	mesh.global_position = at
	mesh.visible = true
	_set_glow(mesh, 0.0, 1.0)
	_live.append({"mesh": mesh, "age": 0.0})


## The unit's model starts under the ground and comes up to where it belongs.
func _rise(unit: Enemy) -> void:
	var model := unit.get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	var rest := model.position
	model.position = rest - Vector3.UP * rise_depth
	unit.create_tween().tween_property(model, "position", rest, rise_time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	var total := flare_time + hold_time + fade_time
	for i in range(_live.size() - 1, -1, -1):
		var entry := _live[i]
		entry.age += delta
		var age: float = entry.age
		var mesh: MeshInstance3D = entry.mesh
		if age >= total:
			mesh.visible = false
			_live.remove_at(i)
			_free.append(mesh)
			continue
		var flare := minf(age / flare_time, 1.0)
		var fade := 1.0 - clampf((age - flare_time - hold_time) / fade_time, 0.0, 1.0)
		_set_glow(mesh, flare, fade)


func _make_circle() -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = CIRCLE_SHADER
	material.render_priority = 1
	# No faint mark once faded: the circle is gone with the glow.
	material.set_shader_parameter(&"idle_strength", 0.0)
	material.set_shader_parameter(&"spin_speed", 0.5)
	var mesh := MeshInstance3D.new()
	mesh.mesh = PlaneMesh.new()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.top_level = true
	add_child(mesh)
	return mesh


func _set_glow(mesh: MeshInstance3D, glow: float, fade: float) -> void:
	var material := mesh.material_override as ShaderMaterial
	material.set_shader_parameter(&"glow", glow)
	material.set_shader_parameter(&"fade", fade)
