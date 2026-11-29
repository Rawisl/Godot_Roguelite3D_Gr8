extends HBoxContainer

const OAK := preload("res://ui/icons/wood/settings_oak.png")
@export_group("Colours")
## Tint over the oak texture on the sign rim.
@export var rim_tint := Color(0.50, 0.38, 0.29)
## Dark outer outline of the sign rim.
@export var rim_outline := Color(0.23, 0.14, 0.08)
## Light inner line of the sign rim.
@export var rim_highlight := Color(0.79, 0.62, 0.37)
## Wire from the hook to the sign eye.
@export var hanger_wire := Color(0.26, 0.20, 0.15)
## Brass eye the sign hangs from.
@export var hanger_eye := Color(0.76, 0.59, 0.36)
## Iron hook shank.
@export var hook_shank := Color(0.58, 0.54, 0.49)
## Dark base of the hook head.
@export var hook_head_shadow := Color(0.18, 0.16, 0.15)
## Hook head.
@export var hook_head := Color(0.75, 0.71, 0.61)
@export_group("")
var _motion: Tween
var _mount := PackedFloat32Array([0.0, 0.0])
@onready var _labels: Array[Label] = [%Title, %Balance]

func _ready() -> void:
	sort_children.connect(queue_redraw)

func mount_signs() -> void:
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel().set_ignore_time_scale(true)
	for i in _labels.size():
		_pose(0.0, i)
		var start := 0.09 + i * 0.14
		_motion.tween_method(_pose.bind(i), 0.0, 0.74, 0.15).set_delay(start)
		_motion.tween_method(_pose.bind(i), 0.74, 1.0, 0.065).set_delay(start + 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_motion.tween_callback(AudioManager.play.bind(&"nail_strike")).set_delay(start + 0.215)

func remove_signs() -> float:
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel().set_ignore_time_scale(true)
	var finish := 0.0
	for i in range(_labels.size() - 1, -1, -1):
		if _mount[i] <= 0.0:
			continue
		var start := finish
		if _mount[i] > 0.74:
			_motion.tween_callback(AudioManager.play.bind(&"nail_pull")).set_delay(start)
			_motion.tween_method(_pose.bind(i), _mount[i], 0.74, 0.29).set_delay(start)
			start += 0.29
		_motion.tween_method(_pose.bind(i), minf(_mount[i], 0.74), 0.0, 0.15).set_delay(start)
		finish = start + 0.15
	if is_zero_approx(finish):
		_motion.kill()
	return finish

func _pose(value: float, index: int) -> void:
	_mount[index] = value
	var label := _labels[index]
	label.pivot_offset = Vector2(label.size.x * 0.5, -9)
	label.rotation = deg_to_rad((1.0 - smoothstep(0.0, 0.74, value)) * (10 if index == 0 else -10))
	label.modulate.a = smoothstep(0.0, 0.45, value)
	queue_redraw()

func _draw() -> void:
	for i in _labels.size():
		var label := _labels[i]
		if label.size.x < 2 or _mount[i] <= 0:
			continue
		var radius := label.size * Vector2(0.49, 0.46)
		var center := label.size * 0.5
		var alpha := label.modulate.a
		var rim := PackedVector2Array()
		var uv := PackedVector2Array()
		for j in 64:
			var unit := Vector2.from_angle(TAU * j / 64)
			rim.append(center + unit * radius)
			uv.append(Vector2.ONE * 0.5 + unit * 0.5)
		draw_set_transform_matrix(label.get_transform())
		draw_polygon(rim, PackedColorArray([Color(rim_tint, alpha)]), uv, OAK)
		rim.append(rim[0])
		draw_polyline(rim, Color(rim_outline, alpha), 6, true)
		draw_polyline(rim, Color(rim_highlight, alpha), 2, true)
		var hook := Vector2(center.x, -8)
		for side in [-1, 1]:
			var eye := center + Vector2(side * radius.x * 0.39, -radius.y * 0.84)
			draw_line(hook, eye, Color(hanger_wire, alpha), 4, true)
			draw_circle(eye, 3, Color(hanger_eye, alpha))
		var head := hook + Vector2(-7, -15) * (1.0 - smoothstep(0.74, 1.0, _mount[i]))
		draw_line(hook, head, Color(hook_shank, alpha), 3, true)
		draw_circle(head, 5, Color(hook_head_shadow, alpha), true, -1, true)
		draw_circle(head - Vector2(1, 1), 3, Color(hook_head, alpha), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
