class_name SkillAimMarker
extends Node3D
## While a phone skill button is held: the ring of the skill's reach round the commander and, at
## the spot it would land, the area it covers (a disc for a thrown skill, a lane for a skill sent
## along a way, the ring itself for a skill round the commander). Drawn on the ground, under the
## commander and the units, so the fox stays on top of its own aim. On PC it follows
## the skill key held to aim (CommanderInput.aiming) and the mouse; on phones PhoneControls drives it.

## Palette `skill_aim_range`, `skill_aim_fill`, `skill_aim_edge`, and `skill_aim_cancel` while the
## finger rests on the cancel button.
@export var range_color := Color("#E5C381", 0.55)
@export var fill_color := Color("#E5C381", 0.28)
@export var edge_color := Color("#E5C381", 0.9)
@export var cancel_color := Color("#9A9A9A", 0.5)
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
		# The shared ring material skips the depth test; here the commander must hide the aim.
		(part.material_override as StandardMaterial3D).no_depth_test = false
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


## Shows the aim of a skill from the commander at from to the landing spot at.
func show_aim(aim: SkillAim, from: Vector3, at: Vector3, cancel := false) -> void:
	show()
	global_transform = Transform3D.IDENTITY
	_ring(_range, from, aim.reach, cancel_color if cancel else range_color)
	_disc.visible = false
	_edge.visible = false
	_lane.visible = false
	match aim.shape:
		SkillAim.Shape.POINT:
			_fill(_disc, at, aim.area, cancel)
			_ring(_edge, at, aim.area, cancel_color if cancel else edge_color)
		SkillAim.Shape.LINE:
			var way := SkillAim.flat_dir(from, at, Vector3.FORWARD)
			var length := Vector2(at.x - from.x, at.z - from.z).length()
			var box := _lane.mesh as BoxMesh
			box.size = Vector3(aim.area * 2.0, 0.02, length)
			_lane.global_transform = Transform3D(Basis.looking_at(way), from + way * length * 0.5 + Vector3.UP * lift)
			_tint(_lane, cancel_color if cancel else fill_color)
			_lane.visible = length > 0.05
		SkillAim.Shape.AROUND:
			_fill(_disc, from, aim.area, cancel)


func hide_aim() -> void:
	hide()


## PC: while a skill key is held, the aim follows the mouse. Greyed while the skill cannot be used
## yet (cooldown, busy), since letting go would then do nothing.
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
	show_aim(aim, commander.global_position, spot, not runner.can_use(slot))


func _ring(part: MeshInstance3D, at: Vector3, radius: float, color: Color) -> void:
	part.visible = radius > 0.0
	var torus := part.mesh as TorusMesh
	torus.outer_radius = maxf(radius, 0.02)
	torus.inner_radius = clampf(radius - ring_width, 0.01, torus.outer_radius)
	part.global_transform = Transform3D(Basis.from_scale(Vector3(1.0, 0.05, 1.0)), at + Vector3.UP * lift)
	_tint(part, color)


func _fill(part: MeshInstance3D, at: Vector3, radius: float, cancel: bool) -> void:
	part.visible = radius > 0.0
	var cylinder := part.mesh as CylinderMesh
	cylinder.top_radius = maxf(radius, 0.02)
	cylinder.bottom_radius = cylinder.top_radius
	part.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * lift)
	_tint(part, cancel_color if cancel else fill_color)


func _tint(part: MeshInstance3D, color: Color) -> void:
	(part.material_override as StandardMaterial3D).albedo_color = color
