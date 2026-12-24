extends Node3D
## Every skill of the Necromancer, on demand. Open preview.tscn and press F6. Each button (or its
## key) starts a fresh boss and casts that move in the arena's light, at the game camera's angle.
##   1-9, 0, Q, E, T, Y  cast        R  again        G  stage 2        H  real hit areas
##   WASD  move the commander         wheel  zoom    right drag  turn  Space  slow motion

const STAGE := preload("res://tools/necromancer_preview/necro_stage.gd")
const NECRO_SFX := preload("res://audio/necromancer_sfx.gd")
const SUMMON_MODEL: PackedScene = preload("res://contents/assets/characters/enemy and boss/grunt_model.tscn")
## What the camera looks at, between the boss and the commander.
const FOCUS := Vector3(0, 0, 3)
const SPEEDS := [1.0, 0.5, 0.25]

## [key, label, move, stage it needs (0: the stage picked), seconds the auto play holds it]
const SKILLS := [
	[KEY_1, "Tia trượng", &"staff_laser", 0, 4.5],
	[KEY_2, "Khiên bong bóng", &"shield", 0, 5.0],
	[KEY_3, "Cổng thiên thạch", &"meteor", 0, 5.0],
	[KEY_4, "Mưa sao", &"star_rain", 0, 6.0],
	[KEY_5, "Triệu hồi", &"summon", 0, 4.0],
	[KEY_6, "Bóng ma rết (combo)", &"phantom_combo", 0, 6.0],
	[KEY_7, "Bóng ma giáng chùy", &"phantom_slam", 0, 4.0],
	[KEY_8, "Mây độc", &"poison_cloud", 0, 8.0],
	[KEY_9, "Hố đen dịch chuyển", &"teleport", 0, 4.0],
	[KEY_0, "Xoáy hút", &"vortex", 0, 5.0],
	[KEY_Q, "Đại pháo vào Thành", &"big_laser", 0, 5.0],
	[KEY_E, "Chuyển giai đoạn (cổng + mưa cột)", &"stage_change", 1, 17.0],
	[KEY_T, "Khiên cuối + 3 sóng", &"last_stand", 2, 10.5],
	[KEY_Y, "Chết", &"death", 2, 4.0],
]

var _stage: Node3D
var _sfx: Node
var _zoom := 19.0
var _yaw := 0.0
var _home := Transform3D.IDENTITY
var _speed := 0
var _last := -1
## The stage the last cast was made in; the boss may be gone since.
var _shown_stage := 1
var _auto_left := 0.0
var _worst := 0.0
var _since_cast := 99.0
var _hit_material: StandardMaterial3D
var _hits: Array[Dictionary] = []
var _trauma := 0.0
var _shake_time := 0.0
var _summoned: Array[Node3D] = []

var _buttons: Array[Button] = []
var _stage_2: CheckButton
var _auto: CheckButton
var _show_hits: CheckButton
var _status: Label
var _speed_button: Button


func _ready() -> void:
	_stage = STAGE.new()
	add_child(_stage)
	_home = _stage.camera.global_transform
	_sfx = NECRO_SFX.new()
	add_child(_sfx)
	_hit_material = StandardMaterial3D.new()
	_hit_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hit_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hit_material.albedo_color = Color(1.0, 0.85, 0.1, 0.32)
	Necromancer.hit_observer = _on_hit_area
	EventBus.boss_summon_requested.connect(_on_summon)
	EventBus.screen_shake_requested.connect(_on_shake)
	_build_ui()
	_set_music(false)
	_apply_camera()
	_new_boss()
	await _warm_up()
	_status.text = "Bấm một chiêu."


func _exit_tree() -> void:
	Necromancer.hit_observer = Callable()
	Engine.time_scale = 1.0
	_set_music(true)


## The same warm-up a run does for the boss, so the first cast here does not stall either.
func _warm_up() -> void:
	for button in _buttons:
		button.disabled = true
	_status.text = "Đang biên dịch shader của boss…"
	var list := ShaderWarmupList.new()
	list.scenes = PackedStringArray([STAGE.NECRO_SCENE.resource_path])
	list.shader_files = PackedStringArray(["res://art/materials/telegraph_ring.tres"])
	var warmup := ShaderWarmup.new()
	warmup.list = list
	warmup.items_per_frame = 12
	add_child(warmup)
	await warmup.finished
	for button in _buttons:
		button.disabled = false


func _new_boss() -> Necromancer:
	for node in _summoned:
		if is_instance_valid(node):
			node.queue_free()
	_summoned.clear()
	for child in _stage.get_children():
		if child is NecroBurst:
			child.queue_free()
	var boss: Necromancer = _stage.spawn_boss()
	boss.sound_cue.connect(_sfx.play_cue)
	return boss


## Casts skill i on a fresh boss, so every replay starts from the same place.
func cast(i: int) -> void:
	var skill: Array = SKILLS[i]
	var action: StringName = skill[2]
	_last = i
	_auto_left = skill[4]
	_worst = 0.0
	_since_cast = 0.0
	_sfx.stop_all()
	var boss := _new_boss()
	var stage := int(skill[3])
	boss.stage = stage if stage > 0 else (2 if _stage_2.button_pressed else 1)
	_shown_stage = boss.stage
	boss.get(&"_look").wear(BossLooks.NECROMANCERS[boss.stage - 1])
	match action:
		&"stage_change":
			boss.take_damage(DamageInfo.true_damage(boss.health.hp + 1))
		&"last_stand":
			boss.import_hp_state({"core": int(boss.max_core_hp * 0.52)})
			boss.take_damage(DamageInfo.true_damage(int(boss.health.max_hp * 0.03)))
		&"death":
			# A moment on its feet first, so the fall is seen.
			get_tree().create_timer(0.6).timeout.connect(func() -> void:
				if is_instance_valid(boss) and not boss.is_dead:
					boss.take_damage(DamageInfo.true_damage(boss.health.hp + 1)))
		&"vortex":
			_stage.commander.global_position = Vector3(3, 0, 7)
			_stage.cast(action)
		&"teleport":
			_stage.commander.global_position = Vector3(0, 0, 3)
			_stage.cast(action)
		_:
			_stage.cast(action)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_since_cast += real
	if _since_cast > 0.0 and _since_cast < 3.0 and _last >= 0:
		_worst = maxf(_worst, real * 1000.0)
	if _last >= 0:
		_status.text = "%s · giai đoạn %d · %d FPS · khung chậm nhất 3 s đầu: %.0f ms" % [SKILLS[_last][1],
				_shown_stage, Engine.get_frames_per_second(), _worst]
	if _auto.button_pressed and not _buttons[0].disabled:
		_auto_left -= delta
		if _auto_left <= 0.0:
			cast((_last + 1) % SKILLS.size())
	var move := Vector3.ZERO
	var right: Vector3 = _stage.camera.global_basis.x
	var down: Vector3 = _stage.camera.global_basis.z
	right.y = 0.0
	down.y = 0.0
	if Input.is_physical_key_pressed(KEY_D):
		move += right.normalized()
	if Input.is_physical_key_pressed(KEY_A):
		move -= right.normalized()
	if Input.is_physical_key_pressed(KEY_S):
		move += down.normalized()
	if Input.is_physical_key_pressed(KEY_W):
		move -= down.normalized()
	_stage.commander.steer = move.normalized()
	_shake(real)
	for i in range(_hits.size() - 1, -1, -1):
		_hits[i].left -= delta
		if _hits[i].left <= 0.0:
			_hits[i].node.queue_free()
			_hits.remove_at(i)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(8.0, _zoom - 1.5)
			_apply_camera()
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(48.0, _zoom + 1.5)
			_apply_camera()
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_yaw -= motion.relative.x * 0.008
		_apply_camera()
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _buttons.is_empty() or _buttons[0].disabled:
		return
	match key.physical_keycode:
		KEY_R:
			if _last >= 0:
				cast(_last)
		KEY_G:
			_stage_2.button_pressed = not _stage_2.button_pressed
		KEY_H:
			_show_hits.button_pressed = not _show_hits.button_pressed
		KEY_SPACE:
			_next_speed()
		_:
			for i in SKILLS.size():
				if key.physical_keycode == SKILLS[i][0]:
					cast(i)


func _apply_camera() -> void:
	var turn := Transform3D(Basis(Vector3.UP, _yaw), FOCUS)
	_stage.camera.global_transform = turn * _home
	_stage.camera.size = _zoom


func _next_speed() -> void:
	_speed = (_speed + 1) % SPEEDS.size()
	Engine.time_scale = SPEEDS[_speed]
	_speed_button.text = "Tốc độ x%s (Space)" % SPEEDS[_speed]


func _set_music(on: bool) -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, not on)


func _on_shake(intensity: float, _source: StringName) -> void:
	_trauma = minf(_trauma + intensity, 1.0)


## The run camera's shake, roughly: an offset that grows with the square of the hits.
func _shake(delta: float) -> void:
	_trauma = maxf(_trauma - delta * 2.0, 0.0)
	_shake_time += delta * TAU * 15.0
	var amount := 0.35 * _trauma * _trauma
	_stage.camera.h_offset = amount * sin(_shake_time)
	_stage.camera.v_offset = amount * sin(_shake_time * 1.3 + 0.5)


## The summons have no wave to join here: their bodies stand on the runes for a moment.
func _on_summon(_ids: Array, spots: Array) -> void:
	for spot: Vector3 in spots:
		var body := SUMMON_MODEL.instantiate() as Node3D
		_stage.add_child(body)
		body.global_position = spot
		_summoned.append(body)
		var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim != null and anim.has_animation(&"general/Spawn_Ground"):
			anim.play(&"general/Spawn_Ground")


func _on_hit_area(_kind: StringName, size: float, width: float, xform: Transform3D) -> void:
	if not _show_hits.button_pressed:
		return
	var mesh: PrimitiveMesh
	if width > 0.0:
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.05, size)
		mesh = box
	else:
		var disc := CylinderMesh.new()
		disc.top_radius = size
		disc.bottom_radius = size
		disc.height = 0.05
		disc.radial_segments = 48
		mesh = disc
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _hit_material
	add_child(node)
	xform.origin.y += 0.15
	node.global_transform = xform
	_hits.append({"node": node, "left": 0.6})


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 3)
	panel.add_child(box)
	for i in SKILLS.size():
		var button := _button(box, "%s   %s" % [OS.get_keycode_string(SKILLS[i][0]), SKILLS[i][1]])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(cast.bind(i))
		_buttons.append(button)
	box.add_child(HSeparator.new())
	_button(box, "Phát lại (R)").pressed.connect(func() -> void:
		if _last >= 0:
			cast(_last))
	_stage_2 = _toggle(box, "Bản giai đoạn 2 (G)", false)
	_stage_2.toggled.connect(func(_on: bool) -> void:
		if _last >= 0:
			cast(_last))
	_auto = _toggle(box, "Tự phát lần lượt", false)
	_auto.toggled.connect(func(_on: bool) -> void: _auto_left = 0.0)
	_show_hits = _toggle(box, "Vùng trúng đòn thật (H)", false)
	_speed_button = _button(box, "Tốc độ x1 (Space)")
	_speed_button.pressed.connect(_next_speed)
	_toggle(box, "Âm thanh chiêu", true).toggled.connect(func(on: bool) -> void: _sfx.set_muted(not on))
	_toggle(box, "Nhạc nền", false).toggled.connect(_set_music)
	var hint := Label.new()
	hint.text = "WASD đi · lăn chuột zoom · giữ chuột phải xoay"
	hint.add_theme_font_size_override(&"font_size", 13)
	box.add_child(hint)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 260
	_status.add_theme_font_size_override(&"font_size", 13)
	box.add_child(_status)


func _button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 14)
	parent.add_child(button)
	return button


func _toggle(parent: Control, text: String, on: bool) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.button_pressed = on
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.add_theme_font_size_override(&"font_size", 14)
	parent.add_child(toggle)
	return toggle
