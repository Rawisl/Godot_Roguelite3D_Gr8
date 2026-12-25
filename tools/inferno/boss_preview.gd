extends "res://levels/inferno/monster_preview.gd"
## The boss bench with the brutes' signature moves acted out: a stand-in hero, the floor warnings
## and rough effects, so a move can be judged before it is built into the game. A move is shown, then
## shown again the other way (answered, or not). Under tools/, so no build takes it.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const CaveFx := preload("res://levels/cave/enemies/cave_fx.gd")
const HERO: PackedScene = preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const MONSTER := "res://contents/assets/characters/inferno_monsters/%s.glb"
const KIND := &"boss_preview"
const IDLE := "general/Idle_A"
const RUN := "move/Running_A"
const DASH := "advance/Dodge_Forward"
const HURT := "general/Hit_A"
const CHOP := "skill/Melee_1H_Attack_Chop"
## Key: [boss, move, name].
const DEMOS := {
	KEY_Q: ["vac_lua", "_nap_lo", "Vạc Lửa · Nạp Lò"],
	KEY_W: ["vac_lua", "_nung_dat", "Vạc Lửa · Nung Đất"],
	KEY_E: ["vac_lua", "_no_lo", "Vạc Lửa · Nổ Lò"],
	KEY_A: ["thiet_quyen", "_de_bua", "Thiết Quyền · Đe và Búa"],
	KEY_S: ["thiet_quyen", "_dong_dinh", "Thiết Quyền · Đóng Đinh"],
	KEY_D: ["thiet_quyen", "_quyen_trang", "Thiết Quyền · Quyền Trắng"],
	KEY_Z: ["hoa_son", "_phun_trao", "Hỏa Sơn · Phun Trào"],
	KEY_X: ["hoa_son", "_ngoi_no", "Hỏa Sơn · Ngòi Nổ"],
}
const DEMO_HELP := """
DIỄN THỬ ĐÒN (mỗi đòn tự lặp, lần lượt: hero xử lý được / không xử lý được)
Vạc Lửa        Q  Nạp Lò         W  Nung Đất      E  Nổ Lò
Thiết Quyền    A  Đe và Búa      S  Đóng Đinh     D  Quyền Trắng
Hỏa Sơn        Z  Phun Trào      X  Ngòi Nổ
R  diễn lại kiểu kia        Esc hoặc ↑  về hàng boss"""
const PAUSE := 1.8
const DEMO_PITCH := 0.42

var _demo := KEY_NONE
var _token := 0
var _round := 0
var _time := 0.0
var _stage: Node3D
var _boss: Node3D
var _boss_anim: AnimationPlayer
var _bones: Skeleton3D
var _home := Vector3.ZERO
var _hero: Node3D
var _hero_anim: AnimationPlayer
var _hero_meshes: Array = []
var _glows: Array = []  # [node, bone name, offset in the bone]
var _extras: Array[Node3D] = []  # the labels and the grunt, out of the way during a move
var _warnings: TelegraphFxManager
var _note: Label
var _fuse_demons: Array[Node3D] = []
var _look := Vector3.ZERO
var _reach := 14.0
var _around := 0.9


func _ready() -> void:
	super._ready()
	for child in get_children():
		if child is Label3D or child.scene_file_path == GRUNT:
			_extras.append(child as Node3D)
	for layer in find_children("*", "CanvasLayer", false, false):
		var help := Label.new()
		help.text = DEMO_HELP
		help.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.55))
		layer.get_child(0).add_child(help)
		_note = Label.new()
		_note.add_theme_font_size_override(&"font_size", 26)
		_note.add_theme_color_override(&"font_outline_color", Color.BLACK)
		_note.add_theme_constant_override(&"outline_size", 6)
		_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_note.offset_top = -90.0
		layer.add_child(_note)
	_warnings = TelegraphFxManager.new()
	add_child(_warnings)


func _process(delta: float) -> void:
	if _demo == KEY_NONE:
		super._process(delta)
		return
	_time += delta
	var away := Vector3(sin(_around) * cos(DEMO_PITCH), sin(DEMO_PITCH), cos(_around) * cos(DEMO_PITCH))
	_camera.position = _camera.position.lerp(_look + away * _reach * _zoom, 1.0 - exp(-6.0 * delta))
	_camera.look_at(_look)
	for glow: Array in _glows:
		(glow[0] as Node3D).global_position = _on_bone(glow[1], glow[2])


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if DEMOS.has(key.physical_keycode):
			_round = _round + 1 if key.physical_keycode == _demo else 0
			_start(key.physical_keycode)
			return
		if _demo != KEY_NONE:
			if key.physical_keycode == KEY_R:
				_round += 1
				_start(_demo)
				return
			if key.physical_keycode in [KEY_UP, KEY_LEFT, KEY_RIGHT, KEY_ESCAPE] or CLIP_KEYS.has(key.physical_keycode):
				_end()
	if _demo == KEY_NONE:
		super._unhandled_input(event)
		return
	var drag := event as InputEventMouseMotion
	if drag != null and drag.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_around -= drag.relative.x * 0.008
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(_zoom * 0.9, 0.4)
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom * 1.1, 2.0)


# ---------------------------------------------------------------- the stage

func _start(key: Key) -> void:
	var fresh := key != _demo
	_clear()
	_demo = key
	var who: String = DEMOS[key][0]
	_boss = _holders[_names.find(BOSS_NAMES[who])]
	_home = BOSS_AT[who]
	for holder in _holders:
		holder.visible = holder == _boss
	for extra in _extras:
		extra.visible = false
	_boss_anim = _boss.find_children("*", "AnimationPlayer", true, false)[0]
	_bones = _boss.find_children("*", "Skeleton3D", true, false)[0]
	_stage = Node3D.new()
	add_child(_stage)
	_time = 0.0
	if fresh:
		_zoom = 1.0
		_around = 0.95
	_title.text = DEMOS[key][2]
	_say("")
	call(DEMOS[key][1], _round % 2)


func _clear() -> void:
	_token += 1
	_glows.clear()
	_fuse_demons.clear()
	_warnings.clear()
	if _stage != null:
		_stage.queue_free()
		_stage = null
	if _boss != null:
		_boss.position = _home
		_boss.rotation = Vector3.ZERO
		_boss_flash(null)


func _end() -> void:
	_clear()
	_demo = KEY_NONE
	for holder in _holders:
		holder.visible = true
	for extra in _extras:
		extra.visible = true
	_say("")
	_play(_clip)
	_frame(_focus)


## Waits until the showing has run this long; false when another took its place meanwhile.
func _until(seconds: float) -> bool:
	var token := _token
	while token == _token and _time < seconds:
		await get_tree().process_frame
	return token == _token


func _again() -> void:
	if await _until(_time + PAUSE):
		_round += 1
		_start(_demo)


func _say(text: String) -> void:
	_note.text = text


func _camera_on(offset: Vector3, reach: float) -> void:
	_look = _home + offset
	_reach = reach


func _at(x: float, z: float, y := 0.0) -> Vector3:
	return _home + Vector3(x, y, z)


func _bone(bone: String) -> Vector3:
	return _on_bone(bone, Vector3.ZERO)


## A point carried by a bone, given in the bone's own frame.
func _on_bone(bone: String, offset: Vector3) -> Vector3:
	return _bones.global_transform * (_bones.get_bone_global_pose(_bones.find_bone(bone)) * offset)


func _boss_play(clip: String, then := "idle") -> void:
	_boss_anim.stop()
	_boss_anim.clear_queue()
	_boss_anim.play(clip, 0.2)
	if then != "":
		_boss_anim.queue(then)


func _boss_flash(material: Material) -> void:
	for mesh: GeometryInstance3D in _boss.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = material


func _boss_struck(text: String) -> void:
	_boss_flash(HIT_FLASH)
	_tag(_bone("head") + Vector3.UP * 0.8, text, Color(1.0, 0.92, 0.6))
	var token := _token
	await get_tree().create_timer(0.1).timeout
	if token == _token:
		_boss_flash(null)


# ---------------------------------------------------------------- the stand-in hero

func _make_hero(at: Vector3) -> void:
	_hero = HERO.instantiate()
	_stage.add_child(_hero)
	_hero.position = at
	_face(_hero, _home)
	_hero_anim = _hero.find_child("FoxAnimationPlayer", true, false)
	for clip: String in [IDLE, RUN]:
		_hero_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_hero_meshes = _hero.find_children("*", "MeshInstance3D", true, false)
	_hero_anim.play(IDLE)


func _face(node: Node3D, target: Vector3) -> void:
	var way := target - node.position
	if Vector2(way.x, way.z).length() > 0.05:
		node.rotation.y = atan2(way.x, way.z)


func _hero_play(clip: String, seconds := 0.0, then := IDLE) -> void:
	_hero_anim.speed_scale = 1.0
	_hero_anim.stop()
	_hero_anim.clear_queue()
	var speed := 1.0 if seconds <= 0.0 else _hero_anim.get_animation(clip).length / seconds
	_hero_anim.play(clip, 0.08, speed)
	if then != "" and clip != RUN and clip != IDLE:
		_hero_anim.queue(then)


func _run(to: Vector3, seconds: float) -> void:
	_face(_hero, to)
	_hero_play(RUN)
	var tween := _stage.create_tween()
	tween.tween_property(_hero, "position", to, seconds)
	tween.tween_callback(_hero_play.bind(IDLE))


## A run through these points, one after another, in so many seconds in all.
func _run_along(points: Array, seconds: float) -> void:
	var total := 0.0
	var from := _hero.position
	for point: Vector3 in points:
		total += from.distance_to(point)
		from = point
	_hero_play(RUN)
	var tween := _stage.create_tween()
	from = _hero.position
	for point: Vector3 in points:
		var way := point - from
		tween.tween_callback(func() -> void: _hero.rotation.y = atan2(way.x, way.z))
		tween.tween_property(_hero, "position", point, seconds * way.length() / total)
		from = point
	tween.tween_callback(_hero_play.bind(IDLE))


func _dash(to: Vector3) -> void:
	_face(_hero, to)
	_hero_play(DASH, 0.34)
	_stage.create_tween().tween_property(_hero, "position", to, 0.3).set_ease(Tween.EASE_OUT)


func _hero_wear(material: Material) -> void:
	for mesh: GeometryInstance3D in _hero_meshes:
		mesh.material_overlay = material


func _hurt(percent: int, note: String) -> void:
	_tag(_hero.position + Vector3.UP * 2.3, "−%d%% máu" % percent, Color(1.0, 0.3, 0.22))
	_hero_play(HURT, 0.5)
	_hero_wear(HIT_FLASH)
	Fx.flash(_stage, _hero.position + Vector3.UP, Fx.RED, 1.8)
	_say(note)
	var token := _token
	await get_tree().create_timer(0.12).timeout
	if token == _token:
		_hero_wear(null)


func _tag(at: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 72
	label.outline_size = 16
	label.pixel_size = 0.008
	label.modulate = color
	_stage.add_child(label)
	label.global_position = at
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 0.9, 0.9)
	tween.tween_callback(label.queue_free)


## A line of text that stays over something until changed.
func _plate(at: Vector3, text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 60
	label.outline_size = 14
	label.pixel_size = 0.008
	label.modulate = Color(1.0, 0.75, 0.4)
	_stage.add_child(label)
	label.global_position = at
	return label


# ---------------------------------------------------------------- warnings and props

func _warn_ring(at: Vector3, radius: float, seconds: float) -> void:
	EventBus.telegraph_started.emit(KIND, at, radius, seconds)


func _warn_sector(at: Vector3, yaw: float, reach: float, arc: float, seconds: float) -> void:
	EventBus.melee_telegraph_started.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)), reach, arc, 0.0, seconds)


func _warn_box(at: Vector3, yaw: float, length: float, width: float, seconds: float) -> void:
	EventBus.melee_telegraph_started.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)), length, 0.0, width, seconds)


func _turn_warning(at: Vector3, yaw: float) -> void:
	EventBus.telegraph_turned.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)))


func _monster(id: String, at: Vector3, clip: String) -> Node3D:
	var node := (load(MONSTER % id) as PackedScene).instantiate() as Node3D
	_stage.add_child(node)
	node.position = at
	var players := node.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty() and (players[0] as AnimationPlayer).has_animation(clip):
		(players[0] as AnimationPlayer).play(clip)
	return node


func _pop(node: Node3D, radius := 0.8) -> void:
	Fx.blast(_stage, node.position, radius)
	node.queue_free()


func _ball(at: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var node := MeshInstance3D.new()
	node.mesh = sphere
	node.material_override = material
	_stage.add_child(node)
	node.global_position = at
	return node


func _lob(node: Node3D, to: Vector3, seconds: float, height: float, landed: Callable) -> void:
	var from := node.global_position
	var tween := node.create_tween()
	tween.tween_method(func(u: float) -> void:
		node.global_position = from.lerp(to, u) + Vector3.UP * height * 4.0 * u * (1.0 - u), 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		landed.call()
		node.queue_free())


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


# ---------------------------------------------------------------- Vạc Lửa

func _nap_lo(way: int) -> void:
	var stop := way == 0
	_camera_on(Vector3(0, 1.3, 1.6), 14.0)
	_make_hero(_at(3.6, 3.6))
	var heat := _plate(_at(0, 0, 3.7), "Lửa Lò  ○○○")
	var coals: Array[Node3D] = [Fx.orb(_stage, _at(-1.7, 2.7, 0.2), 0.34), Fx.orb(_stage, _at(1.5, 2.1, 0.2), 0.34)]
	var slimes: Array[Node3D] = [_monster("fire_slime", _at(-3.8, 3.6), "walk"),
			_monster("fire_slime", _at(0.6, 6.4), "walk")]
	for slime in slimes:
		_face(slime, _home)
	_boss_play("nap_lo")
	_say("Nạp Lò: nó kéo song sắt, hít quỷ và than vào bụng. Mỗi thứ lọt vào là +1 nấc lửa.")
	var mouth := _at(0, 0.75, 1.45)
	_stage.create_tween().tween_property(slimes[0], "position", _at(-0.3, 1.1), 2.1).set_delay(0.0)
	_stage.create_tween().tween_property(slimes[1], "position", _at(0.2, 1.1), 2.9).set_delay(0.7)
	var full := 0
	var swallow := func(thing: Node3D) -> void:
		var tween := thing.create_tween().set_parallel()
		tween.tween_property(thing, "position", mouth, 0.24)
		tween.tween_property(thing, "scale", Vector3.ONE * 0.2, 0.24)
		tween.chain().tween_callback(thing.queue_free)
	if stop:
		if not await _until(1.5):
			return
		_say("Hero dash xuyên cục than để dập nó.")
		_dash(_at(0.9, 1.9))
		if not await _until(1.68):
			return
		_pop(coals[1], 0.6)
	if not await _until(2.1):
		return
	swallow.call(slimes[0])
	if not await _until(2.34):
		return
	full += 1
	heat.text = "Lửa Lò  " + "●".repeat(full) + "○".repeat(3 - full)
	Fx.flash(_stage, mouth, Fx.GOLD, 2.2)
	if stop:
		_say("Rồi chạy tới giết con quỷ trước khi nó tới miệng lò.")
		_run(_at(1.1, 2.3), 0.6)
	_stage.create_tween().tween_property(coals[0], "global_position", mouth, 0.45).set_delay(0.4)
	if not await _until(3.0):
		return
	if stop:
		_face(_hero, slimes[1].position)
		_hero_play(CHOP, 0.4)
	if not await _until(3.2):
		return
	coals[0].queue_free()
	full += 1
	heat.text = "Lửa Lò  " + "●".repeat(full) + "○".repeat(3 - full)
	Fx.flash(_stage, mouth, Fx.GOLD, 2.2)
	if stop:
		_pop(slimes[1])
	if not await _until(3.6):
		return
	if not stop:
		swallow.call(slimes[1])
		if not await _until(3.9):
			return
		full += 1
		heat.text = "Lửa Lò  ●●●"
		Fx.flash(_stage, mouth, Fx.GOLD, 3.2)
		Fx.embers(_stage, mouth, 24, 5.0)
		_say("Bỏ mặc: đủ 3 nấc, sắp Nổ Lò (phím E).")
	else:
		_say("Chặn được hai thứ: lò chỉ lên 2 nấc.")
	if not await _until(5.3):
		return
	_again()


func _nung_dat(way: int) -> void:
	var shake_off := way == 0
	_camera_on(Vector3(0, 1.3, 2.8), 15.0)
	_make_hero(_at(0, 5.4))
	var clay := _flat(Color(0.55, 0.34, 0.2, 0.45))
	var layers := 0
	var side := 1.0
	for throw in 3:
		var from := _time
		_boss_play("nung_dat", "")
		var yaw := atan2(_hero.position.x - _home.x, _hero.position.z - _home.z)
		_boss.rotation.y = yaw
		if throw == 0:
			_say("Nung Đất: ba cục đất sét ướt. Trúng là đất bám, mỗi lớp làm chậm 15%.")
		_warn_sector(_home, yaw, 7.5, 46.0, 1.95)
		if not await _until(from + 1.55):
			return
		var hand := _bone("hand_L")
		for spread: float in [-0.3, 0.0, 0.3]:
			var glob := _ball(hand, 0.24, _flat(Color(0.5, 0.3, 0.18)))
			var reach := Vector2(_hero.position.x - _home.x, _hero.position.z - _home.z).length()
			var to := _home + Vector3(sin(yaw + spread), 0.35, cos(yaw + spread)) * Vector3(reach, 1, reach)
			_lob(glob, to, 0.42, 0.9, Fx.dust.bind(_stage, to, 0.7, 6, Color(0.5, 0.32, 0.2)))
		if not await _until(from + 1.97):
			return
		layers += 1
		clay = _flat(Color(0.55, 0.34, 0.2, 0.28 + 0.22 * layers))
		_hero_wear(clay)
		_tag(_hero.position + Vector3.UP * 2.3, "đất %d lớp" % layers, Color(0.95, 0.7, 0.45))
		_hero_play(HURT, 0.4)
		if shake_off:
			if not await _until(from + 2.35):
				return
			_say("Dash một cái là rũ được một lớp, nhưng tốn cú né.")
			side = -side
			_dash(_at(1.7 * side, 5.4))
			Fx.rocks(_stage, _hero.position + Vector3.UP, 8, 1.2, 0.16, 0.0)
			layers -= 1
			_hero_wear(null)
		if not await _until(from + 2.85):
			return
	if shake_off:
		_say("Rũ kịp sau mỗi cục: không bao giờ bị nung cứng.")
		if not await _until(_time + 0.6):
			return
		_again()
		return
	_say("Lớp thứ ba nung cứng: hero thành tượng, và nó lao tới.")
	_hero_wear(_flat(Color(0.42, 0.34, 0.3, 0.95)))
	_hero_anim.speed_scale = 0.0
	Fx.embers(_stage, _hero.position + Vector3.UP, 20, 3.0)
	_boss_play("walk", "")
	var charge := _time
	var toward := _hero.position + (_home - _hero.position).normalized() * 1.9
	_stage.create_tween().tween_property(_boss, "position", toward, 0.9)
	if not await _until(charge + 0.9):
		return
	_boss_play("nen")
	if not await _until(charge + 0.9 + 1.06):
		return
	_hero_wear(null)
	_hero_anim.speed_scale = 1.0
	_hurt(35, "Đứng yên ăn trọn cú nện.")
	Fx.rocks(_stage, _hero.position + Vector3.UP, 14, 2.0, 0.2, 0.0)
	Fx.cracks(_stage, _hero.position, 1.8)
	if not await _until(charge + 3.6):
		return
	_again()


func _no_lo(way: int) -> void:
	var behind := way == 0
	_camera_on(Vector3(0, 1.0, 0.6), 19.0)
	_make_hero(_at(2.0, 4.5))
	_boss_play("no_lo")
	_say("Nổ Lò: rít như ấm nước, lạch bạch quay theo hero. Lửa sẽ phụt 270° về trước.")
	var yaw := atan2(2.0, 4.5)
	_boss.rotation.y = yaw
	_warn_sector(_home, yaw, 8.5, 270.0, 2.38)
	if behind:
		_run_along([_at(4.2, 1.0), _at(2.8, -2.8), _at(-2.0, -3.3)], 2.2)
	while _time < 1.75:
		var want := atan2(_hero.position.x - _home.x, _hero.position.z - _home.z)
		yaw = rotate_toward(yaw, want, get_process_delta_time() * 0.3)
		_boss.rotation.y = yaw
		_turn_warning(_home, yaw)
		if not await _until(_time + 0.001):
			return
	for puff in 3:
		if not await _until(1.75 + puff * 0.18):
			return
		Fx.dust(_stage, _bone("head") + Vector3.UP * 0.4, 0.5, 5, Color(0.85, 0.82, 0.78))
	if not await _until(2.38):
		return
	var mouth := _bone("grate") - Vector3.UP * 0.3
	Fx.flash(_stage, mouth, Fx.GOLD, 5.0, 0.3)
	for turn: float in [-2.1, -1.4, -0.7, 0.0, 0.7, 1.4, 2.1]:
		var way_out := Vector3(sin(yaw + turn), 0, cos(yaw + turn))
		for far: float in [3.0, 6.0]:
			Fx.blast(_stage, _home + way_out * far, 1.1)
			Fx.fire_floor(_stage, _home + way_out * far, 1.1, 2.6)
	if behind:
		_say("Đứng sau lưng là an toàn. Nó ho khói 3 giây: lúc đánh tốt nhất.")
	else:
		_hurt(55, "Đứng trước mặt: ăn trọn nồi lửa.")
		_stage.create_tween().tween_property(_hero, "position", _hero.position + Vector3(sin(yaw), 0, cos(yaw)) * 2.0, 0.3)
	for cough in 3:
		if not await _until(3.7 + cough * 0.5):
			return
		Fx.dust(_stage, _bone("head") + Vector3.DOWN * 0.3, 0.6, 7, Fx.SMOKE)
		if behind:
			_face(_hero, _home)
			if cough == 0:
				_stage.create_tween().tween_property(_hero, "position", _hero.position.move_toward(_home, 0.9), 0.2)
			_hero_play(CHOP, 0.4)
			_boss_struck("")
	if not await _until(5.9):
		return
	_again()


# ---------------------------------------------------------------- Thiết Quyền

func _de_bua(way: int) -> void:
	var sideways := way == 0
	_camera_on(Vector3(0, 1.0, 2.4), 13.0)
	_make_hero(_at(0, 2.75))
	_boss_play("de_bua")
	_say("Đe và Búa: tay trái vung qua đầu, cắm xuống SAU lưng hero.")
	_warn_ring(_at(0.35, 3.55), 0.8, 2.13)
	if not await _until(2.13):
		return
	Fx.cracks(_stage, _at(0.4, 3.5), 1.6)
	Fx.dust(_stage, _at(0.4, 3.5), 1.2, 10)
	_say("Tường đã dựng sau lưng, tay phải sắp quét vào. Lùi là chết kẹp.")
	_warn_box(_at(-2.8, 3.0), PI * 0.5, 3.1, 1.5, 1.4)
	if sideways:
		if not await _until(3.0):
			return
		_dash(_at(2.7, 2.6))
	else:
		if not await _until(2.7):
			return
		_face(_hero, _home)
		_hero_play(RUN)
		_stage.create_tween().tween_property(_hero, "position", _at(0, 3.05), 0.3)
	if not await _until(3.53):
		return
	Fx.flash(_stage, _at(0.1, 3.1, 1.0), Fx.GOLD, 2.6)
	Fx.embers(_stage, _at(0.1, 3.1, 1.0), 20, 6.0)
	if sideways:
		_say("Dash ngang thoát. Tay đe kẹt, nó giật mãi không ra: đánh vào tay +50%.")
		if not await _until(3.8):
			return
		_run(_at(1.9, 3.4), 0.35)
		for hit in 3:
			if not await _until(4.15 + hit * 0.32):
				return
			_face(_hero, _at(0.5, 3.3))
			_hero_play(CHOP, 0.3)
			_boss_struck("+50%")
	else:
		_hurt(50, "Lùi lại: kẹp giữa đe và búa.")
		_stage.create_tween().tween_property(_hero, "scale", Vector3(1.25, 0.55, 1.25), 0.08)
		if not await _until(4.3):
			return
		_stage.create_tween().tween_property(_hero, "scale", Vector3.ONE, 0.25)
	if not await _until(5.7):
		return
	_again()


func _dong_dinh(way: int) -> void:
	var cut := way == 0
	_camera_on(Vector3(0, 1.4, 1.9), 13.0)
	_make_hero(_at(-0.25, 2.95))
	_boss_play("dong_dinh" if cut else "dong_dinh_trung")
	_say("Đóng Đinh: nắm đấm giáng thẳng từ trên đầu.")
	_warn_ring(_hero.position, 1.0, 1.85)
	if not await _until(1.85):
		return
	_hurt(15, "Trúng: lún tới gối, không đi không dash. Vẫn chém được, và cú thứ hai đang giơ lên.")
	_stage.create_tween().tween_property(_hero, "position:y", _home.y - 0.62, 0.07)
	Fx.cracks(_stage, _hero.position, 1.5, 2.6)
	Fx.dust(_stage, _hero.position, 1.0, 10)
	var bar := _plate(_at(0, 1.0, 4.4), "cắt đòn  ▯▯▯▯▯")
	var fills := 5 if cut else 3
	for hit in 5:
		if not await _until(2.25 + hit * 0.27):
			return
		_face(_hero, _home)
		_hero_play(CHOP, 0.26)
		if hit < fills:
			_boss_struck("")
			bar.text = "cắt đòn  " + "▮".repeat(hit + 1) + "▯".repeat(4 - hit)
	if cut:
		if not await _until(3.6):
			return
		bar.text = "CẮT ĐƯỢC!"
		_say("Dồn đủ sát thương kịp lúc: nó loạng choạng, bỏ cú thứ hai.")
		_stage.create_tween().tween_property(_hero, "position:y", _home.y, 0.25)
		if not await _until(4.2):
			return
		_dash(_at(-2.2, 3.4))
	else:
		if not await _until(3.86):
			return
		bar.text = "không kịp"
		_hurt(45, "Không đủ sát thương: ăn cú thứ hai.")
		Fx.blast(_stage, _at(-0.2, 2.9), 1.2)
		if not await _until(4.4):
			return
		_stage.create_tween().tween_property(_hero, "position:y", _home.y, 0.3)
	if not await _until(5.7):
		return
	_again()


func _quyen_trang(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.0, 4.6), 20.0)
	_make_hero(_at(0, 7.4))
	for fist: Array in [["hand_L", Vector3(-0.18, -0.06, -0.02), 0.56], ["hand_R", Vector3(0.13, -0.27, 0.43), 0.5]]:
		var glow := _ball(_on_bone(fist[0], fist[1]), fist[2], CaveFx.glow_material(Color(1.0, 0.92, 0.75, 0.4)))
		_glows.append([glow, fist[0], fist[1]])
	_boss_play("quyen_trang")
	_say("Tay đã trắng: cú kế tiếp là Quyền Trắng. Nó xoắn người lấy đà.")
	_warn_box(_at(0, 1.0), 0.0, 9.0, 2.4, 1.75)
	if not await _until(1.52):
		return
	_stage.create_tween().tween_property(_boss, "position", _at(0, 6.4), 0.62).set_trans(Tween.TRANS_SINE)
	for step in 6:
		if not await _until(1.56 + step * 0.1):
			return
		var under := _at(0, _boss.position.z - _home.z + 2.4)
		Fx.cracks(_stage, under, 1.3, 2.4)
		Fx.fire_floor(_stage, under, 0.8, 2.2)
		if step == 2 and dodges:
			_dash(_at(3.0, 7.4))
			_say("Dash ngang đúng lúc nó lao tới.")
		if step == 3 and not dodges:
			_hurt(55, "Chậm chân: ăn trọn cú lao.")
			_stage.create_tween().tween_property(_hero, "position", _at(0.6, 11.2), 0.45)
	if not await _until(2.44):
		return
	Fx.blast(_stage, _bone("hand_R") * Vector3(1, 0, 1), 1.6)
	Fx.rocks(_stage, _bone("hand_R"), 16, 2.6, 0.3, 0.0)
	if not await _until(3.0):
		return
	for glow: Array in _glows:
		(glow[0] as Node3D).visible = false
	for puff in 5:
		if not await _until(3.1 + puff * 0.36):
			return
		for bone: String in ["hand_L", "hand_R"]:
			Fx.dust(_stage, _bone(bone), 0.4, 4, Color(0.82, 0.8, 0.78))
		if puff == 0:
			_say("Đấm xong tay bốc hơi, về đen, nó đứng thở 2,5 giây.")
	if not await _until(5.3):
		return
	_again()


# ---------------------------------------------------------------- Hỏa Sơn

func _crater_mouth() -> Vector3:
	return _bone("crater") + _boss.global_transform.basis * Vector3(0, 1.0, 0.85)


## The burst itself: lava bombs out of the crater into a sector of 90 degrees.
func _volley(yaw: float, count: int) -> void:
	var from := _crater_mouth()
	Fx.flash(_stage, from, Fx.GOLD, 4.5, 0.25)
	Fx.embers(_stage, from, 30, 11.0)
	for i in count:
		var angle := yaw + randf_range(-0.76, 0.76)
		var to := _home + Vector3(sin(angle), 0, cos(angle)) * randf_range(3.0, 14.5)
		var bomb := Fx.orb(_stage, from, 0.7)
		var land := func() -> void:
			Fx.blast(_stage, to, 1.2)
			Fx.fire_floor(_stage, to, 1.2, 2.8)
		_lob(bomb, to, randf_range(0.6, 0.9), 3.5, land)


func _phun_trao(way: int) -> void:
	var lead_away := way == 0
	_camera_on(Vector3(0, 1.5, 1.0), 34.0)
	_make_hero(_at(5.5, 1.5))
	var wall := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = Vector3(12, 3.2, 1.2)
	wall.mesh = block
	wall.material_override = _flat(Color(0.3, 0.28, 0.3))
	_stage.add_child(wall)
	wall.position = _at(0, -9.0, 1.6)
	_plate(_at(0, -9.0, 4.0), "CỔNG THÀNH")
	var demons: Array[Node3D] = []
	for spot: Vector2 in [Vector2(-2.4, 7.5), Vector2(1.6, 10.0), Vector2(3.0, 6.5), Vector2(-4.0, 10.5), Vector2(0.0, 12.5)]:
		demons.append(_monster("ash_wolf", _at(spot.x, spot.y), "walk"))
		_face(demons.back(), _home)
	_boss_play("phun_trao")
	var target := _at(0.3, 8.8) if lead_away else _at(0.5, -7.0)
	_run(target, 1.6)
	_say("Áp suất đầy. Núi chĩa vào hero: " + ("hero dắt nó quay ra xa thành." if lead_away else "hero bỏ chạy về thành."))
	var yaw := atan2(5.5, 1.5)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.1)
	glow.omni_range = 9.0
	_stage.add_child(glow)
	var warned := false
	while _time < 2.0:
		var want := atan2(_hero.position.x - _home.x, _hero.position.z - _home.z)
		yaw = rotate_toward(yaw, want, get_process_delta_time() * 2.0)
		_boss.rotation.y = yaw
		glow.global_position = _crater_mouth()
		glow.light_energy = _time * 2.5
		if not warned and _time > 0.6:
			warned = true
			_warn_sector(_home, yaw, 15.5, 90.0, 2.4)
		_turn_warning(_home, yaw)
		if not await _until(_time + 0.001):
			return
	_say("Khóa hướng 1 giây trước khi phun.")
	if not lead_away:
		if not await _until(2.6):
			return
		_dash(_at(6.4, -4.6))
	if lead_away:
		if not await _until(2.25):
			return
		_dash(_at(5.0, 6.8))
		if not await _until(2.57):
			return
		_run_along([_at(8.4, 5.6), _at(7.8, 2.5)], 0.9)
	if not await _until(3.0):
		return
	for burst in 3:
		if not await _until(3.0 + burst * 0.5):
			return
		_volley(yaw, 8)
		if burst == 1:
			if lead_away:
				for demon in demons:
					_pop(demon, 1.0)
				_say("Phun vào chính quân của nó.")
			else:
				_tag(wall.position + Vector3.UP * 2.0, "Thành −140", Color(1.0, 0.3, 0.22))
				Fx.blast(_stage, wall.position + Vector3(0, 0, 0.8), 3.0)
				_say("Né được cho mình, nhưng núi đang quay về thành nên thành lãnh đủ.")
	glow.queue_free()
	if not await _until(4.8):
		return
	_say("Phun xong rỗng hơi, gục thở 4 giây, ăn thêm sát thương.")
	for puff in 6:
		if not await _until(4.8 + puff * 0.35):
			return
		Fx.dust(_stage, _crater_mouth(), 0.9, 8, Fx.SMOKE)
	if not await _until(7.1):
		return
	_again()


func _ngoi_no(way: int) -> void:
	var through := way == 0
	_camera_on(Vector3(0, 0.6, 1.5), 27.0)
	_make_hero(_at(0, 5.0))
	_boss_play("ngoi_no")
	_say("Ngòi Nổ: cắm tay xuống đất, magma bò theo đúng dấu chân hero trong 5 giây.")
	if not await _until(1.2):
		return
	Fx.cracks(_stage, _at(1.1, 2.0), 1.5, 3.0)
	Fx.cracks(_stage, _at(-1.2, 2.0), 1.5, 3.0)
	var path: Array
	if through:
		path = [_at(3.8, 3.4), _at(3.0, 0.4), _at(1.2, -2.6), _at(-2.8, -2.4), _at(-5.6, 0.6)]
		_say("Hero chạy vòng sát chân nó, kéo ngòi nổ đi theo, rồi dừng bên hông.")
		for spot: Vector2 in [Vector2(-1.8, 8.0), Vector2(1.6, 9.5), Vector2(0.0, 11.5)]:
			_fuse_demons.append(_monster("ash_wolf", _at(spot.x, spot.y), "walk"))
			_face(_fuse_demons.back(), _home)
	else:
		path = [_at(3.8, 4.6), _at(5.4, 7.4), _at(2.0, 10.0), _at(-3.0, 9.6), _at(-5.0, 6.4), _at(-2.0, 4.8)]
		_say("Hero chạy tránh xa nó: ngòi sẽ đuổi tới chân hero.")
	_run_along(path, 4.8)
	var trail: Array[MeshInstance3D] = []
	var points: Array[Vector3] = [_hero.position]
	var dim := CaveFx.glow_material(Color(1.0, 0.35, 0.05, 0.4))
	while _time < 6.05:
		var last: Vector3 = points.back()
		if last.distance_to(_hero.position) > 0.55:
			var piece := MeshInstance3D.new()
			var strip := BoxMesh.new()
			strip.size = Vector3(0.34, 0.04, last.distance_to(_hero.position) + 0.1)
			piece.mesh = strip
			piece.material_override = dim
			_stage.add_child(piece)
			piece.position = (last + _hero.position) * 0.5 + Vector3.UP * 0.05
			piece.rotation.y = atan2(_hero.position.x - last.x, _hero.position.z - last.z)
			trail.append(piece)
			points.append(_hero.position)
		if not await _until(_time + 0.001):
			return
	_say("Ngòi cháy từ đuôi lên...")
	var lit := CaveFx.glow_material(Color(1.0, 0.75, 0.2, 0.95))
	var start := _time
	for i in trail.size():
		if not await _until(start + i * 0.045):
			return
		trail[i].material_override = lit
		if i % 2 == 0:
			Fx.fire_floor(_stage, points[i + 1] - Vector3.UP * 0.05, 0.6, 1.4)
		var near := Vector2(points[i + 1].x - _home.x, points[i + 1].z - _home.z).length()
		if through and near < 3.2:
			_backfire()
			return
	_hurt(35, "Ngòi đuổi kịp: phải dash đúng lúc nó tới chân.")
	Fx.blast(_stage, _hero.position, 1.2)
	if not await _until(_time + 1.6):
		return
	_again()


## The fuse reaching its feet: the mountain goes off at once, the way it is already facing.
func _backfire() -> void:
	_say("Lửa bén ngược vào núi: nó phun NGAY theo hướng đang quay. Hero chọn được lúc phun.")
	Fx.blast(_stage, _at(0, 0, 0.2), 2.4)
	Fx.flash(_stage, _crater_mouth(), Fx.GOLD, 5.0, 0.35)
	var start := _time
	_boss_play("phun_trao")
	_boss_anim.seek(2.4, true)
	var yaw := _boss.rotation.y
	_warn_sector(_home, yaw, 15.5, 90.0, 0.6)
	for burst in 3:
		if not await _until(start + 0.62 + burst * 0.5):
			return
		_volley(yaw, 8)
		if burst == 1:
			for demon in _fuse_demons:
				_pop(demon, 1.0)
	if not await _until(start + 4.6):
		return
	_again()
