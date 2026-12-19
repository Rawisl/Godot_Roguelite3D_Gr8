class_name SkillAimMarker
extends Node3D
## While a phone skill button is held: the area the skill would cover. A thrown skill shows the ring
## of its reach round the commander and a disc where it would land, a skill sent straight ahead only
## an arrow lane, a skill round the commander only the disc round it. Drawn on the ground, under the
## commander and the units, so the fox stays on top of its own aim. On PC it follows
## the skill key held to aim (CommanderInput.aiming) and the mouse; on phones PhoneControls drives it.

## READY: letting go casts. COOLDOWN: the skill still waits. CANCEL: letting go does nothing for
## another reason (finger on the cancel button, no enemy in reach, commander busy or stunned).
enum State { READY, COOLDOWN, CANCEL }

## Palette `skill_aim_ready`, `skill_aim_cooldown` and `skill_aim_cancel`, one colour for the whole
## marker. Fade and ornament are in art/materials/skill_aim_disc.tres and skill_aim_lane.tres.
@export var ready_color := Color("#00E5FF")
@export var cooldown_color := Color("#FF2D2D")
@export var cancel_color := Color("#9A9A9A", 0.55)
@export var ring_width := 0.12
@export var lift := 0.06

@onready var _range: MeshInstance3D = $Range
@onready var _disc: MeshInstance3D = $Disc
@onready var _edge: MeshInstance3D = $Edge
@onready var _lane: MeshInstance3D = $Lane


func _ready() -> void:
	add_to_group(&"skill_aim_marker")
	top_level = true
	for part: MeshInstance3D in [_range, _disc, _edge, _lane]:
		part.mesh = part.mesh.duplicate()
		part.material_override = part.material_override.duplicate()
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ring: MeshInstance3D in [_range, _edge]:
		# The shared ring material skips the depth test; here the commander must hide the aim.
		(ring.material_override as StandardMaterial3D).no_depth_test = false
	hide()


## Shows the aim of a skill from the commander at from to the landing spot at.
func show_aim(aim: SkillAim, from: Vector3, at: Vector3, state := State.READY) -> void:
	var color := _color_of(state)
	show()
	global_transform = Transform3D.IDENTITY
	_range.visible = false
	_disc.visible = false
	_edge.visible = false
	_lane.visible = false
	match aim.shape:
		SkillAim.Shape.POINT:
			_ring(_range, from, aim.reach, color)
			_fill_disc(at, aim.area, color)
			_ring(_edge, at, aim.area, color)
		SkillAim.Shape.LINE:
			var way := SkillAim.flat_dir(from, at, Vector3.FORWARD)
			var length := Vector2(at.x - from.x, at.z - from.z).length() if aim.follows_spot else aim.length
			_fill_lane(from, way, length, aim.area, color)
		SkillAim.Shape.AROUND:
			_fill_disc(from, aim.area, color)
			_ring(_edge, from, aim.area, color)


func hide_aim() -> void:
	hide()


## PC: while a skill key is held, the aim follows the mouse.
func _process(_delta: float) -> void:
	if PhoneInput.enabled:
		return
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var input := commander.get(&"_cmd_input") as CommanderInput if commander != null else null
	if input == null or input.aiming == &"" or TimeManager.is_paused \
			or (commander.has_method(&"is_hazard_held") and commander.is_hazard_held()):
		if visible:
			hide_aim()
		return
	var runner := commander.get(&"skill_runner") as SkillRunner
	var slot := CommanderInput.SKILLS.find(input.aiming)
	var aim := SkillAim.of(runner, slot)
	if aim == null:
		hide_aim()
		return
	var facing: Vector3 = commander.get(&"aim_dir")
	# Until the mouse moves, the aim stays where the target picked at the press stood.
	var spot: Vector3 = input.locked_spot(commander, slot) if input.aim_locked() else Vector3.INF
	if not spot.is_finite():
		var wish: Vector3 = commander.get(&"aim_point")
		if not wish.is_finite():
			wish = commander.global_position + facing * aim.reach
		spot = aim.landing(runner.get_skill_id(slot), commander, wish, facing)
	show_aim(aim, commander.global_position, spot, state_of(commander, slot, input.buffer_time))


## How the aim of the skill in a slot looks now: red on cooldown, grey when letting go would not
## cast (commander.can_cast_skill, which the cast itself asks too). early_by: see there.
static func state_of(commander: Node3D, slot: int, early_by := 0.0) -> State:
	var runner := commander.get(&"skill_runner") as SkillRunner
	if runner != null and runner.get_cooldown_left(slot) > 0.0:
		return State.COOLDOWN
	return State.READY if commander.call(&"can_cast_skill", slot, early_by) else State.CANCEL


func _color_of(state: State) -> Color:
	match state:
		State.COOLDOWN:
			return cooldown_color
		State.CANCEL:
			return cancel_color
	return ready_color


func _ring(part: MeshInstance3D, at: Vector3, radius: float, color: Color) -> void:
	part.visible = radius > 0.0
	var torus := part.mesh as TorusMesh
	torus.outer_radius = maxf(radius, 0.02)
	torus.inner_radius = clampf(radius - ring_width, 0.01, torus.outer_radius)
	part.global_transform = Transform3D(Basis.from_scale(Vector3(1.0, 0.05, 1.0)), at + Vector3.UP * lift)
	(part.material_override as StandardMaterial3D).albedo_color = color


func _fill_disc(at: Vector3, radius: float, color: Color) -> void:
	_disc.visible = radius > 0.0
	(_disc.mesh as PlaneMesh).size = Vector2.ONE * maxf(radius, 0.02) * 2.0
	_disc.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * lift)
	var fill := _disc.material_override as ShaderMaterial
	fill.set_shader_parameter(&"radius", maxf(radius, 0.02))
	fill.set_shader_parameter(&"aim_color", color)


## The lane starts at the commander and points along way.
func _fill_lane(from: Vector3, way: Vector3, length: float, half_width: float, color: Color) -> void:
	_lane.visible = length > 0.0 and half_width > 0.0
	if not _lane.visible:
		return
	(_lane.mesh as PlaneMesh).size = Vector2(half_width * 2.0, length)
	_lane.global_transform = Transform3D(Basis.looking_at(way), from + way * length * 0.5 + Vector3.UP * lift)
	var fill := _lane.material_override as ShaderMaterial
	fill.set_shader_parameter(&"half_width", half_width)
	fill.set_shader_parameter(&"lane_length", length)
	fill.set_shader_parameter(&"aim_color", color)
