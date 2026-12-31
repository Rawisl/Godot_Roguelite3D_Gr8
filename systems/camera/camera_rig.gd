class_name CameraRig
extends Node3D
## Camera focus on the ground plane; it follows the commander. Runs on TimeManager's real-time clock, so it ignores the game speed and keeps
## working while paused. Since Update 1 the wave phases (PREP, waves, the boss) never move the
## camera or change its view: the run opens top-down and only view_toggle_key changes the view
##. The boss intro holds the camera where it is, with its input blocked, and lets it run
## on from there when the intro ends, without a glide.
## The same camera is a third-person view the player turns on and off with view_toggle_key (a
## physical key, read like free_cursor_key). It never works in
## the boss intro. Each time it comes on it starts along the corridor toward
## the enemies with the numbers of corridor_chase. Switching is a hard cut both ways;
## Every view change is sent on
## EventBus.camera_view_changed.
## The Hazard Trial crossing is always shown top-down, far out to show the fall, and the room stays
## top-down until its pillars are up. Then it takes the view the arena had: third-person eases in
## with the room's settings, and view_toggle_key works there too. The top-down view
## of the room turns the rig so the pads sit at the top middle of the screen, pulls out to the
## room's top_down_size and looks a little past the commander toward the pads; the rig turns back
## on the way out.
## Walking into the fortress quarter changes nothing: the angle, the size and the view stay as they
## were, and only the focus limits reach far enough to take the quarter in.

const SwordOverlay := preload("res://art/vfx/sword_impact_overlay.gd")
## Sources of a screen shake that make it an impact shake: see impact_offset_scale.
const IMPACT_SOURCES: Array[StringName] = [&"skill_impact", &"boss_impact"]
## Sources of a screen shake that are a boss's: see boss_shake_share.
const BOSS_SOURCES: Array[StringName] = [&"boss_impact", &"boss", &"boss_break", &"boss_phase", &"enrage", &"stomp", &"necromancer", &"cave_boss"]
const DEFAULT_VIEW_TOGGLE_KEY: Key = KEY_T
const NO_BODIES: Array[RID] = []
const STATE_BOSS_INTRO := &"BOSS_INTRO"
const STATE_HAZARD_TRIAL := &"HAZARD_TRIAL"
const FRAME_FRONTLINE := &"FRONTLINE"
const FRAME_BOSS_INTRO := &"BOSS_INTRO"
const FRAME_HAZARD_TRIAL := &"HAZARD_TRIAL"
const VIEW_TOP_DOWN := &"TOP_DOWN"
const VIEW_THIRD_PERSON := &"THIRD_PERSON"
## Real seconds of the ease from the isometric framing of the fall into the chase.
const CHASE_BLEND_TIME := 0.9
const REALM_TRANSITION :=preload("res://systems/camera/hazard_realm_transition.gd")

## Phones see a little more of the field around the commander.
const PHONE_ZOOM := 1.12
## Seconds for the focus and the ortho size to glide.
@export var transition_time: float = 0.5
## Smoothing time constant of the Frontline follow.
@export var follow_smoothing: float = 0.15
## Limits the focus and supplies the ortho sizes. Without it the focus is unlimited
## and the camera size is left alone.
@export var bounds: CameraBounds
## Replaces every glide with an instant cut. Also set through the "reduced_motion" setting.
@export var reduced_motion: bool = false

@export_group("Screen shake")
## Cap of the shake in metres on screen, reached when trauma is 1.
@export var shake_max_offset: float = 0.35
## Trauma lost per real second. Trauma 1 settles in 1 / shake_decay seconds.
@export var shake_decay: float = 2.0
## How fast the camera wobbles, in cycles per second.
@export var shake_frequency: float = 15.0
## 1 normal, 0.5 reduced, 0 off, from the Accessibility tab. Also set through the "screen_shake" setting.
@export_range(0.0, 1.0) var shake_scale: float = 1.0
## An impact shake (EventBus.screen_shake_requested with a source of IMPACT_SOURCES, the heaviest skill and boss hits): the
## offset is this many times the ordinary one, it settles slower, wobbles slower so each swing reads as a blow, and
## does not fade while a hit stop holds the game, so the full force lands as the game moves again.
@export var impact_offset_scale: float = 3.0
@export var impact_decay: float = 1.2
@export var impact_frequency: float = 10.0
## A kick (EventBus.camera_kick_requested): the view is shoved at once the way a blow went, at most so many metres on
## screen, waits out a hit stop there and springs back. How fast it does, and how soon it is still (1 without a swing).
@export var kick_max: float = 0.9
@export var kick_pace: float = 21.0
@export_range(0.1, 1.0) var kick_drag: float = 0.55
## How far a boss shakes and kicks the view, as a share of what its blows ask for. However many of them fall together,
## they never shake it farther than this share of the cap.
@export_range(0.0, 1.0) var boss_shake_share: float = 0.5

@export_group("Corridor chase")
## Numbers of the third-person view in the corridor. Without it the view cannot be turned on.
@export var corridor_chase: ChaseCameraSettings = preload("res://data/config/corridor_chase_camera.tres")
## Turns the third-person view on and off.
@export var view_toggle_key: Key = DEFAULT_VIEW_TOGGLE_KEY

@export_group("Boss intro")
## Where the boss appears. Empty = the node in group "boss_spawn_point", then the spawn zone.
@export var boss_spawn_point: Node3D

@export_group("Hazard aim")
## Degrees the chase camera turns per screen pixel of mouse motion.
@export var mouse_sensitivity: float = 0.15
## Held, it gives the cursor back in the room, for the Leave button.
@export var free_cursor_key: Key = KEY_ALT
@export var crosshair_color := Color(1, 1, 1, 0.85)
## Length of each arm of the crosshair and its thickness, in pixels of the 1920x1080 screen.
@export var crosshair_size: float = 16.0
@export var crosshair_thickness: float = 2.0

var _home: Vector3
var _state: StringName = &""
var _glide_from: Vector3
var _glide_to: Vector3
var _glide_total: float = 0.0
var _glide_left: float = 0.0
var _size_from: float = 0.0
var _size_to: float = 0.0
var _size_total: float = 0.0
var _size_left: float = 0.0
var _last_real_time: float = 0.0
var _camera: Camera3D
var _sword_overlay: SwordOverlay
var _trauma: float = 0.0
## True while the trauma comes from an impact shake.
var _impact: bool = false
var _shake_time: float = 0.0
var _kick := Vector2.ZERO
var _kick_speed := Vector2.ZERO
## True while the state is BOSS_INTRO: the camera holds still and its input is blocked.
var _intro: bool = false
var _last_game_time: float = 0.0
var _hazard: bool = false
var _crossing_origin := Vector3.INF
var _crossing: REALM_TRANSITION
var _realm_effect: REALM_TRANSITION
var _frame: StringName = &""
var _chase: Camera3D
## True while ChaseCamera is the view in the Hazard Trial room.
var _chase_on: bool = false
var _room: HazardRoom
var _orbit := ChaseCameraOrbit.new()
var _fade := ChaseCameraFade.new()
## The commander's place at the last chase tick, to tell a teleport from a step.
var _last_chase_focus: Vector3 = Vector3.INF
## The ease from the far isometric framing into the chase after a Hazard Trial crossing.
var _blend_from := Transform3D.IDENTITY
var _blend_fov_from: float = 60.0
var _blend_fov_to: float = 60.0
var _blend_total: float = 1.0
var _blend_left: float = 0.0
## A commander move bigger than this in one tick cuts the chase onto it instead of following.
var _teleport_snap_distance: float = 3.0
## True while the rig holds the cursor captured.
var _captured: bool = false
var _crosshair: CanvasLayer
## A node looking for the player from a seat of its own (mount_view), null when none; its camera, and
## the pose and fov the glide onto the seat started from.
var _mounted: Node
var _seat: Camera3D
var _seat_from := Transform3D.IDENTITY
var _seat_fov_from := 60.0
var _seat_blend := 0.0
var _seat_total := 1.0
## True once the player turned the third-person view on in the corridor; kept through PREP and the
## boss intro, which show the top-down view meanwhile.
var _third_person_chosen: bool = false
## True from the start of the Hazard Trial crossing until the pillars are up: the view is top-down
## whatever the player chose, so the fall and the rising pillars are seen whole.
var _room_intro: bool = false
## The view sent last on camera_view_changed.
var _view: StringName = &""
## True after the run ended: the end screens need the cursor.
var _run_over: bool = false
## Yaw of the rig outside the Hazard room, and the turn toward the room's own yaw.
var _home_yaw: float = 0.0
var _yaw_from: float = 0.0
var _yaw_to: float = 0.0
var _yaw_left: float = 0.0
## A spot the view was sent to (show_spot), held instead of following the commander; INF when none.
var _spot := Vector3.INF
## The ally the player looks at (EventBus.ally_view_changed) in place of the commander; null for none.
var _watched: Node3D
## True while a glide to or back from a spot runs: it may cross the walls, so the limits must not
## hold it.
var _spot_glide := false
## Steps the view back for a great blow, on top of everything else.
var _pull_back := CameraPullBack.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After the commander's move_and_slide, so the follow reads this tick's position.
	process_physics_priority = 100
	add_to_group(&"camera_rig")
	_home = position
	_home_yaw = rotation.y
	_camera = find_child("*", true, false) as Camera3D
	_make_chase_camera()
	_make_crosshair()
	_sword_overlay = SwordOverlay.new()
	add_child(_sword_overlay)
	_last_real_time = TimeManager.real_time
	_last_game_time = TimeManager.game_time
	# Settings changed in the menus before this run started.
	reduced_motion = bool(GameState.get_setting(&"reduced_motion", reduced_motion))
	shake_scale = clampf(float(GameState.get_setting(&"screen_shake", shake_scale)), 0.0, 1.0)
	if _camera != null and bounds != null:
		_camera.size = _target_size()
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.ally_view_changed.connect(_on_ally_view_changed)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.screen_shake_requested.connect(_on_screen_shake_requested)
	EventBus.camera_kick_requested.connect(_on_camera_kick_requested)
	EventBus.camera_pull_back_requested.connect(_on_camera_pull_back_requested)
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.hazard_trial_crossing_started.connect(_on_crossing_started)
	EventBus.hazard_trial_crossing_cancelled.connect(_on_crossing_cancelled)
	EventBus.hazard_trial_entered.connect(_on_hazard_trial_entered)
	EventBus.hazard_trial_intro_finished.connect(_on_hazard_intro_finished)
	EventBus.hazard_trial_exited.connect(_on_hazard_trial_exited)
	_update_frame()
	_update_view()


## Never leaves the cursor captured behind, for example when the run scene is freed.
func _exit_tree() -> void:
	_fade.restore()
	if not _captured:
		return
	_captured = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func is_gliding() -> bool:
	return _glide_left > 0.0 or _size_left > 0.0


## True from the start of BOSS_INTRO until the state after it begins. The camera does not pan to
## the boss.
func is_in_boss_intro() -> bool:
	return _intro


## True from entering the Hazard Trial room until leaving it.
func is_in_hazard_trial() -> bool:
	return _hazard


## True while the rig holds the cursor captured for the chase view.
func is_cursor_captured() -> bool:
	return _captured


## True while a perspective view shows the game: ChaseCamera (the Hazard Trial room, the corridor view)
## or a mounted seat.
func is_third_person() -> bool:
	return _chase_on or _mounted != null


## Shows the game from view until unmount_view: its eye() and fov() drive a camera of the rig each frame,
## and the captured mouse goes to its turn(degrees). The view shown before comes back afterwards.
func mount_view(view: Node) -> void:
	var from := _view_camera()
	if _seat == null:
		_make_seat_camera()
	_seat_blend = 0.0 if reduced_motion or from == null else float(view.glide_seconds())
	_seat_total = maxf(_seat_blend, 0.001)
	if from != null:
		_seat_from = from.global_transform
		_seat_fov_from = from.fov if from.projection == Camera3D.PROJECTION_PERSPECTIVE else view.fov()
	_stop_shake()
	_mounted = view
	_place_seat(0.0)
	_seat.current = true
	_update_cursor()
	_show_crosshair()
	_update_view()


func unmount_view(view: Node) -> void:
	if _mounted != view:
		return
	_stop_shake()
	_mounted = null
	var back := _chase if _chase_on else _camera
	if back != null and back.is_inside_tree():
		back.current = true
	_update_cursor()
	_show_crosshair()
	_update_view()


func _make_seat_camera() -> void:
	_seat = Camera3D.new()
	_seat.name = "SeatCamera"
	_seat.far = 200.0
	# Placed every rendered frame, so the look follows the mouse at once.
	_seat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_seat.top_level = true
	add_child(_seat)


func _place_seat(real_delta: float) -> void:
	var pose: Transform3D = _mounted.eye()
	var fov: float = _mounted.fov()
	if _seat_blend > 0.0:
		_seat_blend = maxf(_seat_blend - real_delta, 0.0)
		var t := smoothstep(0.0, 1.0, 1.0 - _seat_blend / _seat_total)
		pose = Transform3D(_seat_from.basis.orthonormalized().slerp(pose.basis, t), _seat_from.origin.lerp(pose.origin, t))
		fov = lerpf(_seat_fov_from, fov, t)
	_seat.global_transform = pose
	_seat.fov = fov


## The rig's own cross, hidden while a seat draws its own.
func _show_crosshair() -> void:
	if _crosshair != null:
		_crosshair.visible = _captured and _mounted == null


## True while the player has the corridor third-person view turned on, even when PREP or the boss
## intro shows the top-down view meanwhile.
func is_third_person_chosen() -> bool:
	return _third_person_chosen


## The top-down view's camera, whether or not it is the one shown.
func get_top_down_camera() -> Camera3D:
	return _camera


## The view sent last on camera_view_changed: TOP_DOWN or THIRD_PERSON.
func get_view() -> StringName:
	return _view


## Turns the corridor third-person view on or off. Does nothing where it is not allowed: no
## settings, the Hazard Trial until its pillars are up, the boss intro, the end of the run, pause or
## a dialog.
func toggle_view() -> void:
	if PhoneInput.enabled or _mounted != null:
		return
	if corridor_chase == null or _room_intro:
		return
	if _intro or _run_over:
		return
	if TimeManager.is_paused or ScreenManager.has_dialog():
		return
	# Practice can require a specific direction, even between two inputs in one frame.
	var guide := BeginnerRun.find(get_tree())
	if guide != null and guide.locks_view(_third_person_chosen):
		return
	_third_person_chosen = not _third_person_chosen
	_sync_corridor_chase()


## The frame sent last on camera_frame_changed: FRONTLINE, OVERVIEW, BOSS_INTRO or HAZARD_TRIAL.
func get_frame() -> StringName:
	return _frame


## Where the boss appears, on the camera's ground plane: the boss_spawn_point marker, else the
## spawn zone, else the camera's home.
func get_boss_focus() -> Vector3:
	var marker := boss_spawn_point
	if marker == null and is_inside_tree():
		marker = get_tree().get_first_node_in_group(&"boss_spawn_point") as Node3D
		if marker == null:
			marker = get_tree().get_first_node_in_group(&"spawn_zone") as Node3D
	if marker == null:
		return _home
	var p := marker.global_position
	var focus := Vector3(p.x, _home.y, p.z)
	return bounds.clamp_focus(focus, false) if bounds != null else focus


## Adds trauma in 0..1; hits close together stack up to the cap instead of adding up.
func add_shake(intensity: float) -> void:
	if shake_scale <= 0.0 or intensity <= 0.0:
		return
	_trauma = minf(_trauma + intensity, 1.0)


## The same as add_shake, but a heavy impact shake (see impact_offset_scale).
func add_impact_shake(intensity: float) -> void:
	if shake_scale <= 0.0 or intensity <= 0.0:
		return
	_trauma = minf(_trauma + intensity, 1.0)
	_impact = true


## Shoves the view by metres of the world. The largest of several counts, they do not add up.
func add_kick(push: Vector3) -> void:
	var cam := _view_camera()
	if cam == null or shake_scale <= 0.0 or reduced_motion:
		return
	var side := cam.global_basis.orthonormalized()
	var shove := (Vector2(push.dot(side.x), push.dot(side.y)) * shake_scale).limit_length(kick_max)
	if shove.length() < _kick.length():
		return
	_kick = shove
	_kick_speed = Vector2.ZERO


func get_shake_offset() -> Vector2:
	var cam := _view_camera()
	if cam == null:
		return Vector2.ZERO
	return Vector2(cam.h_offset, cam.v_offset)


## Mouse motion turns the chase view and the wheel zooms it while the cursor is captured. Read in
## _input so a GUI control in the middle of the screen cannot swallow it.
func _input(event: InputEvent) -> void:
	# The boss intro freezes the view: no turning or zooming until the fight starts.
	if not _captured or _intro or _crossing_origin.is_finite():
		return
	if OS.has_feature("web") and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Chrome may require a fresh click after the previous wave released pointer lock.
		if _wants_captured_cursor() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _mounted != null:
			_mounted.turn(motion.screen_relative * mouse_sensitivity)
		else:
			_turn_chase(motion.screen_relative)
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or _mounted != null:
		return
	# Touchpads send part notches through factor; a plain wheel sends 0 or 1.
	var notches := button.factor if button.factor > 0.0 else 1.0
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_zoom_chase(-notches)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_zoom_chase(notches)


func _unhandled_input(event: InputEvent) -> void:
	if _is_view_toggle(event):
		toggle_view()
		get_viewport().set_input_as_handled()
		return


func _is_view_toggle(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	return key.physical_keycode == view_toggle_key


## Where the camera goes: the commander.
## Glides the view to a spot of the arena and widens it, then holds it there instead of following
## the commander until release_spot(). The tutorial shows the Fortress under attack this way.
func show_spot(point: Vector3, size_scale: float = 1.0, duration: float = 0.8) -> void:
	# The arena's limits alone: the spot is out on the field, wherever the commander is.
	var focus := Vector3(point.x, _home.y, point.z)
	_glide_to_spot(bounds.clamp_focus(focus, true) if bounds != null else focus, size_scale, duration)


## As show_spot, for something on the walls: it comes to the middle of the screen at its own height,
## past the limits of the arena.
func show_wall_spot(point: Vector3, duration: float = 0.8, size_scale: float = 1.0) -> void:
	var view := -global_basis.z if _camera == null else -_camera.global_basis.z
	var drop := (_home.y - point.y) / view.y if absf(view.y) > 0.001 else 0.0
	var focus := point + view * drop
	_glide_to_spot(Vector3(focus.x, _home.y, focus.z), size_scale, duration)


func _glide_to_spot(spot: Vector3, size_scale: float, duration: float) -> void:
	_spot = spot
	_glide_from = position
	_glide_to = _spot
	_spot_glide = true
	_glide_total = maxf(duration, 0.001)
	_glide_left = 0.0 if reduced_motion else _glide_total
	if reduced_motion:
		position = _spot
	_glide_size_to(_target_size() * size_scale)


## Glides back to the commander and its usual size after show_spot().
func release_spot(duration: float = 0.8) -> void:
	if not _spot.is_finite():
		return
	_spot = Vector3.INF
	_spot_glide = true
	_glide_to_focus(duration)
	_glide_size()


## Whom the camera follows: the ally the player looks at, else the commander.
func _followed() -> Node3D:
	if is_instance_valid(_watched) and _watched.is_inside_tree():
		return _watched
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _on_ally_view_changed(_slot: int, hero: Node3D) -> void:
	_watched = hero
	if _intro or _hazard or _spot.is_finite():
		return
	if _chase_on:
		_snap_chase()
	else:
		_glide_to_focus(transition_time)


func get_default_focus() -> Vector3:
	var commander := _followed()
	if commander != null:
		return _clamped(Vector3(commander.global_position.x, _home.y, commander.global_position.z))
	return _home


func _process(_delta: float) -> void:
	_update_cursor()
	var real_delta := _real_delta()
	var game_delta := _game_delta()
	_pull_back.undo()
	_move_view(real_delta)
	if _intro or _mounted != null or _crossing_origin.is_finite():
		_pull_back.drop()
	else:
		_pull_back.apply(_view_camera(), game_delta)


func _move_view(real_delta: float) -> void:
	if _mounted != null:
		_place_seat(real_delta)
	if _crossing_origin.is_finite():
		return
	# The boss intro holds the rendered view too: a shake or a zoom glide already running keeps
	# its offsets and its size until the intro ends, then goes on from there.
	if not (_intro and not _hazard):
		_update_shake(real_delta)
		_update_size(real_delta)
	if _hazard or _chase_on or _intro:
		return
	if _glide_left > 0.0:
		_update_glide(real_delta)


func _physics_process(_delta: float) -> void:
	# Real seconds covered by one physics tick. Ticks come at a fixed real rate whatever the game speed, and
	# the tick's own delta must not be divided by Engine.time_scale: a hit stop set earlier in the same tick
	# would make it fifty ticks long and throw the camera onto the commander.
	_follow(1.0 / Engine.physics_ticks_per_second)


## Frontline follow, and the chase view in the Hazard Trial room and the corridor. It must step with the
## commander's physics ticks: sampling the commander once per rendered frame mixes two clocks
## and makes it shake on screen.
func _follow(real_delta: float) -> void:
	if _crossing_origin.is_finite():
		return
	_update_yaw(real_delta)
	if _chase_on:
		_follow_chase(real_delta)
		return
	if _hazard and is_instance_valid(_room):
		var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
		if commander != null:
			var weight := 1.0 - exp(-real_delta / maxf(follow_smoothing, 0.001))
			position = position.lerp(_chase_focus(commander), weight)
		return
	# A hit stop holds the follow too, so the view does not slide while the game stands still.
	if _intro or _glide_left > 0.0 or _spot.is_finite() or TimeManager.is_hit_stopped():
		return
	var weight := 1.0 - exp(-real_delta / maxf(follow_smoothing, 0.001))
	position = _clamped(position.lerp(get_default_focus(), weight))


func _real_delta() -> float:
	var now := TimeManager.real_time
	var real_delta := maxf(now - _last_real_time, 0.0)
	_last_real_time = now
	return real_delta


## Game seconds since the last frame: stops while paused and follows x2 / x3.
func _game_delta() -> float:
	var now := TimeManager.game_time
	var game_delta := maxf(now - _last_game_time, 0.0)
	_last_game_time = now
	return game_delta


func _update_glide(real_delta: float) -> void:
	_glide_left = maxf(_glide_left - real_delta, 0.0)
	var progress := 1.0 - _glide_left / _glide_total
	# The target moves with the commander, so it is read again every frame.
	_glide_to = _spot if _spot.is_finite() else get_default_focus()
	var at := _glide_from.lerp(_glide_to, _ease_out(progress))
	position = at if _spot_glide else _clamped(at)
	if _glide_left <= 0.0:
		_spot_glide = false


func _update_size(real_delta: float) -> void:
	if _size_left <= 0.0 or _camera == null:
		return
	_size_left = maxf(_size_left - real_delta, 0.0)
	var progress := 1.0 - _size_left / _size_total
	_camera.size = lerpf(_size_from, _size_to, _ease_out(progress))


## Moves the view through the camera's h_offset and v_offset, so the focus, the follow and the
## glides never see the shake. Squared trauma keeps small hits subtle. It acts on the camera
## that shows the game now.
func _update_shake(real_delta: float) -> void:
	var cam := _view_camera()
	if cam == null:
		return
	_spring_kick(real_delta)
	if _trauma <= 0.0 and _kick == Vector2.ZERO:
		_impact = false
		if cam.h_offset != 0.0 or cam.v_offset != 0.0:
			cam.h_offset = 0.0
			cam.v_offset = 0.0
		return
	if not (_impact and TimeManager.is_hit_stopped()):
		_trauma = maxf(_trauma - (impact_decay if _impact else shake_decay) * real_delta, 0.0)
	_shake_time += real_delta
	var amount := shake_max_offset * shake_scale * _trauma * _trauma * (impact_offset_scale if _impact else 1.0)
	var phase := _shake_time * TAU * (impact_frequency if _impact else shake_frequency)
	cam.h_offset = _kick.x + amount * (0.6 * sin(phase) + 0.4 * sin(phase * 2.3 + 1.7))
	cam.v_offset = _kick.y + amount * (0.6 * sin(phase * 1.3 + 0.5) + 0.4 * sin(phase * 2.9 + 2.9))


## The kick on its way back, held where it is while a hit stop runs.
func _spring_kick(real_delta: float) -> void:
	if _kick == Vector2.ZERO or TimeManager.is_hit_stopped():
		return
	var steps := clampi(ceili(real_delta / 0.008), 1, 12)
	var step := minf(real_delta, 0.1) / steps
	for i in steps:
		_kick_speed += (-_kick * kick_pace * kick_pace - _kick_speed * 2.0 * kick_pace * kick_drag) * step
		_kick += _kick_speed * step
	if _kick.length() < 0.004 and _kick_speed.length() < 0.05:
		_kick = Vector2.ZERO
		_kick_speed = Vector2.ZERO


## Clears the offset of both cameras, since the view may be about to switch between them.
func _stop_shake() -> void:
	_trauma = 0.0
	_impact = false
	_kick = Vector2.ZERO
	_kick_speed = Vector2.ZERO
	for cam: Camera3D in [_camera, _chase, _seat]:
		if cam == null:
			continue
		cam.h_offset = 0.0
		cam.v_offset = 0.0


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


## Fast at first, settling at the end.
func _ease_out(progress: float) -> float:
	return 1.0 - pow(1.0 - progress, 3.0)


func _glide_to_focus(duration: float) -> void:
	_glide_from = position
	_glide_to = get_default_focus()
	# Already there (for example right after a cut): no glide, so panning is free at once.
	if reduced_motion or _flat_distance(_glide_from, _glide_to) < 0.01:
		position = _glide_to
		_glide_left = 0.0
		return
	_glide_total = maxf(duration, 0.001)
	_glide_left = _glide_total


func _glide_size() -> void:
	if _camera == null or bounds == null:
		return
	_glide_size_to(_target_size())


func _glide_size_to(target: float) -> void:
	if _camera == null:
		return
	_pull_back.undo()
	_size_to = target
	if reduced_motion or absf(_camera.size - _size_to) < 0.01:
		_camera.size = _size_to
		_size_left = 0.0
		return
	_size_from = _camera.size
	_size_total = maxf(transition_time, 0.001)
	_size_left = _size_total


func _target_size() -> float:
	return bounds.camera_size_frontline * (PHONE_ZOOM if PhoneInput.enabled else 1.0)


## The arena's limits, stretched over the fortress quarter so the follow carries on through the gate.
func _clamped(focus: Vector3) -> Vector3:
	if bounds == null:
		return focus
	var rect := bounds.get_rect(true)
	var area := TownArea.find(get_tree()) if is_inside_tree() else null
	if area != null and area.camera_bounds != null:
		rect = rect.merge(area.camera_bounds.get_rect(true))
	return Vector3(clampf(focus.x, rect.position.x, rect.end.x), focus.y,
			clampf(focus.z, rect.position.y, rect.end.y))


## A walk through the gate is followed like any step. A commander set down somewhere else (the
## scroll, a revive) is cut to; the chase view does that by itself.
func _on_town_state_changed(_inside: bool) -> void:
	if _intro or _hazard or _chase_on or _spot.is_finite():
		return
	var focus := _commander_focus()
	if _flat_distance(position, focus) <= _teleport_snap_distance:
		return
	_glide_left = 0.0
	position = focus


## Wave phases never move the camera or change its view. BOSS_INTRO only holds it still.
## The Hazard Trial cuts into the room; only hazard_trial_exited cuts back out.
func _on_state_changed(new_state: StringName) -> void:
	_state = new_state
	_intro = new_state == STATE_BOSS_INTRO
	if new_state == STATE_HAZARD_TRIAL:
		_enter_hazard()
		return
	if _hazard:
		# The room runs alongside the arena: only hazard_trial_exited leaves it.
		return
	_update_frame()
	_sync_corridor_chase()


func _on_crossing_started(origin: Vector3) -> void:
	# Before the capture: the arena frame has to come from the camera that shows the fall.
	_room_intro = true
	_sync_corridor_chase()
	reset_physics_interpolation()
	_crossing_origin = origin
	_room = get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom
	var view := _view_camera()
	if reduced_motion or DisplayServer.get_name() == "headless" or get_window().mode == Window.MODE_MINIMIZED:
		return
	if view == null or _room == null:
		return
	_crossing = _get_realm_effect()
	if _room.reveal_arena_during_entry:
		_crossing.capture(view)


## Reserve the capture target while the run is still behind the loading fade.
func warm_hazard_capture() -> void:
	var room := get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom
	var view := _view_camera()
	if not reduced_motion and room != null and room.reveal_arena_during_entry and view != null:
		_get_realm_effect().capture(view)


func _get_realm_effect() -> REALM_TRANSITION:
	if _realm_effect == null:
		_realm_effect = REALM_TRANSITION.new()
		add_child(_realm_effect)
	return _realm_effect


## The commander has already moved into the room when the signal arrives.
func _on_hazard_trial_entered(_wave_index: int, _enemy_types: Array) -> void:
	if _crossing_origin.is_finite():
		_enter_from_current_view()
		return
	_enter_hazard()
	_snap_chase()
	if _hazard and not _chase_on and is_instance_valid(_room):
		position = _chase_focus(get_tree().get_first_node_in_group(&"commander") as Node3D)
		reset_physics_interpolation()


func _enter_from_current_view() -> void:
	_hazard = true
	_glide_left = 0.0
	_size_left = 0.0
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander != null:
		global_position += commander.global_position - _crossing_origin
		reset_physics_interpolation()
		_last_chase_focus = _chase_focus(commander)
	_update_frame()
	if _crossing != null and commander != null:
		_crossing.reveal(_view_camera(), commander.global_position, _room).finished.connect(_finish_crossing)
	else:
		_finish_crossing()


func _finish_crossing() -> void:
	if not _crossing_origin.is_finite():
		return
	_crossing_origin = Vector3.INF
	if _crossing != null:
		if is_instance_valid(_room):
			_room.set_entry_progress(1.0)
			_room.set_backdrop_sweep()
		_crossing.stop()
		_crossing = null
	# The far framing was only for the fall; the pillars rise in the room's own top-down view.
	if _hazard and not _run_over and is_instance_valid(_room):
		_apply_hazard_view(true)
	EventBus.hazard_trial_crossing_finished.emit()


func _on_crossing_cancelled() -> void:
	_room_intro = false
	_finish_crossing()
	_sync_corridor_chase()


## The pillars are up: third person comes back if the player had it on in the arena.
func _on_hazard_intro_finished() -> void:
	if not _room_intro:
		return
	_room_intro = false
	if _third_person_chosen and _hazard and not _run_over and is_instance_valid(_room):
		_apply_hazard_view(true)


func _on_hazard_trial_exited(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	if _hazard:
		_leave_hazard()
		_update_frame()
		_sync_corridor_chase()


## Cuts to the room: a hard cut, since the room is far from the corridor and a glide would fly
## over the void. The room is the node in group "hazard_room" (HazardRoom); it gives the chase
## camera settings, the fallback focus (CameraFrame) and the orthographic size kept on the
## corridor camera.
func _enter_hazard() -> void:
	if _hazard:
		return
	_hazard = true
	_glide_left = 0.0
	_size_left = 0.0
	# A hard cut of 100 m: shake left from the corridor would jolt the new frame.
	_stop_shake()
	_room = null
	if is_inside_tree():
		_room = get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom
	if _room == null:
		push_warning("CameraRig: no hazard_room in the level, the camera stays where it is")
		_update_frame()
		return
	var focus := _room.get_camera_focus()
	position = Vector3(focus.x, _home.y, focus.z)
	# No crossing animation here: cut straight to the view the arena had.
	_apply_hazard_view(false)
	_update_frame()


## Puts the room on the view the player had in the arena: third-person when chosen and the pillars
## are up, else the top-down camera. With glide the view eases in from the framing on screen.
func _apply_hazard_view(glide: bool) -> void:
	if _wants_third_person():
		# Read before the chase moves the rig, or the ease would start with a jump.
		var start := _camera.global_transform if _camera != null else global_transform
		var focus := global_position
		_start_room_chase()
		if glide:
			_begin_chase_blend(start, focus)
		return
	if _chase_on:
		_stop_room_chase()
	if _camera == null:
		return
	var size := _room_top_down_size()
	_turn_to_room(glide)
	if glide:
		_glide_size_to(size)
	else:
		_camera.size = size
		_size_left = 0.0


## Orthographic size of the top-down view in the room, never closer than the Frontline size.
func _room_top_down_size() -> float:
	var size := _room.top_down_size
	if bounds != null:
		size = maxf(size, bounds.camera_size_frontline)
	return size * (PHONE_ZOOM if PhoneInput.enabled else 1.0)


## Rig yaw at which the top-down camera faces the room's pads, straight up the screen.
func _room_yaw() -> float:
	if _camera == null or not is_instance_valid(_room):
		return _home_yaw
	var forward := -(Basis(Vector3.UP, _home_yaw) * _camera.transform.basis).z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return _home_yaw
	return _home_yaw + forward.normalized().signed_angle_to(_room.get_far_direction(), Vector3.UP)


## Turns the rig to face the room, gliding over transition_time unless reduced motion is on.
func _turn_to_room(glide: bool) -> void:
	_set_yaw(_room_yaw(), glide)


func _set_yaw(target: float, glide: bool) -> void:
	_yaw_to = target
	if not glide or reduced_motion or absf(angle_difference(rotation.y, target)) < 0.001:
		rotation.y = target
		_yaw_left = 0.0
		reset_physics_interpolation()
		return
	_yaw_from = rotation.y
	_yaw_left = maxf(transition_time, 0.001)


func _update_yaw(real_delta: float) -> void:
	if _yaw_left <= 0.0:
		return
	_yaw_left = maxf(_yaw_left - real_delta, 0.0)
	var progress := 1.0 - _yaw_left / maxf(transition_time, 0.001)
	rotation.y = lerp_angle(_yaw_from, _yaw_to, _ease_out(progress))


## Starts the chase from the top-down framing (start, looking at focus): the chase camera first
## stands where the ortho camera does, with the field of view that shows the same width of ground,
## then its pose and field of view ease to the orbit's own. It never stands further out: the room's
## sky is a sphere around the camera and would hide the room. Mouse turning waits until it ends.
func _begin_chase_blend(start: Transform3D, focus: Vector3) -> void:
	if _camera == null or _chase == null or reduced_motion or not _chase_on:
		return
	var forward := -start.basis.z
	var depth := maxf((start.origin - focus).dot(-forward), 1.0)
	_blend_from = start
	_blend_fov_from = clampf(rad_to_deg(2.0 * atan(_camera.size * 0.5 / depth)), 5.0, 120.0)
	_blend_fov_to = _chase.fov
	_blend_total = CHASE_BLEND_TIME
	_blend_left = CHASE_BLEND_TIME
	_apply_chase_blend(0.0)
	_chase.reset_physics_interpolation()


## Overrides the pose the orbit just placed while the blend runs.
func _apply_chase_blend(real_delta: float) -> void:
	if _blend_left <= 0.0 or _chase == null:
		return
	_blend_left = maxf(_blend_left - real_delta, 0.0)
	var t := smoothstep(0.0, 1.0, 1.0 - _blend_left / _blend_total)
	var end := _chase.global_transform
	_chase.global_transform = Transform3D(_blend_from.basis.slerp(end.basis, t),
			_blend_from.origin.lerp(end.origin, t))
	_chase.fov = lerpf(_blend_fov_from, _blend_fov_to, t)


func _start_room_chase() -> void:
	_start_chase(_room.get_chase_settings(),
			_camera.global_rotation.y if _camera != null else global_rotation.y)


## Back to the top-down camera inside the room, which stays the active room.
func _stop_room_chase() -> void:
	var room := _room
	_stop_chase()
	_room = room
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	position = _chase_focus(commander)
	if _camera != null and is_instance_valid(_room):
		_camera.size = _room_top_down_size()
		_set_yaw(_room_yaw(), false)
	_size_left = 0.0


## Reads the given chase settings once and makes ChaseCamera the view.
func _start_chase(settings: Dictionary, start_yaw: float) -> void:
	if PhoneInput.enabled or _chase == null:
		return
	_orbit.configure(_chase, settings, start_yaw)
	_fade.configure(settings)
	_teleport_snap_distance = settings.get("teleport_snap_distance", 3.0)
	_chase_on = true
	_snap_chase()
	_chase.current = true
	_update_cursor()
	_update_view()


## The player's choice, held back while the room is being shown.
func _wants_third_person() -> bool:
	return _third_person_chosen and not _room_intro


## The corridor view may be on anywhere but the Hazard Trial, which has its own. The boss intro keeps
## whichever view was on.
func _can_use_corridor_chase() -> bool:
	return corridor_chase != null and not _hazard


## Brings the corridor view in line with the player's choice and where it is allowed. Starting it
## reads corridor_chase again, so every start looks along the corridor with the default pitch and
## zoom.
func _sync_corridor_chase() -> void:
	if _hazard:
		if not is_instance_valid(_room):
			return
		if _wants_third_person() and not _chase_on:
			_start_room_chase()
		elif not _wants_third_person() and _chase_on:
			_stop_room_chase()
		return
	var want := _wants_third_person() and _can_use_corridor_chase()
	if want and not _chase_on:
		_glide_left = 0.0
		_size_left = 0.0
		_start_chase(corridor_chase.get_orbit_settings(), deg_to_rad(corridor_chase.start_yaw_deg))
	elif not want and _chase_on and not _hazard:
		_stop_corridor_chase()


## Hard cut back to the top-down camera, standing where the commander is (not where the smoothed
## chase rig is), at the ortho size of the context.
func _stop_corridor_chase() -> void:
	_stop_chase()
	_glide_left = 0.0
	_size_left = 0.0
	position = _commander_focus()
	if _camera != null and bounds != null:
		_camera.size = _target_size()


## The commander on the ground plane of the top-down camera, limited by the context's bounds;
## where the rig is while there is no commander.
func _commander_focus() -> Vector3:
	var commander := _followed()
	if commander == null:
		return _clamped(Vector3(position.x, _home.y, position.z))
	var p := commander.global_position
	return _clamped(Vector3(p.x, _home.y, p.z))


## Puts the chase view on the commander at once, or on CameraFrame while there is none.
func _snap_chase() -> void:
	if not _chase_on:
		return
	_snap_chase_to(_followed())


func _snap_chase_to(commander: Node3D) -> void:
	position = _chase_focus(commander)
	_last_chase_focus = position
	_sync_orbit(commander, position)
	_orbit.snap(global_position)


## Smooth follow of the commander in the room, on real seconds. The boss intro holds the chase
## view where it is; the follow picks up from that same transform when the fight starts.
func _follow_chase(real_delta: float) -> void:
	if not _chase_on or (_intro and not _hazard):
		return
	var commander := _followed()
	var actual := _chase_focus(commander)
	var jumped := _last_chase_focus.is_finite() 			and actual.distance_to(_last_chase_focus) > _teleport_snap_distance
	_last_chase_focus = actual
	if jumped:
		_snap_chase_to(commander)
	else:
		_sync_orbit(commander, actual)
		position = _orbit.follow(position, actual, real_delta)
	_orbit.advance(real_delta, global_position)
	_apply_chase_blend(real_delta)
	_fade.unframed = _orbit.is_unframed()
	_fade.update(commander, _orbit.get_pivot_gap(), real_delta, reduced_motion)


## Gives the orbit what only the rig knows: the bodies the wall check ignores (the commander, and in
## the Hazard Trial the room's walls) and the reduced motion setting.
func _sync_orbit(commander: Node3D, focus: Vector3) -> void:
	var body := commander as CollisionObject3D
	_orbit.exclude_body(body)
	var ignored: Array[RID] = _fortress_bodies()
	if _hazard and is_instance_valid(_room):
		ignored = ignored + _room.get_camera_ignored_bodies()
	_orbit.exclude_extra(ignored)
	_orbit.reduced_motion = reduced_motion
	_orbit.actual_focus = focus


## The fortress wall never pulls the chase camera in: the camera passes through it and the wall fades
## out instead (FortressOccluder), so the view near the wall keeps its distance.
func _fortress_bodies() -> Array[RID]:
	var bodies: Array[RID] = []
	for node in get_tree().get_nodes_in_group(&"fortress"):
		var body := node as CollisionObject3D
		if body != null:
			bodies.append(body.get_rid())
	return bodies


## The commander on the camera's ground plane in the room, at its real height in the corridor (the
## Fortress wall is higher than the floor), else the room's CameraFrame, else where the rig is.
func _chase_focus(commander: Node3D) -> Vector3:
	if commander != null:
		var focus := commander.global_position
		if _hazard and is_instance_valid(_room):
			focus.y = _room.get_commander_spawn().global_position.y
			if not _chase_on:
				focus += _room.get_far_direction() * _room.top_down_far_shift
		return focus
	if is_instance_valid(_room):
		var focus := _room.get_camera_focus()
		return Vector3(focus.x, _home.y, focus.z)
	return position


## Turns the chase view by a mouse motion in screen pixels: right turns right, up looks up.
func _turn_chase(screen_motion: Vector2) -> void:
	if not _chase_on or _intro or _blend_left > 0.0:
		return
	_orbit.turn(screen_motion, mouse_sensitivity, global_position)


## Zooms the chase view by wheel notches: negative comes nearer. It never goes past the normal
## distance, so the camera cannot leave the sky. Glides there unless reduced motion is on.
func _zoom_chase(notches: float) -> void:
	if not _chase_on or _intro or _blend_left > 0.0:
		return
	_orbit.change_zoom(notches, reduced_motion, global_position)


## The chase view keeps the cursor captured unless the game is paused, a dialog is open, a panel
## without a pause owns input (the wave summary, the end of the run), a slot or tower is selected
## (so its panel can be clicked), the skill drawer is open or its cards stand for a quick buy, a node in the
## group "frees_cursor" is in the tree (the slot wheel or the weapon wheel while open) or free_cursor_key is
## held, so the pause menu, dialogs, panels and the Leave button can be clicked.
func _wants_captured_cursor() -> bool:
	if not is_third_person():
		return false
	if TimeManager.is_paused or ScreenManager.has_dialog():
		return false
	if get_tree().get_first_node_in_group(&"frees_cursor") != null:
		return false
	if _run_over:
		return false
	if _has_selection():
		return false
	# A stall of the quarter is bought from with the cursor.
	if TownStallPanel.is_any_open(get_tree()):
		return false
	# The drawer may already be open when the player switches to chase view.
	var drawer := get_tree().get_first_node_in_group(&"reward_drawer") as RewardTray
	if drawer != null and (drawer.opened and drawer.tray.is_visible_in_tree() or drawer.is_quick_buying()):
		return false
	return not Input.is_physical_key_pressed(free_cursor_key)


## True while a slot, tower or the Fortress is selected, which is when its panel is open.
func _has_selection() -> bool:
	var selection := get_tree().get_first_node_in_group(&"selection_controller") as SelectionController
	return selection != null and selection.selected_slot != &""


## Captures or frees the cursor when the wanted state changes. Only the state this rig set is
## undone, so the rig never fights other code over the mouse mode outside the room.
func _update_cursor() -> void:
	var want := _wants_captured_cursor()
	if want == _captured:
		# Pointer lock completes asynchronously. A late browser grant must
		# not leave the summary or reward panel with a hidden cursor.
		if not want and is_third_person() and OS.has_feature("web") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	_captured = want
	_show_crosshair()
	if not want:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	# Start from the middle, where the aim ray is taken.
	var viewport := get_viewport()
	viewport.warp_mouse(viewport.get_visible_rect().size * 0.5)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## A small cross in the middle of the screen, shown while the cursor is captured.
func _make_crosshair() -> void:
	_crosshair = CanvasLayer.new()
	_crosshair.name = "Crosshair"
	_crosshair.visible = false
	add_child(_crosshair)
	_add_crosshair_bar(Vector2(crosshair_size, crosshair_thickness))
	_add_crosshair_bar(Vector2(crosshair_thickness, crosshair_size))


func _add_crosshair_bar(bar_size: Vector2) -> void:
	var bar := ColorRect.new()
	bar.color = crosshair_color
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_CENTER)
	bar.offset_left = -bar_size.x * 0.5
	bar.offset_right = bar_size.x * 0.5
	bar.offset_top = -bar_size.y * 0.5
	bar.offset_bottom = bar_size.y * 0.5
	_crosshair.add_child(bar)


## Hands the view back to the corridor camera.
func _stop_chase() -> void:
	_room = null
	if not _chase_on:
		return
	_chase_on = false
	_blend_left = 0.0
	_fade.restore()
	_update_cursor()
	if _camera != null:
		_camera.current = true
	_update_view()


## The camera that shows the game now: ChaseCamera in the room, the corridor camera otherwise.
func _view_camera() -> Camera3D:
	if _mounted != null:
		return _seat
	return _chase if _chase_on else _camera


## The Hazard Trial view, built here so every rig has one. Off until the room.
func _make_chase_camera() -> void:
	_chase = Camera3D.new()
	_chase.name = "ChaseCamera"
	_chase.projection = Camera3D.PROJECTION_PERSPECTIVE
	add_child(_chase)


## Cuts out of the room. Back to PREP: the default PREP frame, the middle of the corridor at
## the Frontline size. Into any
## other state: that state's default frame. Either way the view goes back to the corridor camera.
func _leave_hazard() -> void:
	_hazard = false
	_room_intro = false
	_finish_crossing()
	_glide_left = 0.0
	_size_left = 0.0
	_stop_shake()
	_stop_chase()
	_yaw_left = 0.0
	rotation.y = _home_yaw
	position = get_default_focus()
	reset_physics_interpolation()
	if _camera != null and bounds != null:
		_camera.size = _target_size()
	_update_frame()


func _current_frame() -> StringName:
	if _hazard:
		return FRAME_HAZARD_TRIAL
	return FRAME_FRONTLINE


## Sends camera_frame_changed when the frame starts to change, once per change.
func _update_frame() -> void:
	var frame := _current_frame()
	if frame == _frame:
		return
	_frame = frame
	EventBus.camera_frame_changed.emit(frame)


## Sends camera_view_changed when the camera that shows the game changes, once per change.
func _update_view() -> void:
	var view := VIEW_THIRD_PERSON if is_third_person() else VIEW_TOP_DOWN
	if view == _view:
		return
	_view = view
	EventBus.camera_view_changed.emit(view)


func _on_run_ended(_end_type: StringName, _summary: Dictionary) -> void:
	_run_over = true
	_finish_crossing()
	_update_cursor()


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduced_motion":
		reduced_motion = bool(value)
	elif key == &"screen_shake":
		shake_scale = clampf(float(value), 0.0, 1.0)
		if shake_scale <= 0.0:
			_stop_shake()


## Only bosses kick the view.
func _on_camera_kick_requested(push: Vector3) -> void:
	add_kick(push * boss_shake_share)


## Nothing moves the view with reduced motion on.
func _on_camera_pull_back_requested(height: float, rise: float, time: float) -> void:
	if height <= 0.0 or not reduced_motion:
		_pull_back.request(height, rise, time)


func _on_screen_shake_requested(intensity: float, source: StringName) -> void:
	if BOSS_SOURCES.has(source):
		# The view moves by the square of the trauma.
		var most := sqrt(boss_shake_share)
		intensity = minf(intensity * most, most - _trauma)
	if IMPACT_SOURCES.has(source):
		add_impact_shake(intensity)
	else:
		add_shake(intensity)


## A paused frame holds still, so the shake is dropped rather than frozen mid-swing.
func _on_pause_changed(paused: bool) -> void:
	if paused and not _crossing_origin.is_finite():
		_stop_shake()
	_update_cursor()
