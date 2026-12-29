class_name CastBar
extends Control
## The skill being used, on a bow at the right of the commander's body: it fills from its foot, where the skill's
## picture is, over the skill's use time, turns green once a dodge no longer takes the skill's effect away (the white
## mark), flashes full and fades when the skill ends, and turns red and shakes when the cast is cut. It starts on
## EventBus.skill_cast and reads the commander's time left once the cast is set up, and follows the commander on
## screen in both views. Game time: it stops while the run is paused. Reading a travel scroll fills it too, from
## EventBus.scroll_cast_changed, with no mark: red when a hit or a move breaks the reading.

enum State { HIDDEN, RUNNING, DONE, CUT }

const SKILL_DATA := "res://data/skills/%s.tres"
## A scroll that ends with this little left (one physics step or so) was read through.
const SCROLL_DONE_MARGIN := 0.1
## Straight pieces the whole bow is made of.
const PIECES := 26

@export_group("Shape")
## Metres over the commander's feet its middle is, metres from there to the bow, and the least and most pixels that is.
@export var middle_height := 1.0
@export var reach := 1.0
@export var least_reach := 62.0
@export var most_reach := 130.0
## Degrees it runs down and up from straight right, and its width in pixels.
@export var half_angle := 48.0
@export var width := 11.0
@export var rim := 2.0
@export var icon_radius := 21.0
@export_group("Colours")
@export var back_color := Color("#14110f", 0.9)
@export var rim_color := Color("#fff4e2")
@export var fill_color := Color("#ff8c1a")
@export var kept_color := Color("#33d94d")
@export var mark_color := Color("#ffffff")
@export var cut_color := Color("#e62626")
@export_group("Times")
## Seconds the bow stays full after a skill ends, and red after a cast is cut; it fades over the last of them.
@export var done_hold := 0.3
@export var cut_hold := 0.8
@export var fade := 0.2
@export var cut_shake := 5.0
@export_group("")
@export var scroll_icon: Texture2D

var _state := State.HIDDEN
var _skill: StringName = &""
var _total := 0.0
var _elapsed := 0.0
var _keep := INF
var _hold := 0.0
## True while it shows a scroll being read instead of a skill.
var _scroll := false
## Seconds the scroll reading had left at its last update.
var _scroll_left := 0.0
var _reach := 80.0
var _still := false

@onready var _icon: TextureRect = $Icon


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# After the camera has moved, so it does not trail the commander by a frame.
	process_priority = 100
	visible = false
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.skill_cast_interrupted.connect(_on_skill_cast_interrupted)
	EventBus.scroll_cast_changed.connect(_on_scroll_cast_changed)
	EventBus.run_started.connect(_hide_bar)
	EventBus.commander_died.connect(_hide_bar)


## Share of the bow that is filled.
func filled() -> float:
	return 1.0 if _total <= 0.0 or _state == State.DONE else clampf(_elapsed / _total, 0.0, 1.0)


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _on_skill_cast(skill_id: StringName, _slot: int, _level: int, _origin: Vector3, _radius: float) -> void:
	_skill = skill_id
	# The commander sets its use time right after the runner announces the cast.
	_start.call_deferred()


func _start() -> void:
	_scroll = false
	var commander := _commander()
	if commander == null or not commander.has_method(&"get_skill_time_left"):
		return
	_total = float(commander.call(&"get_skill_time_left"))
	_elapsed = 0.0
	_begin(State.RUNNING if _total > 0.0 else State.DONE)
	_hold = done_hold
	var runner := commander.get(&"skill_runner") as SkillRunner
	_keep = SkillRunner.keep_after(_skill, runner.is_high_tier(_skill)) if runner != null else INF
	var path := SKILL_DATA % _skill
	var data := load(path) as SkillData if ResourceLoader.exists(path) else null
	_icon.texture = data.icon if data != null else null
	_place()


func _begin(state: State) -> void:
	_state = state
	_still = GameState.get_setting(&"reduced_motion", false) == true
	modulate.a = 1.0


## The scroll ends at 0 both when it is read through and when it breaks: the time it had left
## before tells which.
func _on_scroll_cast_changed(seconds_left: float) -> void:
	if seconds_left > 0.0:
		if not (_scroll and _state == State.RUNNING):
			_scroll = true
			_begin(State.RUNNING)
			_total = maxf(GameConfig.scroll_cast_time, seconds_left)
			_keep = INF
			_icon.texture = scroll_icon
		_scroll_left = seconds_left
		_elapsed = _total - seconds_left
		_place()
		return
	if not _scroll or _state != State.RUNNING:
		return
	if _scroll_left <= SCROLL_DONE_MARGIN:
		_state = State.DONE
		_elapsed = _total
		_hold = done_hold
	else:
		_state = State.CUT
		_hold = cut_hold


func _on_skill_cast_interrupted(_skill_id: StringName) -> void:
	if _state != State.RUNNING:
		return
	_state = State.CUT
	_hold = cut_hold


func _hide_bar() -> void:
	_state = State.HIDDEN
	visible = false


func _process(delta: float) -> void:
	if _state == State.HIDDEN:
		return
	var commander := _commander()
	if commander == null:
		_hide_bar()
		return
	# delta is already game time: Engine.time_scale scales it.
	var step := 0.0 if TimeManager.is_paused or get_tree().paused else delta
	match _state:
		State.RUNNING when _scroll:
			pass
		State.RUNNING:
			_elapsed += step
			if _elapsed >= _total or commander.get(&"is_using_skill") != true:
				_state = State.DONE
				_elapsed = _total
		State.DONE, State.CUT:
			_hold -= step
			if _hold <= 0.0:
				_hide_bar()
				return
			modulate.a = clampf(_hold / fade, 0.0, 1.0)
	_place()


## Beside the commander's body on screen; hidden while that point is behind the camera.
func _place() -> void:
	var commander := _commander()
	var camera := get_viewport().get_camera_3d()
	if commander == null or camera == null:
		visible = false
		return
	var middle := commander.global_position + Vector3.UP * middle_height
	visible = not camera.is_position_behind(middle)
	position = camera.unproject_position(middle)
	_reach = clampf(camera.unproject_position(middle + camera.global_basis.x * reach).distance_to(position), least_reach, most_reach)
	if _state == State.CUT and not _still:
		var left := clampf(_hold / cut_hold * 2.0 - 1.0, 0.0, 1.0)
		position.x += sin((cut_hold - _hold) * 70.0) * cut_shake * left
	_icon.position = _foot() - _icon.size * 0.5
	queue_redraw()


## The middle of the picture at the foot of the bow.
func _foot() -> Vector2:
	var past := rad_to_deg((icon_radius + width * 0.1) / _reach)
	return Vector2.from_angle(deg_to_rad(half_angle + past)) * _reach


func _draw() -> void:
	var share := filled()
	var color := fill_color
	if _state == State.CUT:
		color = cut_color
	elif _elapsed >= _keep or _state == State.DONE and not _scroll:
		color = kept_color
	var flash := clampf(_hold / done_hold, 0.0, 1.0) * 0.7 if _state == State.DONE else 0.0
	var mesh := WoodMesh.new(get_canvas_item())
	_bow(mesh, 0.0, 1.0, width + rim * 2.0 + 2.0, Color(back_color, 0.55), Color(back_color, 0.55))
	_bow(mesh, 0.0, 1.0, width + rim * 2.0, rim_color, rim_color)
	_bow(mesh, 0.0, 1.0, width, Color(back_color, 1.0), Color(back_color, 1.0))
	if share > 0.0:
		_bow(mesh, 0.0, share, width, color.lightened(0.42).lerp(Color.WHITE, flash), color.lerp(Color.WHITE, flash))
	if _state == State.RUNNING and share < 1.0:
		# The bright front of the fill.
		_bow(mesh, maxf(share - 0.035, 0.0), share, width, Color.WHITE, color.lightened(0.6))
	if _total > 0.0 and _keep < _total:
		var at := _keep / _total
		_bow(mesh, at - 0.012, at + 0.012, width + rim * 2.0 + 6.0, mark_color, mark_color)
	var foot := _foot()
	mesh.fill(_disc(foot, icon_radius + 1.0), Color(back_color, 0.55))
	mesh.fill(_disc(foot, icon_radius), color.lightened(0.25) if _state != State.RUNNING else rim_color)
	mesh.fill(_disc(foot, icon_radius - rim), Color(back_color, 1.0))
	mesh.flush()


## The part of the bow between two shares of it, from the foot up, lighter along its outer side.
func _bow(mesh: WoodMesh, from: float, to: float, wide: float, outer: Color, inner: Color) -> void:
	var count := maxi(ceili(PIECES * (to - from)), 1)
	var low := deg_to_rad(half_angle)
	var last := Vector2.ZERO
	for k in count + 1:
		var way := Vector2.from_angle(lerpf(low, -low, lerpf(from, to, float(k) / count)))
		if k > 0:
			mesh.band_piece(last * (_reach + wide * 0.5), way * (_reach + wide * 0.5), way * (_reach - wide * 0.5), last * (_reach - wide * 0.5),
					outer, inner)
		last = way


func _disc(at: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 24:
		points.append(at + Vector2.from_angle(TAU * k / 24.0) * radius)
	return points
