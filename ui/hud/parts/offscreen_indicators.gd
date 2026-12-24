extends Control
## Edge arrows for targets outside the camera frame: the boss, the Fortress while under attack, and
## for a few seconds after a wave starts, each spawn zone the wave comes out of.

const FORTRESS_ALERT_TIME := 3.0
const SAFE_MARGIN := 0.03
## Size of the Fortress and boss arrow boxes and the shape of their pointer, which the spawn
## triangles copy at spawn_arrow_scale.
const ARROW_BOX := Vector2(64, 64)
var _pointer_shape := PackedVector2Array([Vector2(16, 0), Vector2(-10, -12), Vector2(-10, 12)])

## Palette `spawn_arrow`.
@export var spawn_color := Color("#E0302A")
@export var spawn_arrow_scale := 0.6
## Seconds (real, held while paused) the spawn triangles show after the wave starts.
@export var spawn_show_time := 5.0

var _fortress_alert_until := -1.0
var _spawn_until := -1.0
var _spawn_zones: Array[Node3D] = []
## One arrow box per spawn zone shown, made as needed and kept.
var _spawn_arrows: Array[Control] = []

@onready var _boss_arrow: Control = %BossArrow
@onready var _boss_pointer: Node2D = %BossPointer
@onready var _fortress_arrow: Control = %FortressArrow
@onready var _fortress_pointer: Node2D = %FortressPointer
@onready var _boss_label: Label = %BossLabel
@onready var _fortress_label: Label = %FortressLabel

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_label.text = tr(&"hud.offscreen.boss")
	_fortress_label.text = tr(&"hud.fortress")
	_boss_arrow.visible = false
	_fortress_arrow.visible = false
	EventBus.fortress_damaged.connect(_on_fortress_damaged)
	EventBus.wave_started.connect(_on_wave_started.unbind(1))
	EventBus.run_started.connect(_clear_spawns)


func _on_wave_started(wave_index: int) -> void:
	_spawn_zones.clear()
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves == null:
		return
	for zone in waves.get_wave_zones(wave_index):
		_spawn_zones.append(zone)
	_spawn_until = TimeManager.pausable_real_time + spawn_show_time


func _clear_spawns() -> void:
	_spawn_zones.clear()
	_spawn_until = -1.0

func _on_fortress_damaged(_amount: int, _type: StringName, _source: StringName) -> void:
	_fortress_alert_until = TimeManager.pausable_real_time + FORTRESS_ALERT_TIME

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	_place(_boss_arrow, _boss_pointer, cam, _boss())
	var attacked := TimeManager.pausable_real_time < _fortress_alert_until
	var on_side := _place(_fortress_arrow, _fortress_pointer, cam, _fortress() if attacked else null)
	_separate(on_side)
	_place_spawns(cam)


## Number of spawn triangles on screen now.
func spawn_arrow_count() -> int:
	return _spawn_arrows.filter(func(a: Control) -> bool: return a.visible).size()


func _place_spawns(cam: Camera3D) -> void:
	var showing := TimeManager.pausable_real_time < _spawn_until
	if not showing and not _spawn_zones.is_empty():
		_spawn_zones.clear()
	while _spawn_arrows.size() < _spawn_zones.size():
		_spawn_arrows.append(_new_spawn_arrow())
	for i in _spawn_arrows.size():
		var zone: Node3D = _spawn_zones[i] if i < _spawn_zones.size() and is_instance_valid(_spawn_zones[i]) else null
		var arrow := _spawn_arrows[i]
		_place(arrow, arrow.get_child(0) as Node2D, cam, zone)


## A small red triangle with no label, shaped like the Fortress arrow.
func _new_spawn_arrow() -> Control:
	var arrow := Control.new()
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.size = ARROW_BOX * spawn_arrow_scale
	arrow.visible = false
	var pointer := Polygon2D.new()
	pointer.position = arrow.size * 0.5
	pointer.color = spawn_color
	pointer.polygon = _pointer_shape
	pointer.scale = Vector2.ONE * spawn_arrow_scale
	arrow.add_child(pointer)
	add_child(arrow)
	return arrow

func _separate(on_side: bool) -> void:
	if not (_boss_arrow.visible and _fortress_arrow.visible):
		return
	if _boss_arrow.position.distance_to(_fortress_arrow.position) >= _fortress_arrow.size.x:
		return
	var step := Vector2(0.0, _fortress_arrow.size.y) if on_side else Vector2(_fortress_arrow.size.x, 0.0)
	var moved := _boss_arrow.position + step
	var limit := size - _fortress_arrow.size
	if moved.x > limit.x or moved.y > limit.y:
		moved = _boss_arrow.position - step
	_fortress_arrow.position = moved

func _place(arrow: Control, pointer: Node2D, cam: Camera3D, target: Node3D) -> bool:
	if cam == null or target == null:
		arrow.visible = false
		return false
	var margin := size * SAFE_MARGIN
	var frame := Rect2(margin, size - margin * 2.0)
	var point := cam.unproject_position(target.global_position)
	if frame.has_point(point):
		arrow.visible = false
		return false
	var half := arrow.size * 0.5
	var inner := frame.grow_individual(-half.x, -half.y, -half.x, -half.y)
	var center := inner.get_center()
	var dir := point - center
	if dir.is_zero_approx():
		arrow.visible = false
		return false
	# Scale the direction until it touches the nearest edge of the inner frame.
	var t := INF
	if not is_zero_approx(dir.x):
		t = minf(t, inner.size.x * 0.5 / absf(dir.x))
	if not is_zero_approx(dir.y):
		t = minf(t, inner.size.y * 0.5 / absf(dir.y))
	arrow.position = center + dir * t - half
	pointer.rotation = dir.angle()
	arrow.visible = true
	return absf(dir.x) * inner.size.y >= absf(dir.y) * inner.size.x

func _boss() -> Node3D:
	var boss := get_tree().get_first_node_in_group(&"boss") as Node3D
	if boss == null or (&"is_dead" in boss and boss.is_dead):
		return null
	# A boss lost in the dark is not given away by its arrow.
	return null if boss.get(&"lost_in_dark") == true else boss

func _fortress() -> Node3D:
	var f := get_tree().get_first_node_in_group(&"fortress") as Fortress
	return f if f != null and not f.is_destroyed() else null
