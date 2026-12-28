extends Node3D
## A stone thrower aimed by hand, in first person, at something in the sky: the camera rig mounts it as
## its view, holding the attack key draws the winch and letting go looses the stone. The thrower
## (siege_catapult.gd) opens one while there is a target and closes it when the arm is let go; the sight
## asks for that itself (quit) on a dodge, a stun, or once its target is gone.
## The target is a node of TARGET_GROUP with is_sight_target() and hit_spheres().

const Settings := preload("res://levels/inferno/sight/siege_sight_settings.gd")
const Ballistics := preload("res://levels/inferno/sight/siege_ballistics.gd")

## Asks the thrower to give up the arm.
signal quit

const GROUP := &"siege_sight"
const TARGET_GROUP := &"siege_shot_target"
const ATTACK := &"attack"
const DODGE := &"dodge"
const BEADS := 12
const READY_COLOUR := Color(1.0, 0.86, 0.3)
const WAIT_COLOUR := Color(0.7, 0.68, 0.66)
## Seconds the cross of a hit stays on the sight.
const HIT_MARK := 0.25

var settings := preload("res://levels/inferno/sight/siege_sight.tres") as Settings
## How far the winch is drawn, 0 to 1.
var drawn := 0.0
## The attack key is down.
var drawing := false

var _engine: Node3D
var _hero: Node3D
var _target: Node
var _input: CommanderInput
var _rig: CameraRig
var _yaw := 0.0
var _pitch := 0.0
var _gone := 0.0
var _hit_left := 0.0
var _open := false
## What the attack key did before the sight took it.
var _old_override := Callable()
var _model: Node3D
var _model_shown := true
var _beads: MultiMeshInstance3D
var _cross: Control


## The target to aim at by hand, null when there is none or on a phone, which has no way to look round.
static func target_for(tree: SceneTree) -> Node:
	if PhoneInput.enabled:
		return null
	for node in tree.get_nodes_in_group(TARGET_GROUP):
		if node.is_sight_target():
			return node
	return null


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_beads = _make_beads()
	_cross = _make_cross()


## Takes the seat on thrower, looking at target. The sight has to be in the tree.
func open(thrower: Node3D, hero: Node3D, input: CommanderInput, target: Node) -> void:
	_engine = thrower
	_hero = hero
	_target = target
	_input = input
	_open = true
	add_to_group(GROUP)
	var away: Vector3 = target.hit_spheres()[0].at - thrower.global_position
	_yaw = atan2(-away.x, -away.z)
	_pitch = deg_to_rad(settings.pitch_start)
	_old_override = input.attack_override
	input.attack_override = press
	input.attack_release = loose
	input.pinned = true
	_model = hero.get_node_or_null(^"AimPivot/Model") as Node3D
	if _model != null:
		_model_shown = _model.visible
		_model.visible = false
	_rig = get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if _rig != null:
		_rig.mount_view(self)
	EventBus.run_ended.connect(eject.unbind(2))


## Gives back everything it took. Safe to call twice, and on the way out of the tree.
func close() -> void:
	if not _open:
		return
	_open = false
	remove_from_group(GROUP)
	if is_instance_valid(_input):
		_input.attack_override = _old_override
		_input.attack_release = Callable()
		_input.pinned = false
	if is_instance_valid(_model):
		_model.visible = _model_shown
	if is_instance_valid(_rig):
		_rig.unmount_view(self)
	queue_free()


func _exit_tree() -> void:
	close()


func eject() -> void:
	if _open:
		quit.emit()


# ---------------------------------------------------------------- the view (CameraRig.mount_view)

func turn(degrees: Vector2) -> void:
	_yaw = wrapf(_yaw - deg_to_rad(degrees.x), -PI, PI)
	_pitch = clampf(_pitch - deg_to_rad(degrees.y), deg_to_rad(settings.pitch_least), deg_to_rad(settings.pitch_most))


func eye() -> Transform3D:
	var seat := _engine.global_position + Vector3.UP * settings.eye_height - facing() * settings.eye_back
	return Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, 0.0)), seat)


## The way it looks, over the ground.
func facing() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func fov() -> float:
	if _rig != null and _rig.reduced_motion:
		return settings.fov_rest
	return lerpf(settings.fov_rest, settings.fov_drawn, drawn)


func glide_seconds() -> float:
	return settings.glide_seconds


# ---------------------------------------------------------------- the winch

func press() -> void:
	drawing = true


func loose() -> void:
	if not drawing:
		return
	var strength := drawn
	_slack()
	if strength >= settings.least_draw:
		_engine.loose(muzzle(), velocity(strength), settings, _target)


func muzzle() -> Vector3:
	var view := eye()
	return view.origin - view.basis.z * settings.muzzle_ahead - view.basis.y * settings.muzzle_under


func velocity(strength: float) -> Vector3:
	return -eye().basis.z * Ballistics.speed(strength, settings.speed_least, settings.speed_most)


## A stone of ours has met the target.
func mark_hit() -> void:
	_hit_left = HIT_MARK


func _slack() -> void:
	drawing = false
	drawn = 0.0


func _unhandled_input(event: InputEvent) -> void:
	# Not taken: the commander rolls off the arm with the same press.
	if event.is_action_pressed(DODGE):
		eject()


func _process(delta: float) -> void:
	if not _open:
		return
	_hit_left = maxf(0.0, _hit_left - delta)
	delta *= TimeManager.arena_scale
	if _is_thrown_off():
		eject()
		return
	if is_instance_valid(_target) and _target.is_sight_target():
		_gone = 0.0
	else:
		_gone += delta
		if _gone >= settings.linger_seconds:
			eject()
			return
	# A release the game never saw (a pause, a dialog, the window losing focus) looses nothing.
	if drawing and not Input.is_action_pressed(ATTACK):
		_slack()
	if drawing and _engine.ready_to_loose():
		drawn = minf(drawn + delta / settings.draw_seconds, 1.0)
	_show_beads()
	_cross.queue_redraw()


func _is_thrown_off() -> bool:
	if _hero.is_stunned or _hero.is_grabbed() or _hero.is_hazard_held():
		return true
	return _rig != null and (_rig.is_in_boss_intro() or _rig.is_in_hazard_trial())


# ---------------------------------------------------------------- what is drawn

## The first moments of the flight, while the winch is drawn.
func _show_beads() -> void:
	_beads.visible = drawn >= settings.least_draw
	if not _beads.visible:
		return
	var from := muzzle()
	var throw := velocity(drawn)
	for i in BEADS:
		var t := settings.guide_seconds * (i + 1) / BEADS
		_beads.multimesh.set_instance_transform(i,
				Transform3D(Basis(), Ballistics.point(from, throw, settings.gravity, t)))


func _make_beads() -> MultiMeshInstance3D:
	var bead := SphereMesh.new()
	bead.radius = 0.05
	bead.height = 0.1
	bead.radial_segments = 6
	bead.rings = 3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = READY_COLOUR
	bead.material = paint
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = bead
	many.instance_count = BEADS
	var beads := MultiMeshInstance3D.new()
	beads.multimesh = many
	beads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beads.visible = false
	add_child(beads)
	return beads


func _make_cross() -> Control:
	var layer := CanvasLayer.new()
	add_child(layer)
	var cross := Control.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cross.draw.connect(_paint_cross)
	layer.add_child(cross)
	return cross


## The cross, the ring of the draw round it, a pip for each stone left and the mark of a hit.
func _paint_cross() -> void:
	if not _open:
		return
	var at := _cross.size * 0.5
	var colour := READY_COLOUR if _engine.ready_to_loose() else WAIT_COLOUR
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_cross.draw_line(at + way * 5.0, at + way * 13.0, colour, 2.0)
	_cross.draw_circle(at, 1.5, colour)
	if drawn > 0.0:
		_cross.draw_arc(at, 22.0, -PI / 2.0, -PI / 2.0 + TAU * drawn, 32, colour, 3.0)
	for i in _engine.stones:
		_cross.draw_circle(at + Vector2((i - (_engine.stones - 1) * 0.5) * 14.0, 40.0), 4.0, colour)
	if _hit_left > 0.0:
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_cross.draw_line(at + way * 8.0, at + way * 17.0, Color.WHITE, 3.0)
